#!/usr/bin/env python3
"""Encrypt and publish (or unpublish) Post Biyori v2 letter packages directly to Cloudflare Workers KV.

Each letter is stored as a single append-only encrypted KV entry (`item:<id>`).
Publishing or deleting immediately purges the Worker edge cache (~1s live reflection),
with zero Google Drive permissions required.

Usage:
  # Dry-run: validate, encrypt v2 package, self-decrypt check, write content/packages/<id>.json
  python3 tools/publish_item.py 2026-12-25-b --dry-run

  # Publish a single letter live to Workers KV
  python3 tools/publish_item.py 2026-12-25-b

  # Migrate / publish ALL letters under content/items/* to Workers KV
  python3 tools/publish_item.py --all

  # Delete (unpublish) a letter from Workers KV
  python3 tools/publish_item.py 2026-12-25-b --delete
"""

from __future__ import annotations

import argparse
import hashlib
import hmac
import json
import os
import pathlib
import re
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
ITEMS_DIR = ROOT / "content" / "items"
PACKAGES_DIR = ROOT / "content" / "packages"
SECRETS_JSON = ROOT / "secrets" / "delivery_keys.json"

DEFAULT_WORKER_URL = "https://post-biyori-api.yasuiyasuofactory.workers.dev"
SAFE_ID_RE = re.compile(r"^[a-zA-Z0-9._-]{1,64}$")

REQUIRED_FIELDS = {
    "id",
    "date",
    "displayDate",
    "genre",
    "type",
    "title",
    "subtitle",
    "envelopeColor",
    "envelopeFlapColor",
    "stampColor",
    "stampIcon",
    "paperColor",
}

HEAVY_FIELDS = {"htmlContent", "body", "caption"}

NODE_ENCRYPT_SCRIPT = r"""
const fs = require('fs');
const crypto = require('crypto');
const keyB64 = process.argv[1];
const plaintext = fs.readFileSync(0);
const key = Buffer.from(keyB64, 'base64');
if (key.length !== 32) {
  console.error('Invalid AES-256 key length:', key.length);
  process.exit(1);
}
const iv = crypto.randomBytes(12);
const cipher = crypto.createCipheriv('aes-256-gcm', key, iv);
const encrypted = Buffer.concat([cipher.update(plaintext), cipher.final()]);
const tag = cipher.getAuthTag();
process.stdout.write(JSON.stringify({
  encrypted: true,
  alg: 'AES-256-GCM',
  v: 1,
  iv: iv.toString('base64'),
  tag: tag.toString('base64'),
  data: encrypted.toString('base64'),
}));
"""

NODE_DECRYPT_SCRIPT = r"""
const fs = require('fs');
const crypto = require('crypto');
const keyB64 = process.argv[1];
const envelope = JSON.parse(fs.readFileSync(0, 'utf8'));
const key = Buffer.from(keyB64, 'base64');
const iv = Buffer.from(envelope.iv, 'base64');
const tag = Buffer.from(envelope.tag, 'base64');
const data = Buffer.from(envelope.data, 'base64');
const decipher = crypto.createDecipheriv('aes-256-gcm', key, iv);
decipher.setAuthTag(tag);
const plain = Buffer.concat([decipher.update(data), decipher.final()]);
process.stdout.write(plain.toString('utf8'));
"""


def load_secrets() -> dict:
    data: dict = {}
    if SECRETS_JSON.exists():
        data = json.loads(SECRETS_JSON.read_text(encoding="utf-8"))
    env_aes = os.environ.get("AES_KEY", "").strip()
    env_admin = os.environ.get("ADMIN_HMAC_SECRET", "").strip()
    if env_aes:
        data["aesKeyBase64"] = env_aes
    if env_admin:
        data["adminHmacSecret"] = env_admin
    return data


def resolve_worker_url(cli_url: str | None, secrets_data: dict) -> str:
    if cli_url and cli_url.strip():
        return cli_url.strip().rstrip("/")
    env_url = os.environ.get("WORKER_API_URL", "").strip()
    if env_url:
        return env_url.rstrip("/")
    if isinstance(secrets_data.get("workerUrl"), str) and secrets_data["workerUrl"].strip():
        return secrets_data["workerUrl"].strip().rstrip("/")
    return DEFAULT_WORKER_URL


