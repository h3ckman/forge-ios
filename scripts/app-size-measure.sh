#!/bin/sh
# SPDX-License-Identifier: MPL-2.0
# Size report and renderer-symbol count for a Release archive made as docs/app/size.md says.
# Usage: ./scripts/app-size-measure.sh <archive.xcarchive> <derived-data dir>
set -eu

archive="$1"
derived="$2"
app="$archive/Products/Applications/Forge.app"

linkmap=$(find "$derived" -name 'Forge-LinkMap-*-arm64.txt' -path '*Forge.build*' | head -1)
if [ -z "$linkmap" ]; then
  echo "no Forge link map under $derived" >&2
  exit 1
fi

python3 tools/app-size/size_report.py --app "$app" --link-map "$linkmap"

echo
echo "Exported vkr_ functions per binary (nm -gU):"
total=0
for bin in "$app/Forge" "$app"/Frameworks/*.framework/* "$app"/PlugIns/*.appex/*; do
  [ -f "$bin" ] || continue
  file "$bin" | grep -q 'Mach-O' || continue
  count=$(nm -gU "$bin" 2>/dev/null | grep -c ' _vkr_' || true)
  if [ "$count" -gt 0 ]; then
    echo "  $count  ${bin#"$app"/}"
    total=$((total + count))
  fi
done
echo "  total: $total"
echo
echo "Where each binary's vkr_ code comes from (link maps; the main binary is stripped, so nm can't see it):"
for map in $(find "$derived" -name '*-LinkMap-*-arm64.txt' -path '*Forge.build*'); do
  name=$(basename "$map" | sed 's/-LinkMap-.*//')
  # The object-file index of each vkr_ function (padded, like "[ 42]"), then that index's file name.
  symbols=$(sed -n '/^# Symbols:/,/^# Dead Stripped/p' "$map" | grep -E '\] _vkr_' || true)
  printf '%s\n' "$symbols" | sed -nE 's/.*(\[ *[0-9]+\]) _vkr_.*/\1/p' | sort | uniq -c | while read -r count index; do
    lib=$(grep -F "$index /" "$map" | head -1 | sed -E 's#.*/([^/]+)$#\1#; s#\(.*##')
    echo "  $name: $count vkr_ functions from $lib"
  done
  for lib in viewportkit_render sampo3d_ffi; do
    objects=$(sed -n '/^# Object files:/,/^# Sections:/p' "$map" | grep -c "lib$lib.a(" || true)
    if [ "$objects" -gt 0 ]; then echo "  $name: $objects object files from lib$lib.a"; fi
  done
done

echo
echo "Unique vkr_ names across the bundle:"
for bin in "$app/Forge" "$app"/Frameworks/*.framework/* "$app"/PlugIns/*.appex/*; do
  [ -f "$bin" ] || continue
  file "$bin" | grep -q 'Mach-O' || continue
  nm -gU "$bin" 2>/dev/null | grep ' _vkr_' | awk '{print $3}' || true
done | sort -u | wc -l
