#!/usr/bin/env bash
# Builds beret-ffi for macOS, generates BeretKit's Swift bindings, and assembles
# BeretFFI.xcframework. Everything it writes is generated and ignored by Git.
# BERET_FFI_FEATURES defaults to "probes" (test-only exports); app builds pass "".
set -euo pipefail

if [[ "$(uname -s)" != Darwin || "$(uname -m)" != arm64 ]]; then
  printf 'BeretKit builds need Apple silicon macOS with Xcode 27.\n' >&2
  exit 2
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
export MACOSX_DEPLOYMENT_TARGET=27.0
FEATURES="${BERET_FFI_FEATURES-probes}"
KIT=apple/BeretKit
GENERATED="$KIT/Sources/BeretKit/Generated"
HEADERS=target/beretkit/headers
XCFRAMEWORK="$KIT/BeretFFI.xcframework"
TARGET=aarch64-apple-darwin

cargo build --locked --release -p beret-ffi --features "$FEATURES" --target "$TARGET"
rm -rf "$GENERATED" "$HEADERS"
mkdir -p "$GENERATED" "$HEADERS"
cargo run --locked --quiet -p beret-ffi --features "bindgen,$FEATURES" --bin uniffi-bindgen -- \
  generate --library "target/$TARGET/release/libberet_ffi.dylib" --language swift \
  --out-dir "$GENERATED"
cp "$GENERATED/BeretFFI.h" "$HEADERS/"
cp "$GENERATED/BeretFFI.modulemap" "$HEADERS/module.modulemap"

rm -rf "$XCFRAMEWORK"
xcodebuild -create-xcframework \
  -library "target/$TARGET/release/libberet_ffi.a" -headers "$HEADERS" \
  -output "$XCFRAMEWORK" >/dev/null
printf 'BeretKit bindings and %s generated (features: %s).\n' "$XCFRAMEWORK" "${FEATURES:-none}"
