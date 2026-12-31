#!/usr/bin/env bash
#
# Verifies that Linux or macOS release bundles carry all core binaries, every
# Flutter native asset declared in NativeAssetsManifest.json, and resolvable
# dynamic library dependencies.

set -euo pipefail

if [ "$#" -lt 2 ]; then
  echo "Usage: $0 <linux|macos> <bundle_path>" >&2
  exit 2
fi

PLATFORM="$1"
BUNDLE="$2"

if [ ! -d "$BUNDLE" ]; then
  echo "FAIL: missing bundle directory: $BUNDLE" >&2
  exit 1
fi

failed=0

check_file() {
  local path="$1"
  local label="$2"
  if [ -e "$path" ]; then
    echo "ok: $label"
  else
    echo "FAIL: missing $label ($path)" >&2
    failed=1
  fi
}

parse_manifest_assets() {
  local manifest="$1"
  if command -v node >/dev/null 2>&1; then
    node -e '
      const fs = require("fs");
      const data = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
      const targets = data["native-assets"] || {};
      for (const assets of Object.values(targets)) {
        for (const [id, spec] of Object.entries(assets)) {
          if (Array.isArray(spec) && spec.length >= 2) {
            console.log(`${id}\t${spec[0]}\t${spec[1]}`);
          }
        }
      }
    ' "$manifest"
  elif command -v python3 >/dev/null 2>&1; then
    python3 -c '
import json, sys
data = json.load(open(sys.argv[1], "r", encoding="utf-8"))
for assets in (data.get("native-assets") or {}).values():
    for asset_id, spec in assets.items():
        if isinstance(spec, list) and len(spec) >= 2:
            print(f"{asset_id}\t{spec[0]}\t{spec[1]}")
' "$manifest"
  else
    echo "FAIL: neither node nor python3 is available to parse $manifest" >&2
    exit 1
  fi
}

case "$PLATFORM" in
  linux)
    check_file "$BUNDLE/intiface_central" "linux executable"
    check_file "$BUNDLE/lib/libflutter_linux_gtk.so" "libflutter_linux_gtk.so"
    check_file "$BUNDLE/lib/librust_lib_intiface_central.so" "librust_lib_intiface_central.so"
    check_file "$BUNDLE/lib/libapp.so" "lib/libapp.so"
    check_file "$BUNDLE/data/icudtl.dat" "data/icudtl.dat"

    MANIFEST="$BUNDLE/data/flutter_assets/NativeAssetsManifest.json"
    check_file "$MANIFEST" "NativeAssetsManifest.json"

    if [ -f "$MANIFEST" ]; then
      while IFS=$'\t' read -r asset_id kind asset_rel; do
        [ -n "$asset_id" ] || continue
        if [ "$kind" = "relative" ]; then
          check_file "$BUNDLE/lib/$asset_rel" "native asset $asset_id ($asset_rel)"
        fi
      done < <(parse_manifest_assets "$MANIFEST")
    fi

    # Verify all shared library dependencies resolve against the bundle's lib/.
    export LD_LIBRARY_PATH="$BUNDLE/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    for bin in "$BUNDLE/intiface_central" "$BUNDLE"/lib/*.so; do
      [ -e "$bin" ] || continue
      missing="$(ldd "$bin" 2>&1 | grep 'not found' || true)"
      if [ -n "$missing" ]; then
        echo "FAIL: unresolved shared libraries in $(basename "$bin"):" >&2
        echo "$missing" >&2
        failed=1
      else
        echo "ok: ldd $(basename "$bin")"
      fi
    done
    ;;

  macos)
    EXE="$BUNDLE/Contents/MacOS/Intiface Central"
    check_file "$EXE" "macOS executable"
    check_file "$BUNDLE/Contents/Frameworks/FlutterMacOS.framework" "FlutterMacOS.framework"
    check_file "$BUNDLE/Contents/Frameworks/App.framework" "App.framework"

    # Static Rust FFI symbols must stay exported for ExternalLibrary.process().
    FRB_TARGET="$EXE"
    if [ -f "${EXE}.debug.dylib" ]; then
      FRB_TARGET="${EXE}.debug.dylib"
    fi
    if [ -f "$FRB_TARGET" ]; then
      if nm -gU "$FRB_TARGET" 2>/dev/null | grep '_frbgen_intiface_central_' >/dev/null; then
        echo "ok: exported _frbgen_intiface_central_ symbols present in $(basename "$FRB_TARGET")"
      else
        echo "FAIL: no exported _frbgen_intiface_central_ symbols found in $FRB_TARGET" >&2
        failed=1
      fi
    fi

    MANIFEST="$BUNDLE/Contents/Frameworks/App.framework/Resources/flutter_assets/NativeAssetsManifest.json"
    check_file "$MANIFEST" "NativeAssetsManifest.json"

    if [ -f "$MANIFEST" ]; then
      while IFS=$'\t' read -r asset_id kind asset_path; do
        [ -n "$asset_id" ] || continue
        if [ "$kind" = "absolute" ] && [[ "$asset_path" == @rpath/* ]]; then
          rel="${asset_path#@rpath/}"
          check_file "$BUNDLE/Contents/Frameworks/$rel" "native asset $asset_id ($rel)"
        fi
      done < <(parse_manifest_assets "$MANIFEST")
    fi
    ;;

  *)
    echo "Unsupported platform: $PLATFORM (expected linux or macos)" >&2
    exit 2
    ;;
esac

if [ "$failed" -ne 0 ]; then
  exit 1
fi

echo "${PLATFORM} bundle verification passed."
