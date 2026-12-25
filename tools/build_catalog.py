#!/usr/bin/env python3
"""Build content/catalog.json (and optional per-letter packages) from content/items/*.

Modes:
  python3 tools/build_catalog.py --split-games
      Keep stories/visuals in catalog.json, split mini-games into content/packages/<id>.json,
      and encrypt outputs with AES-256-GCM when secrets/delivery_keys.json exists.
  python3 tools/build_catalog.py --no-encrypt
      Emit plaintext JSON (for local debugging only).
  python3 tools/build_catalog.py --split
      Split ALL letters into content/packages/<id>.json and keep catalog.json summary-only.
  python3 tools/build_catalog.py --sync-bundled
      Also write plaintext inline starter letters to assets/bundled_catalog.json.
"""

from __future__ import annotations

import argparse
import datetime
import json
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
ITEMS_DIR = ROOT / "content" / "items"
OUT_CATALOG = ROOT / "content" / "catalog.json"
PACKAGES_DIR = ROOT / "content" / "packages"
APP_BUNDLED = ROOT / "assets" / "bundled_catalog.json"
SECRETS_JSON = ROOT / "secrets" / "delivery_keys.json"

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
const crypto = require('crypto');
const keyB64 = process.argv[1];
const chunks = [];
process.stdin.on('data', (d) => chunks.push(d));
process.stdin.on('end', () => {
  const plaintext = Buffer.concat(chunks);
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
  }, null, 2) + '\n');
});
"""


def encrypt_json(obj: dict, aes_key_b64: str) -> str:
    raw = json.dumps(obj, ensure_ascii=False).encode("utf-8")
    proc = subprocess.run(
        ["node", "-e", NODE_ENCRYPT_SCRIPT, aes_key_b64],
        input=raw,
        capture_output=True,
        check=True,
    )
    return proc.stdout.decode("utf-8")


def serialize_output(obj: dict, aes_key_b64: str | None) -> str:
    if aes_key_b64:
        return encrypt_json(obj, aes_key_b64)
    return json.dumps(obj, ensure_ascii=False, indent=2) + "\n"


def build(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Build post_biyori delivery catalog.")
    parser.add_argument(
        "--split",
        action="store_true",
        help="Split every letter payload into content/packages/<id>.json (summary-only catalog).",
    )
    parser.add_argument(
        "--split-games",
        action="store_true",
        help="Split interactive mini-games into content/packages/<id>.json while keeping stories inline.",
    )
    parser.add_argument(
        "--no-encrypt",
        action="store_true",
        help="Disable AES-256-GCM encryption even when secrets/delivery_keys.json exists.",
    )
    parser.add_argument(
        "--sync-bundled",
        action="store_true",
        help="Also write inline starter letters to assets/bundled_catalog.json.",
    )
    args = parser.parse_args(argv)

    if not ITEMS_DIR.exists():
        print(f"Error: {ITEMS_DIR} not found", file=sys.stderr)
        return 1

    aes_key_b64: str | None = None
    if not args.no_encrypt and SECRETS_JSON.exists():
        keys = json.loads(SECRETS_JSON.read_text(encoding="utf-8"))
        aes_key_b64 = (keys.get("aesKeyBase64") or "").strip() or None

    full_letters = []
    catalog_letters = []

    if args.split or args.split_games:
        PACKAGES_DIR.mkdir(parents=True, exist_ok=True)

    for letter_file in sorted(ITEMS_DIR.glob("*/letter.json"), reverse=True):
        item_dir = letter_file.parent
        data = json.loads(letter_file.read_text(encoding="utf-8"))
        missing = REQUIRED_FIELDS - set(data.keys())
        if missing:
            print(f"Error: {letter_file} missing fields: {sorted(missing)}", file=sys.stderr)
            return 1

        html_file = data.get("htmlFile")
        total_bytes = letter_file.stat().st_size
        if html_file:
            html_path = item_dir / html_file
            if not html_path.exists():
                print(f"Error: missing htmlFile {html_path}", file=sys.stderr)
                return 1
            data["htmlContent"] = html_path.read_text(encoding="utf-8")
            total_bytes += html_path.stat().st_size

        data["sizeKb"] = max(1, round(total_bytes / 1024))
        full_letters.append(data)

        should_split = args.split or (args.split_games and data.get("type") == "interactive")
        if should_split:
            pkg_filename = f"{data['id']}.json"
            pkg_path = PACKAGES_DIR / pkg_filename
            pkg_path.write_text(
                serialize_output(data, aes_key_b64),
                encoding="utf-8",
            )
            summary = {k: v for k, v in data.items() if k not in HEAVY_FIELDS}
            summary["itemFile"] = pkg_filename
            catalog_letters.append(summary)
        else:
            catalog_letters.append(data)

    full_letters.sort(key=lambda x: (x["date"], x["id"]), reverse=True)
    catalog_letters.sort(key=lambda x: (x["date"], x["id"]), reverse=True)

    now_iso = datetime.datetime.now(datetime.timezone.utc).isoformat()
    catalog_obj = {
        "schemaVersion": 1,
        "updatedAt": now_iso,
        "letters": catalog_letters,
    }

    OUT_CATALOG.parent.mkdir(parents=True, exist_ok=True)
    OUT_CATALOG.write_text(serialize_output(catalog_obj, aes_key_b64), encoding="utf-8")

    mode_label = "split-all" if args.split else ("split-games" if args.split_games else "inline")
    enc_label = "AES-256-GCM encrypted" if aes_key_b64 else "plaintext"
    print(f"Built {len(catalog_letters)} letters ({mode_label}, {enc_label}) -> {OUT_CATALOG}")
    if args.split or args.split_games:
        split_count = sum(1 for item in catalog_letters if "itemFile" in item)
        print(f"Wrote {split_count} individual package(s) -> {PACKAGES_DIR}")

    if args.sync_bundled:
        bundled_payload = json.dumps(
            {
                "schemaVersion": 1,
                "updatedAt": now_iso,
                "letters": full_letters,
            },
            ensure_ascii=False,
            indent=2,
        ) + "\n"
        APP_BUNDLED.parent.mkdir(parents=True, exist_ok=True)
        APP_BUNDLED.write_text(bundled_payload, encoding="utf-8")
        print(f"Synced bundled offline fallback -> {APP_BUNDLED}")

    return 0


if __name__ == "__main__":
    raise SystemExit(build())
