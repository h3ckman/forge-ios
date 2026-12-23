#!/bin/bash
# SPDX-License-Identifier: AGPL-3.0-only
# The select-xcode action's step: selects the Xcode in /Applications/Xcode*.app or
# /Volumes/*/Xcode*.app whose CFBundleShortVersionString is $WANTED. Written for macOS's bash 3.2.
set -euo pipefail

if [ -z "${WANTED:-}" ]; then
  echo "::error::No Xcode version given: set the action's version input (XCODE_VERSION)."
  exit 1
fi

found=""      # every Xcode, one per line: "<path> (<version>, <build>)"
chosen=""     # the first match, resolved
builds=""     # the matches' builds, one per line
seen=$'\n'
for app in /Applications/Xcode*.app /Volumes/*/Xcode*.app; do
  [ -d "$app" ] || continue
  real=$(cd "$app" && pwd -P)
  case "$seen" in *$'\n'"$real"$'\n'*) continue ;; esac
  seen="$seen$real"$'\n'
  version=$(plutil -extract CFBundleShortVersionString raw "$real/Contents/Info.plist" 2>/dev/null || echo "no version")
  build=$(plutil -extract ProductBuildVersion raw "$real/Contents/version.plist" 2>/dev/null || echo "no build")
  label=$app
  [ "$real" = "$app" ] || label="$app -> $real"
  found="$found  $label ($version, $build)"$'\n'
  if [ "$version" = "$WANTED" ]; then
    [ -n "$chosen" ] || chosen=$real
    case $'\n'"$builds" in *$'\n'"$build"$'\n'*) ;; *) builds="$builds$build"$'\n' ;; esac
  fi
done

if [ -z "$chosen" ]; then
  echo "::error::No Xcode $WANTED in /Applications/Xcode*.app or /Volumes/*/Xcode*.app. Found:"
  printf '%s' "${found:-  none$'\n'}"
  exit 1
fi
if [ "$(printf '%s' "$builds" | grep -c .)" -gt 1 ]; then
  echo "::error::More than one build of Xcode $WANTED is installed, so the choice would depend on its path. Found:"
  printf '%s' "$found"
  exit 1
fi

echo "Xcodes found:"
printf '%s' "$found"
sudo xcode-select -s "$chosen"
selected=$(xcode-select -p)
if [ "$selected" != "$chosen/Contents/Developer" ]; then
  echo "::error::xcode-select points at $selected after selecting $chosen."
  exit 1
fi
echo "Selected $chosen:"
xcodebuild -version
