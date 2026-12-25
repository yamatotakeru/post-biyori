#!/usr/bin/env python3
"""Encrypt and publish (or unpublish) a single Post Biyori letter package directly to Drive via GAS.

Uses the v2 append-only package format (`{ v: 2, id, meta, payload }`) so adding or
removing a letter requires ONLY one file in `packages/<id>.json` — no `catalog.json` overwrite!

Usage:
  # Dry-run: validate, encrypt v2 package, self-decrypt check, write content/packages/<id>.json
  python3 tools/publish_item.py 2026-12-26 --dry-run

  # Publish live to Google Drive via GAS doPost (signed with adminHmacSecret)
  python3 tools/publish_item.py 2026-12-26

  # Unpublish (move Drive packages/<id>.json to trash)
  python3 tools/publish_item.py 2026-12-26 --delete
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
WORKER_DEV_VARS = ROOT / "workers" / "post-biyori-api" / ".dev.vars"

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
    if not SECRETS_JSON.exists():
        raise FileNotFoundError(f"Missing {SECRETS_JSON}. Run python3 tools/init_secrets.py first.")
    return json.loads(SECRETS_JSON.read_text(encoding="utf-8"))


def resolve_gas_url(cli_url: str | None, secrets_data: dict) -> str:
    if cli_url and cli_url.strip():
        return cli_url.strip()
    env_url = os.environ.get("GAS_URL", "").strip()
    if env_url:
        return env_url
    if isinstance(secrets_data.get("gasUrl"), str) and secrets_data["gasUrl"].strip():
        return secrets_data["gasUrl"].strip()
    if WORKER_DEV_VARS.exists():
        for line in WORKER_DEV_VARS.read_text(encoding="utf-8").splitlines():
            m = re.match(r"^\s*GAS_URL\s*=\s*(.+?)\s*$", line)
            if m and "REPLACE_WITH" not in m.group(1):
                return m.group(1).strip().strip("'\"")
    raise ValueError(
        "GAS URL not configured. Pass --url <GAS_URL>, set GAS_URL env var, "
        "or add \"gasUrl\" to secrets/delivery_keys.json."
    )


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

    # Self-verify decryption before writing or uploading
    dec_meta = decrypt_obj(pkg["meta"], aes_key_b64)
    dec_payload = decrypt_obj(pkg["payload"], aes_key_b64)
    assert dec_meta["id"] == item_id, "meta round-trip mismatch"
    assert dec_payload["id"] == item_id, "payload round-trip mismatch"

    return pkg, summary


def post_to_gas(gas_url: str, body_obj: dict, timeout: int = 30) -> dict:
    # Important: Do NOT pass `-X POST` alongside `-L` with curl; GAS returns 302
    # to script.googleusercontent.com which expects GET on the redirect target.
    raw = json.dumps(body_obj, ensure_ascii=False).encode("utf-8")
    proc = subprocess.run(
        [
            "curl",
            "-fsSL",
            "--max-time",
            str(timeout),
            "-H",
            "Content-Type: application/json; charset=utf-8",
            "--data-binary",
            "@-",
            gas_url,
        ],
        input=raw,
        capture_output=True,
        check=True,
    )
    return json.loads(proc.stdout.decode("utf-8"))


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Encrypt and publish/unpublish a single v2 letter package via GAS doPost."
    )
    parser.add_argument("item_id", help="Item folder ID under content/items/ (e.g. 2026-12-26)")
    parser.add_argument("--dry-run", action="store_true", help="Encrypt and verify locally without uploading.")
    parser.add_argument("--delete", action="store_true", help="Move packages/<id>.json to trash on Drive.")
    parser.add_argument("--url", default=None, help="GAS Web App URL override.")
    args = parser.parse_args()

    item_id = args.item_id.strip()
    if not SAFE_ID_RE.match(item_id):
        print(f"Error: invalid item_id '{item_id}'", file=sys.stderr)
        return 1

    secrets_data = load_secrets()
    aes_key_b64 = (secrets_data.get("aesKeyBase64") or "").strip()
    admin_secret = (secrets_data.get("adminHmacSecret") or "").strip()

    if not aes_key_b64:
        print("Error: aesKeyBase64 missing in secrets/delivery_keys.json", file=sys.stderr)
        return 1

    if args.delete:
        if args.dry_run:
            print(f"[DRY-RUN] Would send signed delete request for packages/{item_id}.json")
            return 0
        if not admin_secret:
            print("Error: adminHmacSecret missing. Run python3 tools/init_secrets.py first.", file=sys.stderr)
            return 1
        gas_url = resolve_gas_url(args.url, secrets_data)
        ts = int(time.time())
        canonical = f"{ts}:delete:{item_id}:delete"
        sig = hmac.new(admin_secret.encode("utf-8"), canonical.encode("utf-8"), hashlib.sha256).hexdigest()
        resp = post_to_gas(gas_url, {"action": "delete", "id": item_id, "ts": ts, "sig": sig})
        print("GAS response:", json.dumps(resp, ensure_ascii=False))
        return 0 if resp.get("ok") is True else 1

    pkg, summary = build_v2_package(item_id, aes_key_b64)
    serialized = json.dumps(pkg, indent=2) + "\n"
    PACKAGES_DIR.mkdir(parents=True, exist_ok=True)
    out_path = PACKAGES_DIR / f"{item_id}.json"
    out_path.write_text(serialized, encoding="utf-8")

    print(
        f"[OK] Built & verified v2 encrypted package -> {out_path.relative_to(ROOT)} "
        f"({len(serialized.encode('utf-8'))} bytes, title='{summary['title']}')"
    )

    if args.dry_run:
        print("[DRY-RUN] Skipped Drive upload.")
        return 0

    if not admin_secret:
        print(
            "Error: adminHmacSecret missing in secrets/delivery_keys.json. "
            "Run `python3 tools/init_secrets.py` and register ADMIN_HMAC_SECRET in Apps Script.",
            file=sys.stderr,
        )
        return 1

    gas_url = resolve_gas_url(args.url, secrets_data)
    ts = int(time.time())
    payload_hash = hashlib.sha256(serialized.encode("utf-8")).hexdigest()
    canonical = f"{ts}:publish:{item_id}:{payload_hash}"
    sig = hmac.new(admin_secret.encode("utf-8"), canonical.encode("utf-8"), hashlib.sha256).hexdigest()

    resp = post_to_gas(
        gas_url,
        {
            "action": "publish",
            "id": item_id,
            "ts": ts,
            "payloadHash": payload_hash,
            "sig": sig,
            "packageJson": serialized,
        },
    )
    print("GAS response:", json.dumps(resp, ensure_ascii=False))
    if resp.get("ok") is True:
        print(
            f"[PUBLISHED] packages/{item_id}.json is now live on Drive! "
            "Cloudflare Workers cache will reflect it within 5 minutes."
        )
        return 0

    print("Error: GAS rejected publish request.", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
