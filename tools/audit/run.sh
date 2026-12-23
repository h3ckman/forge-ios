#!/bin/zsh
# SPDX-License-Identifier: AGPL-3.0-only
# Runs the accessibility audit (AccessibilityAuditUITests, the Audit test plan) on one iPhone
# simulator in its three looks: Light, Dark, and Light with Increase Contrast
# (docs/plans/ship-checks.md). Builds once, then runs the plan once per look, each from a fresh
# install of the app, setting the simulator's look with `simctl ui` before each run and putting
# it back to Light afterwards.
#
#   tools/audit/run.sh <simulator udid>
#
# The simulator should be an iPhone 18 Pro Max on iOS 27.2, made for the run (xcrun simctl create).
# Only the simulator named is touched. Needs Xcode and a normal terminal, or Claude's sandbox off.
# Each look's result bundle goes to $TMPDIR/thingforge-audit/<look>.xcresult.
set -euo pipefail
cd "${0:A:h}/../.."

(( $# == 1 )) || { echo "usage: tools/audit/run.sh <simulator udid>" >&2; exit 2; }
udid=$1
xcrun simctl list devices | grep -q "($udid)" || { echo "No simulator with udid $udid" >&2; exit 2; }

WORK=${TMPDIR:-/tmp}/thingforge-audit
rm -rf "$WORK"
mkdir -p "$WORK"

restore() {
  xcrun simctl ui "$udid" appearance light || true
  xcrun simctl ui "$udid" increase_contrast disabled || true
}
trap restore EXIT

xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" >/dev/null

echo "== Building for testing"
xcodebuild build-for-testing -project Forge.xcodeproj -scheme Screenshots -testPlan Audit -destination "id=$udid" ARCHS=arm64 -quiet

# Each look starts from a fresh install: a run's slice or settings would change the next one's
# screens. The app's bundle id comes from its build settings (it differs with local signing).
bundle=$(xcodebuild -project Forge.xcodeproj -target Forge -showBuildSettings 2>/dev/null | awk '$1 == "PRODUCT_BUNDLE_IDENTIFIER" { print $3; exit }')
[[ -n $bundle ]] || { echo "Couldn't read the app's bundle id from its build settings" >&2; exit 1; }

failed=()
typeset -A APPEARANCE=(light light dark dark light-contrast light)
typeset -A CONTRAST=(light disabled dark disabled light-contrast enabled)
for look in light dark light-contrast; do
  xcrun simctl uninstall "$udid" "$bundle"
  xcrun simctl ui "$udid" appearance "${APPEARANCE[$look]}"
  xcrun simctl ui "$udid" increase_contrast "${CONTRAST[$look]}"
  echo "== $look"
  started=$SECONDS
  if TEST_RUNNER_AUDIT_LOOK=$look xcodebuild test-without-building -project Forge.xcodeproj -scheme Screenshots -testPlan Audit \
      -destination "id=$udid" ARCHS=arm64 -resultBundlePath "$WORK/$look.xcresult" -quiet; then
    echo "== $look passed in $(( SECONDS - started )) s"
  else
    echo "== $look FAILED in $(( SECONDS - started )) s; the result bundle is $WORK/$look.xcresult" >&2
    failed+=($look)
  fi
done

if (( ${#failed} )); then
  echo "The audit failed in: ${failed[*]}" >&2
  exit 1
fi
echo "The audit passed in all three looks."
