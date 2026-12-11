#!/bin/sh
# SPDX-License-Identifier: MPL-2.0
#
# Copies forge's AI instruction sets, eval sets, Create templates and the CSG program schema into this package, which
# ships them with the app (forge D-51). Run it after the content changes in forge:
#   Packages/ForgeAI/sync-content.sh [path/to/forge]     (default: ../forge beside this repo)
# The copies are committed, so builds never need forge; Content/SOURCE names the forge commit
# that last changed them.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
forge=${1:-"$here/../../../forge"}
content="$here/Sources/ForgeAI/Content"
[ -d "$forge/ai" ] || { echo "No ai/ in $forge" >&2; exit 1; }
rm -rf "$content/ai" "$content/templates" "$content/spec"
mkdir -p "$content/ai/evals" "$content/templates" "$content/spec"
cp "$forge"/ai/*.json "$content/ai/"
cp "$forge"/ai/evals/*.json "$content/ai/evals/"
cp "$forge/design/templates/create-templates.json" "$content/templates/"
cp "$forge/spec/csg-program.schema.json" "$content/spec/"
# The last forge commit that changed what is copied, not forge's HEAD.
commit=$(git -C "$forge" log -1 --format=%h -- ai design/templates/create-templates.json spec/csg-program.schema.json 2>/dev/null || echo unknown)
printf 'forge %s\n' "$commit" > "$content/SOURCE"
echo "Copied forge $commit into $content"
