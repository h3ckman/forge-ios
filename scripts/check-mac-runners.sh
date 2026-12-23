#!/bin/sh
# SPDX-License-Identifier: MPL-2.0
# Checks where apple.yml's Mac jobs run (forge D-72): every macOS job's runs-on is the fork guard
# with MAC_RUNNER, so a fork's pull request never reaches a paid runner; the testflight job, which
# signs, stays on GitHub's xcode-27 behind the testflight environment; and nothing under .github/
# names the retired APP_RUNNER. ci.yml runs it on Linux, so a new Mac job can't skip the guard.
# Usage: ./scripts/check-mac-runners.sh
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
workflow="$root/.github/workflows/apple.yml"
[ -f "$workflow" ] || { echo "error: $workflow not found" >&2; exit 1; }

# shellcheck disable=SC2016 # the GitHub expression is literal text, not shell
guard='${{ (github.event_name == '\''pull_request'\'' && github.event.pull_request.head.repo.full_name != github.repository) && '\''xcode-27'\'' || vars.MAC_RUNNER || '\''xcode-27'\'' }}'

failed=0

# One line per job under `jobs:`: "<job> <tab> <runs-on value> <tab> <environment value>".
# A job's keys sit at four spaces; anything else under it is deeper and ignored. A runs-on or
# environment written as a block (a list, or `group:`/`labels:`) reads as empty here and fails.
jobs=$(awk '
  function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+(#.*)?$/, "", s); return s }
  function flush() { if (job != "") printf "%s\t%s\t%s\n", job, (has_runs ? runs : "<none>"), env }
  /^[^ #]/ { in_jobs = ($0 ~ /^jobs:[ \t]*$/); next }
  !in_jobs { next }
  /^  [A-Za-z0-9_-]+:[ \t]*$/ { flush(); job = $1; sub(/:$/, "", job); runs = ""; has_runs = 0; env = ""; next }
  /^    runs-on:/ { v = $0; sub(/^    runs-on:/, "", v); runs = trim(v); has_runs = 1; next }
  /^    environment:/ { v = $0; sub(/^    environment:/, "", v); env = trim(v); next }
  END { flush() }
' "$workflow")

[ -n "$jobs" ] || { echo "error: apple.yml: found no jobs under jobs:" >&2; exit 1; }

tab=$(printf '\t')
while IFS="$tab" read -r job runs env; do
  case "$runs" in
    ubuntu-*) continue ;;
  esac
  if [ "$job" = testflight ]; then
    if [ "$runs" != xcode-27 ]; then
      echo "error: apple.yml: job testflight runs on '$runs'; it signs, so it stays on GitHub's runner: runs-on: xcode-27" >&2
      failed=1
    fi
    if [ "$env" != testflight ]; then
      echo "error: apple.yml: job testflight has environment '${env:-<none>}'; it needs environment: testflight, whose reviewer approves each upload" >&2
      failed=1
    fi
    continue
  fi
  if [ "$runs" != "$guard" ]; then
    echo "error: apple.yml: job $job runs on '$runs'; a macOS job's runs-on must be exactly, on one line:" >&2
    echo "    runs-on: $guard" >&2
    failed=1
  fi
done <<EOF
$jobs
EOF

if hits=$(grep -rn 'APP_RUNNER' "$root/.github"); then
  printf '%s\n' "$hits" | sed "s|^$root/||; s|^|error: |; s|\$| (APP_RUNNER is retired: MAC_RUNNER names the Mac runner)|" >&2
  failed=1
fi

if [ "$failed" = 0 ]; then
  echo "ok: apple.yml's macOS jobs run behind the fork guard, and testflight stays on xcode-27 behind its environment"
fi
exit "$failed"
