# Sourced by the release scripts: sets BUNDLETOOL, downloading the pinned release when it is not given.
BUNDLETOOL_VERSION=1.18.1
BUNDLETOOL_SHA256=675786493983787ffa11550bdb7c0715679a44e1643f3ff980a529e9c822595c
if [ -z "${BUNDLETOOL:-}" ]; then
  BUNDLETOOL="$PWD/build/bundletool-$BUNDLETOOL_VERSION.jar"; mkdir -p build
  [ -f "$BUNDLETOOL" ] || curl -fsSL --retry 3 -o "$BUNDLETOOL" "https://github.com/google/bundletool/releases/download/$BUNDLETOOL_VERSION/bundletool-all-$BUNDLETOOL_VERSION.jar"
  echo "$BUNDLETOOL_SHA256  $BUNDLETOOL" | sha256sum -c - > /dev/null || { echo "bundletool checksum mismatch" >&2; exit 1; }
fi
