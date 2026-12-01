#!/usr/bin/env bash
# Packages a Linux tar.gz bundle into a single-file runnable Linux executable (.run)
set -euo pipefail

TAR_GZ="${1:?Usage: make_linux_run.sh <bundle.tar.gz> <output.run>}"
OUT_RUN="${2:?Usage: make_linux_run.sh <bundle.tar.gz> <output.run>}"

cat > "$OUT_RUN" <<'HEADER_EOF'
#!/usr/bin/env bash
set -euo pipefail
APP_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/skynet-shield-bin"
mkdir -p "$APP_DIR"
ARCHIVE_LINE=$(awk '/^__SKYNET_PAYLOAD_BELOW__$/ {print NR + 1; exit 0; }' "$0")
tail -n +"$ARCHIVE_LINE" "$0" | tar -xz -C "$APP_DIR"
chmod +x "$APP_DIR/skynet_shield" "$APP_DIR/sing-box" 2>/dev/null || true
exec "$APP_DIR/skynet_shield" "$@"
__SKYNET_PAYLOAD_BELOW__
HEADER_EOF

cat "$TAR_GZ" >> "$OUT_RUN"
chmod +x "$OUT_RUN"
echo "Built single-file Linux executable: $OUT_RUN"
