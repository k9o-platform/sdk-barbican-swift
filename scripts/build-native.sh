#!/bin/sh
# Build the keep-core engine for the HOST (macOS) and stage the Swift binding + xcframework into this package.
#
#   scripts/build-native.sh <keep-core-dir> <cargo-target-dir> [--test-trust-root]
#
# Without --test-trust-root: release posture (no trust root; every signed ruleset is refused).
# With it: compiles the published TEST root in. The resulting xcframework must NEVER be committed or published.
# Only the host slice is built. iOS slices need the aarch64-apple-ios / aarch64-apple-ios-sim / x86_64-apple-ios
# rust targets (see README).
set -eu
KEEP="$1"; TARGET="$2"; FEAT="${3:-}"
PKG="$(cd "$(dirname "$0")/.." && pwd)"
FEATURES="cli"; [ "$FEAT" = "--test-trust-root" ] && FEATURES="cli,test-trust-root"
cd "$KEEP/ffi-uniffi"
CARGO_TARGET_DIR="$TARGET" cargo build --release --features "$FEATURES"
OUT="$TARGET/swift-stage"; rm -rf "$OUT"; mkdir -p "$OUT/headers"
CARGO_TARGET_DIR="$TARGET" cargo run --release --bin uniffi-bindgen --features "$FEATURES" -- generate \
  --library "$TARGET/release/libk9o_keep_core_ffi_uniffi.dylib" --language swift --out-dir "$OUT/gen"
cp "$OUT/gen/k9o_keep_core_ffi_uniffiFFI.h" "$OUT/headers/"
cp "$OUT/gen/k9o_keep_core_ffi_uniffiFFI.modulemap" "$OUT/headers/module.modulemap"
cp "$OUT/gen/k9o_keep_core_ffi_uniffi.swift" "$PKG/Sources/K9OBarbican/Generated/"
rm -rf "$PKG/Frameworks/k9o_keep_core_ffi_uniffiFFI.xcframework"; mkdir -p "$PKG/Frameworks"
xcodebuild -create-xcframework -library "$TARGET/release/libk9o_keep_core_ffi_uniffi.a" -headers "$OUT/headers" \
  -output "$PKG/Frameworks/k9o_keep_core_ffi_uniffiFFI.xcframework"
