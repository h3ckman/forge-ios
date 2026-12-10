#!/bin/bash
# SPDX-License-Identifier: AGPL-3.0-only
# Generate the project, then build Forge and run its tests on an iOS Simulator, the way CI does.
#   scripts/test.sh                      # the first available iPhone simulator
#   scripts/test.sh "iPhone 18 Pro"      # a simulator by name
# arm64 only: SlicerKit's engine binaries have no Intel simulator slice.
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/generate.sh >/dev/null
if [ $# -gt 0 ]; then
    destination="platform=iOS Simulator,name=$1"
else
    udid=$(xcrun simctl list devices available | grep -m1 -E '^ +iPhone' | grep -oE '[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}')
    destination="id=$udid"
fi
xcodebuild test -project Forge.xcodeproj -scheme Forge -destination "$destination" \
    ARCHS=arm64 CODE_SIGNING_ALLOWED=NO
