#!/usr/bin/env bash
set -euo pipefail

clean_path=""
IFS=':' read -ra path_entries <<< "${PATH:-}"
for entry in "${path_entries[@]}"; do
  if [[ -z "$entry" || "$entry" == *"Contents/Developer/"* ]]; then
    continue
  fi
  clean_path="${clean_path:+$clean_path:}$entry"
done
PATH="$clean_path"
if [[ -d "${HOME:-}/.cargo/bin" && ":$PATH:" != *":$HOME/.cargo/bin:"* ]]; then
  PATH="$HOME/.cargo/bin${PATH:+:$PATH}"
fi
export PATH

for var in PLATFORM_NAME ARCHS CONFIGURATION SRCROOT TARGET_TEMP_DIR BUILT_PRODUCTS_DIR; do
  if [[ -z "${!var:-}" ]]; then
    echo "error: required Xcode environment variable $var is not set" >&2
    exit 1
  fi
done

CONFIG_PREFIX="$(printf '%s' "${CONFIGURATION%%-*}" | tr '[:upper:]' '[:lower:]')"
if [[ "$CONFIG_PREFIX" == "debug" ]]; then
  PROFILE_DIR="debug"
  CARGO_PROFILE_ARGS=()
else
  PROFILE_DIR="release"
  CARGO_PROFILE_ARGS=(--release)
fi

MANIFEST_PATH="$SRCROOT/../rust/Cargo.toml"
CARGO_TARGET_DIR="$TARGET_TEMP_DIR/cargo-target"

LIB_PATHS=()
for arch in $ARCHS; do
  case "$PLATFORM_NAME:$arch" in
    macosx:arm64)
      TRIPLE="aarch64-apple-darwin"
      ;;
    macosx:x86_64)
      TRIPLE="x86_64-apple-darwin"
      ;;
    iphoneos:arm64)
      TRIPLE="aarch64-apple-ios"
      ;;
    iphonesimulator:arm64)
      TRIPLE="aarch64-apple-ios-sim"
      ;;
    iphonesimulator:x86_64)
      TRIPLE="x86_64-apple-ios"
      ;;
    *)
      echo "error: unsupported platform/arch combination: $PLATFORM_NAME ($arch)" >&2
      exit 1
      ;;
  esac

  cargo build \
    --manifest-path "$MANIFEST_PATH" \
    -p rust_lib_intiface_central \
    --target "$TRIPLE" \
    --target-dir "$CARGO_TARGET_DIR" \
    ${CARGO_PROFILE_ARGS[@]+"${CARGO_PROFILE_ARGS[@]}"}

  LIB_PATHS+=("$CARGO_TARGET_DIR/$TRIPLE/$PROFILE_DIR/librust_lib_intiface_central.a")
done

if [[ ${#LIB_PATHS[@]} -eq 0 ]]; then
  echo "error: no architectures found in ARCHS='$ARCHS'" >&2
  exit 1
fi

mkdir -p "$BUILT_PRODUCTS_DIR"
lipo -create "${LIB_PATHS[@]}" -output "$BUILT_PRODUCTS_DIR/librust_lib_intiface_central.a"
