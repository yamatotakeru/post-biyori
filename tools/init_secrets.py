#!/usr/bin/env python3
"""Generate or safely upgrade local AES-256-GCM and HMAC-SHA256 secrets (gitignored).

Preserves existing keys unless `--force` is passed. If `adminHmacSecret` is missing
from an existing `secrets/delivery_keys.json`, adds only that field without rotating
the live `aesKeyBase64` or `hmacSecret`.
"""

from __future__ import annotations

import argparse
import base64
import json
import os
import pathlib
import secrets

ROOT = pathlib.Path(__file__).resolve().parent.parent
SECRETS_JSON = ROOT / "secrets" / "delivery_keys.json"


def main() -> int:
    parser = argparse.ArgumentParser(description="Initialize local delivery secrets.")
    parser.add_argument(
        "--force",
        action="store_true",
        help="Rotate ALL secrets (requires updating GAS + Cloudflare Secrets + encrypted Drive files).",
    )
    args = parser.parse_args()

    changed = False
    if SECRETS_JSON.exists() and not args.force:
        keys = json.loads(SECRETS_JSON.read_text(encoding="utf-8"))
        if not keys.get("adminHmacSecret"):
            keys["adminHmacSecret"] = secrets.token_hex(32)
            changed = True
            print(f"Added adminHmacSecret to existing {SECRETS_JSON.relative_to(ROOT)} (existing read/AES keys unchanged)")
        else:
            print(f"Existing secrets are already complete at {SECRETS_JSON.relative_to(ROOT)} (use --force to rotate).")
    else:
        keys = {
            "aesKeyBase64": base64.b64encode(secrets.token_bytes(32)).decode("ascii"),
            "hmacSecret": secrets.token_hex(32),
            "adminHmacSecret": secrets.token_hex(32),
        }
        changed = True
        print(f"Generated new secrets -> {SECRETS_JSON.relative_to(ROOT)}")

    if changed:
        SECRETS_JSON.parent.mkdir(parents=True, exist_ok=True)
        SECRETS_JSON.write_text(json.dumps(keys, indent=2) + "\n", encoding="utf-8")
        os.chmod(SECRETS_JSON, 0o600)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