def encrypt_obj(obj: dict, aes_key_b64: str) -> dict:
    raw = json.dumps(obj, ensure_ascii=False).encode("utf-8")
    proc = subprocess.run(
        ["node", "-e", NODE_ENCRYPT_SCRIPT, aes_key_b64],
        input=raw,
        capture_output=True,
        check=True,
    )
    return json.loads(proc.stdout.decode("utf-8"))


def decrypt_obj(envelope: dict, aes_key_b64: str) -> dict:
    proc = subprocess.run(
        ["node", "-e", NODE_DECRYPT_SCRIPT, aes_key_b64],
        input=json.dumps(envelope).encode("utf-8"),
        capture_output=True,
        check=True,
    )
    return json.loads(proc.stdout.decode("utf-8"))


def build_v2_package(item_id: str, aes_key_b64: str) -> tuple[dict, dict]:
    item_dir = ITEMS_DIR / item_id
    letter_file = item_dir / "letter.json"
    if not letter_file.exists():
        raise FileNotFoundError(f"Missing {letter_file}")

    data = json.loads(letter_file.read_text(encoding="utf-8"))
    missing = REQUIRED_FIELDS - set(data.keys())
    if missing:
        raise ValueError(f"{letter_file} missing required fields: {sorted(missing)}")

    if data["id"] != item_id:
        raise ValueError(f"Folder name '{item_id}' does not match letter.json id '{data['id']}'")

    total_bytes = letter_file.stat().st_size
    html_file = data.get("htmlFile")
    if html_file:
        html_path = item_dir / html_file
        if not html_path.exists():
            raise FileNotFoundError(f"Missing htmlFile: {html_path}")
        data["htmlContent"] = html_path.read_text(encoding="utf-8")
        total_bytes += html_path.stat().st_size

    data["sizeKb"] = max(1, round(total_bytes / 1024))

    summary = {k: v for k, v in data.items() if k not in HEAVY_FIELDS}
    summary["itemFile"] = f"{item_id}.json"

    pkg = {
        "v": 2,
        "id": item_id,
        "meta": encrypt_obj(summary, aes_key_b64),
        "payload": encrypt_obj(data, aes_key_b64),
    }

    dec_meta = decrypt_obj(pkg["meta"], aes_key_b64)
    dec_payload = decrypt_obj(pkg["payload"], aes_key_b64)
    assert dec_meta["id"] == item_id, "meta round-trip mismatch"
    assert dec_payload["id"] == item_id, "payload round-trip mismatch"

    return pkg, summary


def post_json(endpoint_url: str, body_obj: dict, timeout: int = 30) -> tuple[int, dict]:
    raw = json.dumps(body_obj, ensure_ascii=False).encode("utf-8")
    proc = subprocess.run(
        [
            "curl",
            "-sS",
            "--max-time",
            str(timeout),
            "-w",
            "\n%{http_code}",
            "-H",
            "Content-Type: application/json; charset=utf-8",
            "--data-binary",
            "@-",
            endpoint_url,
        ],
        input=raw,
        capture_output=True,
        check=True,
    )
    out = proc.stdout.decode("utf-8")
    body_text, code_text = out.rsplit("\n", 1)
    try:
        parsed = json.loads(body_text)
    except json.JSONDecodeError:
        parsed = {"raw": body_text[:300]}
    return int(code_text), parsed


