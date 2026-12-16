# SPDX-License-Identifier: MPL-2.0
# shellcheck shell=bash disable=SC2034
# forge-ios's layer: build on the simulator the app's sessions and CI use, so the check reuses their builds.
CHECK_XCODE_DESTINATION="platform=iOS Simulator,name=iPhone 18 Pro Max"
CHECK_XCODE_ARCHS=arm64

# The shaders need the Metal Toolchain, which Claude Code's sandbox can't run, so the build is
# left there to the session's own xcodebuild runs, the Stop hook's check and CI.
if [ "$CHECK_IN_SANDBOX" = 1 ] && [ "$CHECK_MODE" != staged ] && ! xcrun metal --version >/dev/null 2>&1; then
  CHECK_SKIP="${CHECK_SKIP:+$CHECK_SKIP,}xcode"
  printf 'skip  %-9s %s\n' xcode "the sandbox can't run the Metal Toolchain the shaders need"
fi
