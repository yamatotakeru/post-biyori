#!/usr/bin/env python3
"""Verify Post Biyori delivery security end-to-end (GAS HMAC auth + AES-256-GCM decryption).

Usage:
  python3 tools/verify_delivery.py              # Check live GAS endpoint + local files
  python3 tools/verify_delivery.py --local-only # Verify only local encrypted files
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
import urllib.parse

ROOT = pathlib.Path(__file__).resolve().parent.parent
SECRETS_JSON = ROOT / "secrets" / "delivery_keys.json"
WORKER_DEV_VARS = ROOT / "workers" / "post-biyori-api" / ".dev.vars"
LOCAL_CATALOG = ROOT / "content" / "catalog.json"
LOCAL_PACKAGES_DIR = ROOT / "content" / "packages"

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


def load_secrets() -> tuple[str, str]:
    if not SECRETS_JSON.exists():
        raise FileNotFoundError(f"Missing {SECRETS_JSON}. Run tools/init_secrets.py first.")
    data = json.loads(SECRETS_JSON.read_text(encoding="utf-8"))
    return data["aesKeyBase64"], data["hmacSecret"]


def load_gas_url(cli_url: str | None) -> str:
    if cli_url and cli_url.strip():
        return cli_url.strip()
    env_url = os.environ.get("GAS_URL", "").strip()
    if env_url:
        return env_url
    if SECRETS_JSON.exists():
        data = json.loads(SECRETS_JSON.read_text(encoding="utf-8"))
        if isinstance(data.get("gasUrl"), str) and data["gasUrl"].strip():
            return data["gasUrl"].strip()
    if WORKER_DEV_VARS.exists():
        for line in WORKER_DEV_VARS.read_text(encoding="utf-8").splitlines():
            m = re.match(r"^\s*GAS_URL\s*=\s*(.+?)\s*$", line)
            if m and "REPLACE_WITH" not in m.group(1):
                return m.group(1).strip().strip("'\"")
    raise ValueError(
        "GAS URL not configured. Pass --url <GAS_URL>, set GAS_URL env var, "
        "or add \"gasUrl\" to secrets/delivery_keys.json."
    )


def decrypt_envelope(obj: dict, aes_key_b64: str) -> dict:
    proc = subprocess.run(
        ["node", "-e", NODE_DECRYPT_SCRIPT, aes_key_b64],
        input=json.dumps(obj).encode("utf-8"),
        capture_output=True,
        check=True,
    )
    return json.loads(proc.stdout.decode("utf-8"))


def sign_url(base_url: str, hmac_secret: str, action: str = "catalog", item_id: str = "", file_name: str = "") -> str:
    ts = str(int(time.time()))
    canonical = f"{ts}:{action}:{item_id}:{file_name}"
    sig = hmac.new(hmac_secret.encode("utf-8"), canonical.encode("utf-8"), hashlib.sha256).hexdigest()
    params: dict[str, str] = {"ts": ts, "sig": sig}
    if action != "catalog":
        params["action"] = action
    if item_id:
        params["id"] = item_id
    if file_name:
        params["file"] = file_name
    sep = "&" if "?" in base_url else "?"
    return f"{base_url}{sep}{urllib.parse.urlencode(params)}"


def fetch_json(url: str, timeout: int = 15) -> dict:
    proc = subprocess.run(
        ["curl", "-fsSL", "--max-time", str(timeout), url],
        capture_output=True,
        text=True,
        check=True,
    )
    return json.loads(proc.stdout)


def verify_local(aes_key_b64: str) -> bool:
    print("=== 1. Local encrypted files check ===")
    ok = True
    if not LOCAL_CATALOG.exists():
        print(f"  [FAIL] Missing {LOCAL_CATALOG}")
        return False
    cat_env = json.loads(LOCAL_CATALOG.read_text(encoding="utf-8"))
    if cat_env.get("encrypted") is True:
        cat = decrypt_envelope(cat_env, aes_key_b64)
        letters = cat.get("letters", [])
        print(f"  [OK] content/catalog.json: AES-256-GCM encrypted & decrypted ({len(letters)} letters)")
    else:
        print("  [WARN] content/catalog.json is PLAINTEXT (run build_catalog.py without --no-encrypt)")
        ok = False

    pkg_files = sorted(LOCAL_PACKAGES_DIR.glob("*.json")) if LOCAL_PACKAGES_DIR.exists() else []
    for p in pkg_files:
        env = json.loads(p.read_text(encoding="utf-8"))
        if env.get("encrypted") is True:
            dec = decrypt_envelope(env, aes_key_b64)
            print(f"  [OK] content/packages/{p.name}: encrypted & decrypted (id={dec.get('id')})")
        else:
            print(f"  [WARN] content/packages/{p.name} is PLAINTEXT")
            ok = False
    return ok


def verify_remote(gas_url: str, aes_key_b64: str, hmac_secret: str) -> bool:
    print("\n=== 2. Live GAS endpoint check ===")
    all_ok = True

    # 2a. Unsigned direct access MUST be rejected
    try:
        unsigned = fetch_json(gas_url)
        if unsigned.get("error") == "unauthorized":
            print("  [OK] Unsigned direct request rejected: {\"error\": \"unauthorized\"}")
        else:
            keys = list(unsigned.keys())[:5]
            print(f"  [PENDING] Unsigned direct request was NOT rejected (keys={keys}).")
            print("            -> Register HMAC_SECRET in Apps Script Project Settings and deploy a new version.")
            all_ok = False
    except Exception as exc:
        print(f"  [FAIL] Unsigned request error: {exc}")
        return False

    # 2b. Signed catalog fetch
    try:
        signed_url = sign_url(gas_url, hmac_secret, action="catalog")
        remote_cat = fetch_json(signed_url)
        if remote_cat.get("error"):
            print(f"  [FAIL] Signed catalog request returned error: {remote_cat}")
            return False

        if remote_cat.get("encrypted") is True:
            dec_cat = decrypt_envelope(remote_cat, aes_key_b64)
            letters = dec_cat.get("letters", [])
            print(f"  [OK] Signed catalog fetch + AES-256-GCM decrypt succeeded ({len(letters)} letters)")
        else:
            letters = remote_cat.get("letters", [])
            print(f"  [PENDING] Signed catalog fetch succeeded, but Drive catalog.json is still PLAINTEXT ({len(letters)} letters).")
            print("            -> Upload encrypted content/catalog.json to Drive make001/.")
            all_ok = False
            dec_cat = remote_cat
    except Exception as exc:
        print(f"  [FAIL] Signed catalog fetch/decrypt failed: {exc}")
        return False

    # 2c. Signed package fetch for any split letters
    split_files = [
        item["itemFile"]
        for item in dec_cat.get("letters", [])
        if isinstance(item, dict) and item.get("itemFile")
    ]
    for pkg_file in split_files:
        try:
            pkg_url = sign_url(gas_url, hmac_secret, action="item", file_name=pkg_file)
            pkg_resp = fetch_json(pkg_url)
            if pkg_resp.get("error"):
                print(f"  [PENDING] Package {pkg_file}: GAS returned {pkg_resp}")
                all_ok = False
            elif pkg_resp.get("encrypted") is True:
                dec_pkg = decrypt_envelope(pkg_resp, aes_key_b64)
                has_html = bool(dec_pkg.get("htmlContent"))
                print(f"  [OK] Package {pkg_file}: encrypted & decrypted (htmlContent={has_html})")
            else:
                print(f"  [PENDING] Package {pkg_file}: fetched, but still PLAINTEXT on Drive")
                all_ok = False
        except Exception as exc:
            print(f"  [FAIL] Package {pkg_file}: {exc}")
            all_ok = False

    return all_ok


def main() -> int:
    parser = argparse.ArgumentParser(description="Verify Post Biyori delivery security.")
    parser.add_argument("--local-only", action="store_true", help="Skip network calls and verify local files only.")
    parser.add_argument("--url", default=None, help="GAS Web App URL (defaults to GAS_URL env or secrets/delivery_keys.json).")
    args = parser.parse_args()

    aes_key_b64, hmac_secret = load_secrets()
    local_ok = verify_local(aes_key_b64)
    if args.local_only:
        return 0 if local_ok else 1

    gas_url = load_gas_url(args.url)
    remote_ok = verify_remote(gas_url, aes_key_b64, hmac_secret)
    print("\nSummary:", "ALL CHECKS PASSED" if (local_ok and remote_ok) else "ACTION NEEDED (see [PENDING]/[FAIL] above)")
    return 0 if (local_ok and remote_ok) else 1


if __name__ == "__main__":
    raise SystemExit(main())
