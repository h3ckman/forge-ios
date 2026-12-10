#!/bin/bash
# SPDX-License-Identifier: AGPL-3.0-only
# Generate Forge.xcodeproj from project.yml. Needs XcodeGen: brew install xcodegen
set -euo pipefail
cd "$(dirname "$0")/.."
command -v xcodegen >/dev/null || { echo "Install XcodeGen first: brew install xcodegen" >&2; exit 1; }
xcodegen generate --spec project.yml
echo "Open Forge.xcodeproj (or build: xcodebuild -scheme Forge -destination 'generic/platform=iOS Simulator' build)"
