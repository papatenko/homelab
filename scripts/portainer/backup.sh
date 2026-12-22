#!/usr/bin/env bash
# Save a stack's full definition (metadata + env incl. secrets) and deployed compose to the
# PRIVATE backup dir ($PORTAINER_GITOPS_BACKUP_DIR, default ~/.cache/portainer-gitops-backups, mode 700).
# usage: backup.sh <stackId> [endpointId]    (endpointId is informational only)
# These files contain secrets: never print them, never copy them into the vault or the repo.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"
ID="${1:?stackId}"
api "$P/stacks/$ID"       > "$B/stack$ID.json"
api "$P/stacks/$ID/file"  | jq -r .StackFileContent > "$B/stack$ID.compose.yml"
chmod 600 "$B/stack$ID.json" "$B/stack$ID.compose.yml"
jq -r '"backup stack \(.Id) \(.Name) endpoint=\(.EndpointId) git=\(.GitConfig!=null) env=[\([.Env[].name]|join(","))]"' "$B/stack$ID.json"
unset TOKEN
