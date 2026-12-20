#!/bin/zsh
# SPDX-License-Identifier: AGPL-3.0-only
# Makes the App Store screenshots (docs/store/screenshots/README.md): runs the StoreScreenshots
# UI test on an iPhone 6.9" and an iPad 13" simulator, in light and dark, with a clean status
# bar, and copies the attachments to docs/store/screenshots/<device>/.
#
#   tools/store/screenshots.sh            # both devices
#   tools/store/screenshots.sh iphone     # one
#   SCREENSHOT_REBUILT=1 tools/store/screenshots.sh   # the rebuilt screens (-overhaul.rebuilt YES)
#
# The test runs from its own test plan, StoreScreenshots.xctestplan (the Screenshots scheme's).
# Needs Xcode and a normal terminal (the simulator can't start inside Claude's sandbox).
# Makes its own simulators, so it never disturbs the ones you use, and deletes them after.
set -euo pipefail
cd "${0:A:h}/../.."
ROOT=$PWD
OUT=$ROOT/docs/store/screenshots
WORK=$(mktemp -d "${TMPDIR:-/tmp}/thingforge-screenshots.XXXXXX")
trap 'rm -rf "$WORK"' EXIT

# App Store Connect's required sizes: 6.9" iPhone (1320 x 2868) and 13" iPad (2064 x 2752).
typeset -A TYPES=(
  iphone "iPhone 18 Pro Max"
  ipad   "iPad Pro 13-inch (M5)"
)
if (( $# )); then DEVICES=($@); else DEVICES=(iphone ipad); fi

device_type_id() {
  xcrun simctl list devicetypes -j | python3 -c '
import json, sys
name = sys.argv[1]
types = json.load(sys.stdin)["devicetypes"]
exact = [t for t in types if t["name"] == name]
like = [t for t in types if t["name"].startswith(name.split(" (")[0])]
print((exact or like[-1:] or [{"identifier": ""}])[0]["identifier"])' "$1"
}

for device in $DEVICES; do
  type_name=${TYPES[$device]}
  type_id=$(device_type_id "$type_name")
  [[ -n $type_id ]] || { echo "No simulator type like \"$type_name\"; install it in Xcode › Settings › Components" >&2; exit 1; }
  udid=$(xcrun simctl create "Thingforge screenshots $device" "$type_id")
  trap 'xcrun simctl delete '"$udid"' 2>/dev/null; rm -rf "$WORK"' EXIT
  xcrun simctl boot "$udid"
  xcrun simctl bootstatus "$udid" >/dev/null
  # Apple's usual status bar: 9:41, full battery and signal.
  xcrun simctl status_bar "$udid" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 \
    --cellularMode active --cellularBars 4 --batteryState discharging --batteryLevel 100

  echo "== $device: $type_name ($udid)"
  rm -rf "$OUT/$device"
  mkdir -p "$OUT/$device"
  for appearance in light dark; do
    xcrun simctl ui "$udid" appearance "$appearance"
    result=$WORK/$device-$appearance.xcresult
    TEST_RUNNER_SCREENSHOT_APPEARANCE=$appearance TEST_RUNNER_SCREENSHOT_REBUILT=${SCREENSHOT_REBUILT:-0} \
    xcodebuild test -project Forge.xcodeproj -scheme Screenshots -testPlan StoreScreenshots -destination "id=$udid" ARCHS=arm64 \
      -derivedDataPath "${TMPDIR:-/tmp}/thingforge-screenshots-dd" -resultBundlePath "$result" -parallel-testing-enabled NO -quiet || {
        echo "The screenshot run failed on $device ($appearance); the result bundle is $result" >&2
        trap - EXIT; exit 1; }
    xcrun xcresulttool export attachments --path "$result" --output-path "$WORK/$device-$appearance" >/dev/null
    # The manifest maps exported files to the names the test gave them.
    python3 - "$WORK/$device-$appearance" "$OUT/$device" <<'PY'
import json, pathlib, re, shutil, sys
source, target = map(pathlib.Path, sys.argv[1:])
count = 0
for test in json.loads((source / "manifest.json").read_text()):
    for item in test.get("attachments", []):
        name = item.get("suggestedHumanReadableName", "")
        match = re.match(r"(\d\d-[a-z0-9-]+)_", name)  # ours; not Xcode's own recordings
        if match and item["exportedFileName"].endswith(".png"):
            shutil.copy(source / item["exportedFileName"], target / f"{match.group(1)}.png")
            count += 1
print(f"{count} screenshots in {target}")
PY
  done
  xcrun simctl shutdown "$udid" || true
  xcrun simctl delete "$udid"
  trap 'rm -rf "$WORK"' EXIT
done
