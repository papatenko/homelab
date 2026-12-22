#!/usr/bin/env bash
# Undo convert-to-git.sh: delete any current stack with that name on the endpoint and recreate it
# as a plain (non-Git) stack from the backed-up compose + env.
# usage: rollback.sh <originalStackId> <stackName> <endpointId>
# Needs $B/stack<originalStackId>.json and .compose.yml from backup.sh/convert-to-git.sh.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"
ID="${1:?originalStackId}"; NAME="${2:?stackName}"; EP="${3:?endpointId}"
[ -s "$B/stack$ID.json" ] && [ -s "$B/stack$ID.compose.yml" ] || { echo "no backup for stack $ID in $B" >&2; exit 1; }

CUR=$(api "$P/stacks" | jq -r --arg n "$NAME" --argjson e "$EP" '.[]|select(.Name==$n and .EndpointId==$e)|.Id')
for c in $CUR; do echo "delete current $c: HTTP $(api -o /dev/null -w '%{http_code}' -X DELETE "$P/stacks/$c?endpointId=$EP&external=false")"; done

BODY=$(jq -c --arg n "$NAME" --rawfile f "$B/stack$ID.compose.yml" '{name:$n, stackFileContent:$f, env:[.Env[]|{name,value}]}' "$B/stack$ID.json")
echo "$BODY" | api -w '\nHTTP %{http_code}\n' -X POST -H 'Content-Type: application/json' -d @- \
  "$P/stacks/create/standalone/string?endpointId=$EP" | tail -1
unset TOKEN BODY
