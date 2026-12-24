#!/bin/bash
# SPDX-License-Identifier: AGPL-3.0-only
#
# Runs a test command (apple.yml's `xcodebuild test-without-building`), copies its output through,
# and at the first failed test it prints stops the command as Ctrl-C would: SIGINT to its process
# group, so xcodebuild ends the run and still writes its result bundle. xcodebuild has no flag that
# stops at the first failure; its test flags repeat tests instead.
#
# The status is the command's own, so a failure this misses still fails the run, later; a command
# it stopped that exits 0 anyway gives 1. A command that ignores the interrupt is terminated after
# FIRST_FAILURE_GRACE seconds (default 600). xcodebuild needs that long: after the interrupt it
# cleans up its test session before it writes the bundle, 46 s on a desk Mac and more than 120 s on
# CI's runner, where a TERM at 120 s left a bundle xcresulttool can't read.
#
# Usage: .github/scripts/first-failure.sh <command> [<argument>…]
# Tests: .github/scripts/first-failure-test.sh
set -uo pipefail

if [ $# -eq 0 ]; then
  echo "usage: $0 <command> [<argument>…]" >&2
  exit 2
fi
grace=${FIRST_FAILURE_GRACE:-600}

# A Swift Testing issue ("✘ Test a() recorded an issue …"; a known issue says "a known issue") or
# an XCTest failure ("Test Case '-[A b]' failed …").
swift_testing='✘ Test .* recorded an issue'
xctest="Test [Cc]ase '.*' failed"

work=$(mktemp -d "${TMPDIR:-/tmp}/first-failure.XXXXXX") || exit 2
trap 'rm -rf "$work"' EXIT
mkfifo "$work/out" || exit 2

# Job control gives the command a process group of its own, whose leader is $pid, and keeps
# SIGINT from being ignored, as it would be in a background job without it.
set -m
"$@" > "$work/out" 2>&1 &
pid=$!
set +m

stopped="" timer=""
while IFS= read -r line || [ -n "$line" ]; do
  printf '%s\n' "$line"
  if [ -z "$stopped" ] && { [[ $line =~ $swift_testing ]] || [[ $line =~ $xctest ]]; }; then
    stopped=$line
    echo "::error::Stopped at the first failure: ${line#*✘ }"
    kill -INT -- "-$pid" 2>/dev/null || true
    # Its own output closed, so its sleep never holds this script's output open.
    ( exec >/dev/null 2>&1 </dev/null; sleep "$grace"; kill -TERM -- "-$pid" ) &
    timer=$!
  fi
done < "$work/out"

status=0
wait "$pid" || status=$?
if [ -n "$timer" ]; then kill "$timer" 2>/dev/null; wait "$timer" 2>/dev/null; fi
if [ -n "$stopped" ] && [ "$status" -eq 0 ]; then status=1; fi
exit "$status"
