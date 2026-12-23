#!/bin/sh
# SPDX-License-Identifier: MPL-2.0
# Checks where the workflows' Mac jobs run (forge D-72): in every file in .github/workflows, every
# job's runs-on that isn't an ubuntu-* label is the fork guard with MAC_RUNNER, so the workflows
# as merged never send a fork's pull request to a paid runner; no workflow with such a job is
# triggered by pull_request_target, which the guard's event check doesn't see; apple.yml's testflight job, which
# signs, stays on GitHub's xcode-27 behind the testflight environment; and nothing under .github/
# names the retired APP_RUNNER. ci.yml runs it on Linux, so a new Mac job can't skip the guard.
# A fork's pull request can edit both the workflows and this script, so the gate against a hostile
# fork is the repository's "Require approval for all external contributors" setting (forge D-72).
# Usage: ./scripts/check-mac-runners.sh [repository root, default this one]
set -eu

root=$(cd "${1:-$(dirname "$0")/..}" && pwd)
[ -f "$root/.github/workflows/apple.yml" ] || { echo "error: $root/.github/workflows/apple.yml not found" >&2; exit 1; }

# shellcheck disable=SC2016 # the GitHub expression is literal text, not shell
guard='${{ (github.event_name == '\''pull_request'\'' && github.event.pull_request.head.repo.full_name != github.repository) && '\''xcode-27'\'' || vars.MAC_RUNNER || '\''xcode-27'\'' }}'

failed=0

# One line per job under `jobs:`: "<job> TAB <runs-on> TAB <environment> TAB <uses> TAB <runs-on count>",
# with a placeholder for an empty value, since read joins empty tab-separated fields. A job's keys
# sit at four spaces; anything deeper is ignored. A runs-on or environment written as a block (a
# list, or `group:`/`labels:`) reads as <block> and fails.
list_jobs() {
  awk '
    function value(s, key) { sub("^    " key ":", "", s); sub(/^[ \t]+/, "", s); sub(/[ \t]*(#.*)?$/, "", s); return s == "" ? "<block>" : s }
    function flush() { if (job != "") printf "%s\t%s\t%s\t%s\t%d\n", job, (count ? runs : "<none>"), (env == "" ? "<none>" : env), (uses ? "uses" : "-"), count }
    /^[^ #]/ { in_jobs = ($0 ~ /^jobs:[ \t]*(#.*)?$/); next }
    !in_jobs { next }
    /^  [A-Za-z0-9_-]+:[ \t]*(#.*)?$/ { flush(); job = $1; sub(/:.*$/, "", job); runs = ""; count = 0; env = ""; uses = 0; next }
    /^    runs-on:/ { runs = value($0, "runs-on"); count++; next }
    /^    environment:/ { env = value($0, "environment"); next }
    /^    uses:/ { uses = 1; next }
    END { flush() }
  ' "$1"
}

# Whether the workflow's top-level `on:` names pull_request_target, inline or as a key. That
# trigger runs for a fork's pull request with event_name pull_request_target, which the guard's
# `github.event_name == 'pull_request'` doesn't catch.
on_pull_request_target() {
  awk '
    /^on:/ { in_on = 1; if ($0 ~ /pull_request_target/) found = 1; next }
    /^[^ #]/ { in_on = 0 }
    in_on && /^[ \t]*[^#]*pull_request_target/ { found = 1 }
    END { exit !found }
  ' "$1"
}

tab=$(printf '\t')
for workflow in "$root"/.github/workflows/*.yml "$root"/.github/workflows/*.yaml; do
  [ -f "$workflow" ] || continue
  file=${workflow##*/}
  jobs=$(list_jobs "$workflow")
  if [ -z "$jobs" ]; then
    echo "error: $file: found no jobs under jobs:" >&2
    failed=1
    continue
  fi
  mac_jobs=""
  while IFS="$tab" read -r job runs env uses count; do
    if [ "$count" -gt 1 ]; then
      echo "error: $file: job $job has $count runs-on lines; it needs exactly one" >&2
      failed=1
      continue
    fi
    # A call to a reusable workflow runs where that workflow's own jobs say.
    if [ "$uses" = uses ] && [ "$runs" = "<none>" ]; then continue; fi
    case "$runs" in
      ubuntu-*) continue ;;
    esac
    mac_jobs="$mac_jobs $job"
    if [ "$file" = apple.yml ] && [ "$job" = testflight ]; then
      if [ "$runs" != xcode-27 ]; then
        echo "error: apple.yml: job testflight runs on '$runs'; it signs, so it stays on GitHub's runner: runs-on: xcode-27" >&2
        failed=1
      fi
      if [ "$env" != testflight ]; then
        echo "error: apple.yml: job testflight has environment '$env'; it needs environment: testflight, whose reviewer approves each upload" >&2
        failed=1
      fi
      continue
    fi
    if [ "$runs" != "$guard" ]; then
      echo "error: $file: job $job runs on '$runs'; a job off ubuntu-* must run on exactly, on one line:" >&2
      echo "    runs-on: $guard" >&2
      failed=1
    fi
  done <<EOF
$jobs
EOF
  if [ -n "$mac_jobs" ] && on_pull_request_target "$workflow"; then
    echo "error: $file: triggered by pull_request_target, which the fork guard doesn't cover, and it has jobs off ubuntu-*:$mac_jobs. Use pull_request." >&2
    failed=1
  fi
done

if hits=$(grep -rn 'APP_RUNNER' "$root/.github"); then
  printf '%s\n' "$hits" | sed "s|^$root/||; s|^|error: |; s|\$| (APP_RUNNER is retired: MAC_RUNNER names the Mac runner)|" >&2
  failed=1
fi

if [ "$failed" = 0 ]; then
  echo "ok: every job off ubuntu-* runs behind the fork guard, and testflight stays on xcode-27 behind its environment"
fi
exit "$failed"
