#!/bin/sh
# SPDX-License-Identifier: MPL-2.0
#
# Builds llama.xcframework (iOS device, iOS Simulator, macOS) from the pinned llama.cpp tag
# with llama.cpp's own build-xcframework.sh, zips it, and prints the SwiftPM checksum. The
# zip goes on Forge's GitHub release (VERSION's url) and the checksum into
# Packages/ForgeLocalModel/Package.swift. Upstream's own release zip has no simulator slice,
# which the app's CI needs.
#
#   third_party/llama.cpp/build-xcframework.sh [<work dir>]
set -eu
here=$(cd "$(dirname "$0")" && pwd)
. "$here/VERSION"
work=${1:-${TMPDIR:-/tmp}/llama-xcframework}
rm -rf "$work" && mkdir -p "$work"
git clone --quiet --depth 1 --branch "$LLAMA_TAG" https://github.com/ggml-org/llama.cpp.git "$work/src"
test "$(git -C "$work/src" rev-parse HEAD)" = "$LLAMA_COMMIT" || { echo "tag $LLAMA_TAG is not commit $LLAMA_COMMIT" >&2; exit 1; }
(cd "$work/src" && ./build-xcframework.sh ios-sim ios-device macos)
(cd "$work/src/build-apple" && rm -f "$work/$LLAMA_ZIP" && zip -qry "$work/$LLAMA_ZIP" llama.xcframework)
echo "$work/$LLAMA_ZIP"
swift package compute-checksum "$work/$LLAMA_ZIP"
