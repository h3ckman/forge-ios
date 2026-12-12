#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-only
#
# First job of the Tester release workflow (docs/guides/testflight.md): is everything there
# for an upload? Reads the four App Store Connect secrets from the environment (only whether
# each is set, never its value) and the version from Config/Base.xcconfig, and checks the
# version has no ios-v release yet. Writes ready, version and tag to $GITHUB_OUTPUT.
# Missing secrets are not a failure: the run ends green with a summary saying what to add.
#
#   ASC_KEY_ID=… ASC_ISSUER_ID=… ASC_KEY=… APPLE_TEAM_ID=… tools/testflight/preflight.sh [app-dir]
# REPO (owner/name) turns on the release check through gh; leave it unset for a local dry run.
set -euo pipefail

app=${1:-.}
# Outside Actions (a local dry run) both go to the terminal.
output() { if [ -n "${GITHUB_OUTPUT:-}" ]; then echo "$1" >> "$GITHUB_OUTPUT"; else echo "output: $1"; fi; }
summary() { if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then cat >> "$GITHUB_STEP_SUMMARY"; else cat; fi; }

version=$(sed -n 's/^MARKETING_VERSION = //p' "$app/Config/Base.xcconfig")
[ -n "$version" ] || { echo "::error::No MARKETING_VERSION in Config/Base.xcconfig"; exit 1; }
tag="ios-v$version"
output "version=$version"
output "tag=$tag"

guide="${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-h3ckman/forge-ios}/blob/main/docs/guides/testflight.md"
missing=()
for name in ASC_KEY_ID ASC_ISSUER_ID ASC_KEY APPLE_TEAM_ID; do
  [ -n "${!name:-}" ] || missing+=("$name")
done
if [ ${#missing[@]} -gt 0 ]; then
  output "ready=false"
  echo "::notice title=TestFlight upload skipped::Missing repository secrets: ${missing[*]}. docs/guides/testflight.md says how to add them."
  {
    echo "### TestFlight upload skipped"
    echo
    echo "These repository secrets aren't set: \`${missing[*]}\`."
    echo "Nothing was built, uploaded or released. Add them as [docs/guides/testflight.md]($guide) describes, then run this workflow again."
  } | summary
  exit 0
fi

case $ASC_KEY in
  *"BEGIN PRIVATE KEY"*) ;;
  *) echo "::error::ASC_KEY isn't a .p8 key: paste the whole file, BEGIN and END lines included"; exit 1 ;;
esac

if [ -n "${REPO:-}" ] && gh release view "$tag" -R "$REPO" >/dev/null 2>&1; then
  echo "::error::$tag already has a release; bump MARKETING_VERSION in Config/Base.xcconfig"
  exit 1
fi

output "ready=true"
echo "Ready to upload $version as $tag."