def publish_single(
    item_id: str,
    aes_key_b64: str,
    admin_secret: str,
    worker_url: str,
    dry_run: bool,
) -> bool:
    pkg, summary = build_v2_package(item_id, aes_key_b64)
    serialized = json.dumps(pkg, indent=2) + "\n"
    PACKAGES_DIR.mkdir(parents=True, exist_ok=True)
    out_path = PACKAGES_DIR / f"{item_id}.json"
    out_path.write_text(serialized, encoding="utf-8")

    print(
        f"[OK] Built & verified v2 package -> {out_path.relative_to(ROOT)} "
        f"({len(serialized.encode('utf-8'))} bytes, title='{summary['title']}')"
    )

    if dry_run:
        return True

    if not admin_secret:
        print(
            "Error: adminHmacSecret missing in secrets/delivery_keys.json. "
            "Run `python3 tools/init_secrets.py` and `npx wrangler secret put ADMIN_HMAC_SECRET`.",
            file=sys.stderr,
        )
        return False

    ts = int(time.time())
    payload_hash = hashlib.sha256(serialized.encode("utf-8")).hexdigest()
    canonical = f"{ts}:publish:{item_id}:{payload_hash}"
    sig = hmac.new(admin_secret.encode("utf-8"), canonical.encode("utf-8"), hashlib.sha256).hexdigest()

    status, resp = post_json(
        f"{worker_url}/admin/publish",
        {
            "action": "publish",
            "id": item_id,
            "ts": ts,
            "payloadHash": payload_hash,
            "sig": sig,
            "packageJson": serialized,
        },
    )
    print(f"  -> HTTP {status}: {json.dumps(resp, ensure_ascii=False)}")
    return status == 200 and resp.get("ok") is True


def delete_single(item_id: str, admin_secret: str, worker_url: str, dry_run: bool) -> bool:
    if dry_run:
        print(f"[DRY-RUN] Would send signed delete for item:{item_id} -> {worker_url}/admin/delete")
        return True
    if not admin_secret:
        print("Error: adminHmacSecret missing. Run python3 tools/init_secrets.py first.", file=sys.stderr)
        return False

    ts = int(time.time())
    canonical = f"{ts}:delete:{item_id}:delete"
    sig = hmac.new(admin_secret.encode("utf-8"), canonical.encode("utf-8"), hashlib.sha256).hexdigest()
    status, resp = post_json(
        f"{worker_url}/admin/delete",
        {"action": "delete", "id": item_id, "ts": ts, "sig": sig},
    )
    print(f"  -> HTTP {status}: {json.dumps(resp, ensure_ascii=False)}")
    return status == 200 and resp.get("ok") is True


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Encrypt and publish/delete v2 letter packages directly on Cloudflare Workers KV."
    )
    parser.add_argument("item_id", nargs="?", help="Item folder ID under content/items/ (e.g. 2026-12-25-b)")
    parser.add_argument("--all", action="store_true", help="Publish all items under content/items/*")
    parser.add_argument("--dry-run", action="store_true", help="Encrypt and verify locally without uploading.")
    parser.add_argument("--delete", action="store_true", help="Delete item:<id> from Workers KV.")
    parser.add_argument("--url", default=None, help=f"Worker base URL (default: {DEFAULT_WORKER_URL})")
    args = parser.parse_args()

    if not args.all and not args.item_id:
        parser.error("Provide an item_id (e.g. 2026-12-25-b) or --all")

    secrets_data = load_secrets()
    aes_key_b64 = (secrets_data.get("aesKeyBase64") or "").strip()
    admin_secret = (secrets_data.get("adminHmacSecret") or "").strip()
    worker_url = resolve_worker_url(args.url, secrets_data)

    if not aes_key_b64:
        print(
            "Error: AES key missing. Set AES_KEY env var or secrets/delivery_keys.json.",
            file=sys.stderr,
        )
        return 1

    if args.delete:
        if not args.item_id or not SAFE_ID_RE.match(args.item_id.strip()):
            print("Error: specify a valid item_id with --delete", file=sys.stderr)
            return 1
        ok = delete_single(args.item_id.strip(), admin_secret, worker_url, args.dry_run)
        return 0 if ok else 1

    target_ids: list[str]
    if args.all:
        target_ids = sorted(
            p.parent.name for p in ITEMS_DIR.glob("*/letter.json") if SAFE_ID_RE.match(p.parent.name)
        )
        print(f"Publishing {len(target_ids)} item(s) to {worker_url} (dry_run={args.dry_run})...")
    else:
        item_id = args.item_id.strip()
        if not SAFE_ID_RE.match(item_id):
            print(f"Error: invalid item_id '{item_id}'", file=sys.stderr)
            return 1
        target_ids = [item_id]

    all_ok = True
    for tid in target_ids:
        ok = publish_single(tid, aes_key_b64, admin_secret, worker_url, args.dry_run)
        if not ok:
            all_ok = False

    if all_ok and not args.dry_run:
        print(f"\n[LIVE] Published {len(target_ids)} item(s) to Workers KV and purged edge cache!")
    return 0 if all_ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
