#!/usr/bin/env bash
# One-off: creates the upload key for Google Play and prints the three values to
# store as GitHub repository secrets (Settings > Secrets and variables > Actions).
#   android/make-keystore.sh [output.jks]
# Keep the .jks and its password somewhere safe and OUT of the repository.
set -euo pipefail
OUT="${1:-redline-riot-upload.jks}"
ALIAS=upload
[ -e "$OUT" ] && { echo "$OUT already exists; refusing to overwrite" >&2; exit 1; }
PASS=$(head -c 24 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 20)
keytool -genkeypair -keystore "$OUT" -alias "$ALIAS" -keyalg RSA -keysize 2048 -validity 10950 \
  -storepass "$PASS" -keypass "$PASS" -dname "CN=Redline Riot upload key, O=upamanyu92"
echo
echo "Created $OUT. Add these repository secrets:"
echo "  ANDROID_KEY_ALIAS           $ALIAS"
echo "  ANDROID_KEY_PASSWORD        $PASS"
echo "  ANDROID_KEYSTORE_PASSWORD   $PASS"
echo "  ANDROID_KEYSTORE_BASE64     (the output of:  base64 -w0 $OUT )"
echo
echo "Back up $OUT and the password now. In Play Console, let Google manage the app signing key;"
echo "this file is only the upload key, which Google can reset if it is ever lost."
