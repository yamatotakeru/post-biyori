#!/usr/bin/env python3
"""Generate an Android Play App Signing upload keystore and android/key.properties.

Both secrets/upload-keystore.jks and android/key.properties are git-ignored.
NEVER overwrite an existing keystore after publishing to Google Play!
"""

import argparse
import glob
import os
import secrets
import shutil
import string
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
KEYSTORE_PATH = ROOT / "secrets" / "upload-keystore.jks"
KEY_PROPS_PATH = ROOT / "android" / "key.properties"


def find_keytool() -> str:
    candidates: list[str] = []
    java_home = os.environ.get("JAVA_HOME")
    if java_home:
        candidates.append(str(Path(java_home) / "bin" / "keytool"))
    candidates.extend([
        "/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool",
        "/Applications/Android Studio.app/Contents/jre/Contents/Home/bin/keytool",
    ])
    candidates.extend(
        sorted(glob.glob("/opt/homebrew/opt/openjdk*/bin/keytool"), reverse=True)
    )
    candidates.extend(
        sorted(
            glob.glob(
                "/Library/Java/JavaVirtualMachines/*/Contents/Home/bin/keytool"
            ),
            reverse=True,
        )
    )
    for path in candidates:
        if os.path.isfile(path) and os.access(path, os.X_OK):
            return path
    return shutil.which("keytool") or "keytool"


def generate_password(length: int = 24) -> str:
    alphabet = string.ascii_letters + string.digits
    return "".join(secrets.choice(alphabet) for _ in range(length))


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Initialize Android release upload keystore and android/key.properties."
    )
    parser.add_argument(
        "--force",
        action="store_true",
        help="Overwrite existing keystore and key.properties (NEVER do this after Play Store release).",
    )
    parser.add_argument(
        "--dname",
        default="CN=YasuiYasuoFactory, OU=Mobile, O=YasuiYasuoFactory, L=Tokyo, ST=Tokyo, C=JP",
        help="X.509 Distinguished Name for the upload certificate.",
    )
    args = parser.parse_args()

    if (KEYSTORE_PATH.exists() or KEY_PROPS_PATH.exists()) and not args.force:
        print("Existing Android signing files detected; refusing to overwrite:")
        if KEYSTORE_PATH.exists():
            print(f"  - {KEYSTORE_PATH.relative_to(ROOT)}")
        if KEY_PROPS_PATH.exists():
            print(f"  - {KEY_PROPS_PATH.relative_to(ROOT)}")
        print("Pass --force only if you have NOT published to Google Play yet.")
        return 0

    KEYSTORE_PATH.parent.mkdir(parents=True, exist_ok=True)
    if KEYSTORE_PATH.exists():
        KEYSTORE_PATH.unlink()

    password = generate_password()
    alias = "upload"

    cmd = [
        find_keytool(),
        "-genkeypair",
        "-v",
        "-storetype",
        "PKCS12",
        "-keystore",
        str(KEYSTORE_PATH),
        "-alias",
        alias,
        "-keyalg",
        "RSA",
        "-keysize",
        "2048",
        "-validity",
        "10000",
        "-storepass",
        password,
        "-keypass",
        password,
        "-dname",
        args.dname,
    ]

    result = subprocess.run(cmd, capture_output=True, text=True)
    if result.returncode != 0:
        print("keytool failed:", file=sys.stderr)
        print(result.stderr or result.stdout, file=sys.stderr)
        return result.returncode

    os.chmod(KEYSTORE_PATH, 0o600)

    # Path is resolved relative to android/app/build.gradle.kts via file(...)
    props_content = (
        f"storePassword={password}\n"
        f"keyPassword={password}\n"
        f"keyAlias={alias}\n"
        f"storeFile=../../secrets/upload-keystore.jks\n"
    )
    KEY_PROPS_PATH.write_text(props_content, encoding="utf-8")
    os.chmod(KEY_PROPS_PATH, 0o600)

    print("Created Android upload keystore and key.properties successfully:")
    print(f"  - {KEYSTORE_PATH.relative_to(ROOT)} (mode 600, git-ignored)")
    print(f"  - {KEY_PROPS_PATH.relative_to(ROOT)} (mode 600, git-ignored)")
    print("IMPORTANT: Back up both files to a secure offline/cloud vault before publishing.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
