#!/bin/sh
# SPDX-License-Identifier: MPL-2.0
#
# Builds llama.xcframework (iOS device, iOS Simulator, macOS) from the pinned llama.cpp tag
# with llama.cpp's own build-xcframework.sh, zips it, and prints the SwiftPM checksum.
# no-mtmd.patch leaves out llama.cpp's picture and sound part (tools/mtmd), which the app never
# calls. The zip goes on Forge's GitHub release (VERSION's url) and the checksum into
# Packages/ForgeLocalModel/Package.swift. Upstream's own release zip has no simulator slice,
# which the app's CI needs.
#
#   third_party/llama.cpp/build-xcframework.sh [<work dir>]
set -eu
here=$(cd "$(dirname "$0")" && pwd)
. "$here/VERSION"
work=${1:-${TMPDIR:-/tmp}/llama-xcframework}
mkdir -p "$work"
# llama.cpp compiles its source files' full paths into the engine, and the zip is public.
case "$(cd "$work" && pwd -P)/" in
"$(cd "$HOME" && pwd -P)"/*) echo "$work is inside your home folder, so your user name would be in the public file: name a folder outside it, such as /tmp/llama-xcframework" >&2; exit 1 ;;
esac
rm -rf "$work" && mkdir -p "$work"
git clone --quiet --depth 1 --branch "$LLAMA_TAG" https://github.com/ggml-org/llama.cpp.git "$work/src"
test "$(git -C "$work/src" rev-parse HEAD)" = "$LLAMA_COMMIT" || { echo "tag $LLAMA_TAG is not commit $LLAMA_COMMIT" >&2; exit 1; }
git -C "$work/src" apply "$here/no-mtmd.patch"
(cd "$work/src" && ./build-xcframework.sh ios-sim ios-device macos)
(cd "$work/src/build-apple" && rm -f "$work/$LLAMA_ZIP" && zip -qry "$work/$LLAMA_ZIP" llama.xcframework)
echo "$work/$LLAMA_ZIP"
swift package compute-checksum "$work/$LLAMA_ZIP"
