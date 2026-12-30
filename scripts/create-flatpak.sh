#!/usr/bin/env bash
set -euo pipefail

# Build a single-file .flatpak bundle from an existing Linux Flutter release bundle.
#
# Usage: ./scripts/create-flatpak.sh <x64|arm64> <version> [output-dir]

APP_ID="com.nonpolynomial.intiface_central"
RUNTIME_VERSION="48"
FLATHUB_REPO_URL="https://flathub.org/repo/flathub.flatpakrepo"

usage() {
  echo "Usage: $0 <x64|arm64> <version> [output-dir]" >&2
  exit 1
}

if [[ $# -lt 2 || $# -gt 3 ]]; then
  usage
fi

ARCH="$1"
VERSION="$2"
OUTPUT_DIR="${3:-$(pwd)}"

if [[ -z "$VERSION" ]]; then
  echo "Error: version must not be empty." >&2
  usage
fi

case "$ARCH" in
  x64)
    FLATPAK_ARCH="x86_64"
    ;;
  arm64)
    FLATPAK_ARCH="aarch64"
    ;;
  *)
    echo "Error: Invalid architecture '$ARCH'. Expected 'x64' or 'arm64'." >&2
    usage
    ;;
esac

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUNDLE_DIR="${REPO_ROOT}/build/linux/${ARCH}/release/bundle"

if [[ ! -d "$BUNDLE_DIR" ]]; then
  echo "Error: Release bundle not found at ${BUNDLE_DIR}." >&2
  exit 1
fi

if ! command -v flatpak >/dev/null 2>&1; then
  echo "Error: flatpak command not found on PATH." >&2
  exit 1
fi

mkdir -p "$OUTPUT_DIR"
OUT_FILE="${OUTPUT_DIR%/}/intiface-central-v${VERSION}-linux-${FLATPAK_ARCH}.flatpak"

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

STAGE="${WORK_DIR}/stage"
REPO_DIR="${WORK_DIR}/repo"

mkdir -p \
  "${STAGE}/files/lib/intiface-central" \
  "${STAGE}/files/bin" \
  "${STAGE}/files/share/applications" \
  "${STAGE}/files/share/metainfo" \
  "${STAGE}/files/share/icons/hicolor/512x512/apps" \
  "${STAGE}/files/share/icons/hicolor/scalable/apps" \
  "${STAGE}/var"

cp -a "${BUNDLE_DIR}/." "${STAGE}/files/lib/intiface-central/"

cat > "${STAGE}/files/bin/run_intiface_central" <<'EOF'
#!/usr/bin/env sh
cd /app/lib/intiface-central && exec ./intiface_central "$@"
EOF
chmod +x "${STAGE}/files/bin/run_intiface_central"

cp "${REPO_ROOT}/linux/${APP_ID}.desktop" \
  "${STAGE}/files/share/applications/${APP_ID}.desktop"
cp "${REPO_ROOT}/linux/${APP_ID}.metainfo.xml" \
  "${STAGE}/files/share/metainfo/${APP_ID}.metainfo.xml"
cp "${REPO_ROOT}/assets/icons/intiface_central_icon.png" \
  "${STAGE}/files/share/icons/hicolor/512x512/apps/${APP_ID}.png"
cp "${REPO_ROOT}/assets/icons/intiface_central_icon.svg" \
  "${STAGE}/files/share/icons/hicolor/scalable/apps/${APP_ID}.svg"

cat > "${STAGE}/metadata" <<EOF
[Application]
name=${APP_ID}
runtime=org.gnome.Platform/${FLATPAK_ARCH}/${RUNTIME_VERSION}
sdk=org.gnome.Sdk/${FLATPAK_ARCH}/${RUNTIME_VERSION}
EOF

flatpak build-finish "$STAGE" \
  --command=run_intiface_central \
  --share=ipc \
  --socket=wayland \
  --socket=fallback-x11 \
  --device=dri \
  --share=network \
  --allow=bluetooth \
  --system-talk-name=org.bluez \
  --device=all

flatpak build-export --disable-sandbox --arch="$FLATPAK_ARCH" "$REPO_DIR" "$STAGE"

flatpak build-bundle \
  --arch="$FLATPAK_ARCH" \
  "$REPO_DIR" \
  "$OUT_FILE" \
  "$APP_ID" \
  --runtime-repo="$FLATHUB_REPO_URL"

echo "Created ${OUT_FILE}"
