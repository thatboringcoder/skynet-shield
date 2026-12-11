#!/usr/bin/env bash
# Fetches official sing-box binaries for Linux, Windows, or Android packaging.
set -euo pipefail

VERSION="${1:-1.14.6}"
TARGET="${2:-linux-amd64}"
OUT_DIR="${3:-./bin}"

mkdir -p "$OUT_DIR"

case "$TARGET" in
  linux-amd64)
    FILE="sing-box-${VERSION}-linux-amd64.tar.gz"
    BIN_NAME="sing-box"
    ;;
  linux-arm64)
    FILE="sing-box-${VERSION}-linux-arm64.tar.gz"
    BIN_NAME="sing-box"
    ;;
  windows-amd64)
    FILE="sing-box-${VERSION}-windows-amd64.zip"
    BIN_NAME="sing-box.exe"
    ;;
  android-arm64)
    FILE="sing-box-${VERSION}-android-arm64.tar.gz"
    BIN_NAME="sing-box"
    ;;
  *)
    echo "Usage: $0 [version] [linux-amd64|linux-arm64|windows-amd64|android-arm64] [out_dir]"
    exit 1
    ;;
esac

URL="https://github.com/SagerNet/sing-box/releases/download/v${VERSION}/${FILE}"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
echo "Downloading ${URL}..."
curl -fsSL "$URL" -o "$TMP/$FILE"
# Fail closed if the upstream release does not provide an asset digest.
DIGEST=$(curl -fsSL "https://api.github.com/repos/SagerNet/sing-box/releases/tags/v${VERSION}" | python3 -c 'import json,sys; a=next((a for a in json.load(sys.stdin)["assets"] if a["name"]==sys.argv[1]), {}); print(a.get("digest") or "")' "$FILE")
if [[ ! "$DIGEST" =~ ^sha256:[a-fA-F0-9]{64}$ ]]; then
  echo "Missing upstream SHA-256 digest for $FILE" >&2
  exit 1
fi
printf "%s  %s\n" "${DIGEST#sha256:}" "$TMP/$FILE" | sha256sum --check -

if [[ "$FILE" == *.zip ]]; then
  unzip -q "$TMP/$FILE" -d "$TMP"
else
  tar -xzf "$TMP/$FILE" -C "$TMP"
fi

FOUND=$(find "$TMP" -type f -name "$BIN_NAME" | head -n 1)
cp "$FOUND" "$OUT_DIR/$BIN_NAME"
chmod +x "$OUT_DIR/$BIN_NAME" || true
echo "Saved $OUT_DIR/$BIN_NAME"
