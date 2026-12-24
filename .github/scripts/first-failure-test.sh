#!/bin/bash
# SPDX-License-Identifier: AGPL-3.0-only
#
# Tests for first-failure.sh, with stand-ins for xcodebuild that print its test lines. Run on
# Linux by ci.yml's docs job and on a Mac by hand: .github/scripts/first-failure-test.sh
set -uo pipefail
# shellcheck disable=SC2016 # each stand-in is a script for bash -c, quoted so it expands there

here=$(cd "$(dirname "$0")" && pwd)
watcher="$here/first-failure.sh"
work=$(mktemp -d "${TMPDIR:-/tmp}/first-failure-test.XXXXXX")
trap 'rm -rf "$work"' EXIT
failures=0

fail() { echo "FAIL  $1"; failures=$((failures + 1)); }
pass() { echo "ok    $1"; }

# run_watcher <name> <stand-in body>: runs it under the watcher; sets status, out and elapsed.
run_watcher() {
  local start
  start=$(date +%s)
  out=$(cd "$work" && FIRST_FAILURE_GRACE="${GRACE:-20}" "$watcher" bash -c "$2" 2>&1)
  status=$?
  elapsed=$(( $(date +%s) - start ))
}

# A Swift Testing failure: the stand-in stops, writes its "result bundle" on the interrupt, and the
# tests after the failure never run.
rm -f "$work/bundle"
run_watcher swift-testing '
  trap "echo interrupted; echo kept > bundle; exit 130" INT
  echo "◇ Test first() started."
  echo "✘ Test first() recorded an issue at A.swift:3:5: Expectation failed"
  for _ in $(seq 300); do sleep 0.1; done
  echo "◇ Test later() started."'
name="a Swift Testing issue stops the run"
if [ "$status" -ne 0 ] && [ "$elapsed" -lt 15 ] && [[ $out == *"::error::"* ]] && [[ $out != *"later() started"* ]]; then pass "$name"; else fail "$name (status $status, ${elapsed}s): $out"; fi
name="the stopped command still writes its result"
if [ "$(cat "$work/bundle" 2>/dev/null)" = kept ] && [[ $out == *interrupted* ]]; then pass "$name"; else fail "$name: $out"; fi
name="the stop is announced as an error naming the failure"
if [[ $out == *"::error::"*"first() recorded an issue"* ]]; then pass "$name"; else fail "$name: $out"; fi

# xcodebuild puts a zero-width space before some of Swift Testing's lines.
run_watcher zero-width '
  trap "exit 130" INT
  printf "\342\200\213✘ Test entry(_:) recorded an issue with 1 argument snapshot → x at Snapshot.swift:247:25: Issue recorded\n"
  for _ in $(seq 300); do sleep 0.1; done'
name="a line after a zero-width space stops the run"
if [ "$status" -ne 0 ] && [ "$elapsed" -lt 15 ] && [[ $out == *"::error::"* ]]; then pass "$name"; else fail "$name (status $status, ${elapsed}s): $out"; fi

# An XCTest failure.
run_watcher xctest '
  trap "exit 130" INT
  echo "Test Case '"'"'-[ForgeTests.FooTests testBar]'"'"' failed (0.012 seconds)."
  for _ in $(seq 300); do sleep 0.1; done'
name="an XCTest failure stops the run"
if [ "$status" -ne 0 ] && [ "$elapsed" -lt 15 ] && [[ $out == *"::error::"* ]]; then pass "$name"; else fail "$name (status $status, ${elapsed}s): $out"; fi

# A passing run: every line passes through, in order, and the status is the command's.
run_watcher passing '
  echo "◇ Test a() started."
  echo "✔ Test a() passed after 0.1 seconds."
  echo "✘ Test b() recorded a known issue at B.swift:1:1: Known issue"
  printf "no newline at the end"'
name="a passing run passes, its output unchanged"
expected=$'◇ Test a() started.\n✔ Test a() passed after 0.1 seconds.\n✘ Test b() recorded a known issue at B.swift:1:1: Known issue\nno newline at the end'
if [ "$status" -eq 0 ] && [ "$out" = "$expected" ]; then pass "$name"; else fail "$name (status $status): $out"; fi

# A failure no line names (a build error, a crash): the command's own status.
run_watcher unnamed 'echo "** TEST EXECUTE FAILED **"; exit 65'
name="an unnamed failure keeps the command's status"
if [ "$status" -eq 65 ]; then pass "$name"; else fail "$name (status $status): $out"; fi

# A command that ignores the interrupt is terminated after the grace period, and the run fails.
GRACE=2 run_watcher stubborn '
  trap "" INT
  echo "✘ Test a() recorded an issue at A.swift:1:1: Issue recorded"
  for _ in $(seq 300); do sleep 0.1; done'
name="a command that ignores the interrupt is ended after the grace period"
if [ "$status" -ne 0 ] && [ "$elapsed" -lt 15 ] && [[ $out == *"::error::"* ]]; then pass "$name"; else fail "$name (status $status, ${elapsed}s): $out"; fi

# A stopped command that still exits 0 fails the run.
run_watcher zero '
  trap "exit 0" INT
  echo "✘ Test a() recorded an issue at A.swift:1:1: Issue recorded"
  for _ in $(seq 300); do sleep 0.1; done'
name="a stopped command that exits 0 still fails"
if [ "$status" -eq 1 ]; then pass "$name"; else fail "$name (status $status): $out"; fi

# No command is a usage error.
"$watcher" > /dev/null 2>&1
status=$?
name="no command is a usage error"
if [ "$status" -eq 2 ]; then pass "$name"; else fail "$name (status $status)"; fi

# After an interrupt, xcodebuild cleans up its test session before it writes the result bundle:
# 46 s on a desk Mac, more than 120 s on CI's runner (h3ckman/forge-ios run 51474082620, whose
# bundle had no Info.plist). The default grace leaves it ten minutes.
name="the default grace is ten minutes"
if grep -qx 'grace=${FIRST_FAILURE_GRACE:-600}' "$watcher"; then pass "$name"; else fail "$name"; fi

if [ "$failures" -gt 0 ]; then
  echo "$failures failed"
  exit 1
fi
echo "all passed"
