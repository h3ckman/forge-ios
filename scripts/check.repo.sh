# SPDX-License-Identifier: MPL-2.0
# shellcheck shell=bash disable=SC2034
# forge-ios's layer: build on the simulator the app's sessions and CI use, so the check reuses their builds.
CHECK_XCODE_DESTINATION="platform=iOS Simulator,name=iPhone 18 Pro Max"
CHECK_XCODE_ARCHS=arm64

# The check builds the app and the Gallery, shaders included, inside Claude Code's sandbox too. There
# it skips the xcode step only when a one-line shader doesn't compile, as when the toolchain's install
# or its asset lookup fails; `xcrun metal --version` can succeed while compiling fails. Outside the
# sandbox it always builds: `xcrun metal` can fail there while the build itself compiles.
metal_compiles() {
  local dir rc
  dir=$(mktemp -d "${TMPDIR:-/tmp}/check-metal.XXXXXX") || return 1
  printf 'kernel void probe() {}\n' > "$dir/probe.metal"
  xcrun -sdk iphonesimulator metal -c "$dir/probe.metal" -o "$dir/probe.air" >/dev/null 2>&1
  rc=$?
  rm -rf "$dir"
  return $rc
}
if [ "$CHECK_IN_SANDBOX" = 1 ] && [ "$CHECK_MODE" != staged ] && ! metal_compiles; then
  CHECK_SKIP="${CHECK_SKIP:+$CHECK_SKIP,}xcode"
  printf 'skip  %-9s %s\n' xcode "the Metal toolchain can't compile (Alex: \`xcodebuild -downloadComponent MetalToolchain\`)"
fi

# The source lint's rules (Gallery/Tests/SourceLintTests.swift) where GalleryTests doesn't scan.
# git grep reads comments too, so a comment that quotes a forbidden spelling fails as well.
rule_paths=(':(glob)App/Sources/**/*.swift' ':(glob)Extensions/**/*.swift' ':(glob)Packages/ModelViewer/Sources/**/*.swift'
  ':(glob)Packages/CaptureKit/Sources/**/*.swift' ':(glob)Packages/LiveActivityShared/Sources/**/*.swift')

# rule_grep <rule> <fix> <extended regex>: fail with each matching line, its rule and the fix.
rule_grep() {
  local rule=$1 fix=$2 pattern=$3 hits
  hits=$(git grep -n -E "$pattern" -- "${rule_paths[@]}") || return 0
  printf '%s\n' "$hits" | sed "s|^|error: |; s|\$| (breaks $rule. Fix: $fix)|"
  return 1
}

rule_checks() {
  local failed=0
  rule_grep UI-53 "leave .tint(_:) off below the root, and apply it only to the view whose tint changes" \
    '\.tint\( *nil *\)|\.tint\(([^()]|\([^()]*\))*\?([^()]|\([^()]*\))*[^A-Za-z0-9_.]nil([^A-Za-z0-9_]|$)' || failed=1
  rule_grep UI-13 "a public API, or a wrapper in ForgeUI's Kit/Adaptations.swift" \
    '(^|[^f]|[^l]f|[^e]lf|[^s]elf)\._[A-Za-z]|(^|[^A-Za-z0-9_])_(UI|NS|SwiftUI)[A-Z]|_printChanges\(|NS(ClassFromString|SelectorFromString)\(' || failed=1
  rule_grep SWIFT-6 "@MainActor or await MainActor.run; a comment says why where nothing else will do" \
    'DispatchQueue\.main([^A-Za-z0-9_]|$)' || failed=1
  rule_grep "SWIFTUI-17, SWIFTUI-6" "today's spelling, in docs/conventions/swiftui.md's Spellings table" \
    '\.foregroundColor\(|\.cornerRadius\(|Section\(header:|\.navigationBar(Leading|Trailing)|PreviewProvider|ObservableObject|SwitchToggleStyle\( *tint:|NavigationLink\((([^()]|\([^()]*\))*[^A-Za-z0-9_])?destination: *([^ {]|$)' || failed=1
  return $failed
}

repo_checks() {
  if [ "$CHECK_MODE" = all ] || changed '\.swift$'; then
    run rules "the source lint's rules in App, Extensions and the other UI packages" rule_checks
  fi
  if [ "$CHECK_MODE" = all ] || changed '\.swift$|^docs/conventions/|^tools/rules/'; then
    run rule-paths "every view and test file loads its rulebooks (tools/rules/loaded.py)" python3 tools/rules/loaded.py --check
  fi
}
