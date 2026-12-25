#!/bin/zsh
# SPDX-License-Identifier: AGPL-3.0-only
# Runs the accessibility audit (AccessibilityAuditUITests, the Audit test plan) on one iPhone
# simulator in its three looks: Light, Dark, and Light with Increase Contrast
# (docs/plans/done/ship-checks.md). Builds once, then runs the plan once per look, each from a fresh
# install of the app, setting the simulator's look with `simctl ui` before each run and putting
# it back to Light afterwards.
#
#   tools/audit/run.sh <simulator udid>
#
# The simulator should be an iPhone 18 Pro Max on iOS 27.2, made for the run (xcrun simctl create).
# Only the simulator named is touched. Needs Xcode and a normal terminal, or Claude's sandbox off.
# Each look's result bundle goes to $TMPDIR/thingforge-audit/<look>.xcresult, and Light's
# reporting run's to light-report.xcresult.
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
SUITE=ForgeUITests/AccessibilityAuditUITests

# Runs one of the audit's tests in a look, from a fresh install; $1 names the run, $2 the test.
audit_run() {
  local name=$1 test=$2 started=$SECONDS
  xcrun simctl uninstall "$udid" "$bundle"
  if TEST_RUNNER_AUDIT_LOOK=$look xcodebuild test-without-building -project Forge.xcodeproj -scheme Screenshots -testPlan Audit \
      -destination "id=$udid" ARCHS=arm64 -only-testing:"$SUITE/$test" -resultBundlePath "$WORK/$name.xcresult" -quiet; then
    echo "== $name passed in $(( SECONDS - started )) s"
  else
    echo "== $name FAILED in $(( SECONDS - started )) s; the result bundle is $WORK/$name.xcresult" >&2
    failed+=($name)
  fi
}

# Lists the reporting run's findings. A result bundle it can't read fails the run, with why.
list_reports() {
  local activities
  if ! activities=$(xcrun xcresulttool get test-results activities --test-id "AccessibilityAuditUITests/testUnsteadyChecksReport()" \
      --path "$1" --compact 2>&1); then
    echo "== Couldn't read the reporting run's findings from $1: $activities" >&2
    failed+=(light-report-listing)
    return
  fi
  local found=$(print -r -- "$activities" | grep -o 'AUDIT-REPORT[^"]*' | sort -u)
  if [[ -n $found ]]; then print -r -- "$found"; else echo "== The reporting run found nothing"; fi
}

for look in light dark light-contrast; do
  xcrun simctl ui "$udid" appearance "${APPEARANCE[$look]}"
  xcrun simctl ui "$udid" increase_contrast "${CONTRAST[$look]}"
  echo "== $look"
  audit_run "$look" testRebuiltScreens
  # Light's Dynamic Type and clipped-text audits report without gating (h3ckman/forge-ios#450,
  # #451); they record each finding as an AUDIT-REPORT activity, listed here, and fail only if they can't run.
  if [[ $look == light ]]; then
    audit_run "$look-report" testUnsteadyChecksReport
    list_reports "$WORK/$look-report.xcresult"
  fi
done

if (( ${#failed} )); then
  echo "The audit failed in: ${failed[*]}" >&2
  exit 1
fi
echo "The audit passed in all three looks."
