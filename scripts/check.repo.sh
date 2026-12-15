# SPDX-License-Identifier: MPL-2.0
# shellcheck shell=bash disable=SC2034
# forge-ios's layer: build on the simulator the app's sessions and CI use, so the check reuses their builds.
CHECK_XCODE_DESTINATION="platform=iOS Simulator,name=iPhone 18 Pro Max"
CHECK_XCODE_ARCHS=arm64
