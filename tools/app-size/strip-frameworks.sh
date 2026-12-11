#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
#
# The Forge target's last build phase: strips local symbols (strip -x) from the frameworks
# embedded from prebuilt XCFrameworks (SlicerKit's Orca engine, llama.cpp, later wgpu), which
# arrive with them, then signs each again. Xcode strips the binaries it links itself, never
# prebuilt ones. Only when archiving (ACTION=install); debug builds keep their symbols for
# the debugger. Crash reports still symbolicate: exported symbols stay, and llama.cpp's dSYM
# goes into the archive. docs/app-size.md has the numbers.
set -eu
[ "${ACTION:-}" = install ] || exit 0
frameworks="${TARGET_BUILD_DIR}/${FRAMEWORKS_FOLDER_PATH}"
[ -d "$frameworks" ] || exit 0
for framework in "$frameworks"/*.framework; do
    [ -d "$framework" ] || continue
    name=$(basename "$framework" .framework)
    binary="$framework/$name"
    [ -f "$binary" ] || continue
    before=$(stat -f %z "$binary")
    xcrun strip -x "$binary"
    echo "strip-frameworks: $name $before -> $(stat -f %z "$binary") bytes"
    if [ "${CODE_SIGNING_ALLOWED:-NO}" = YES ] && [ -n "${EXPANDED_CODE_SIGN_IDENTITY:-}" ]; then
        codesign --force --sign "$EXPANDED_CODE_SIGN_IDENTITY" --preserve-metadata=identifier,flags --timestamp=none "$framework"
    fi
done
