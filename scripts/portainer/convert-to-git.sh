#!/usr/bin/env bash
# Convert a NON-Git Portainer stack into a Git-backed stack with the SAME name, env and compose.
# Portainer has no in-place conversion API, so this DELETES the stack (compose down: removes the
# stack's containers, keeps volumes/bind mounts) and recreates it from the homelab repo.
#
# usage: convert-to-git.sh <stackId> <stackName> <endpointId>
#   e.g. convert-to-git.sh 12 my-stack 1
# Check health after EACH one before starting the next; rollback.sh restores from backup.
#
# Preconditions it enforces: backup exists, stack is not already Git-backed, name/endpoint match,
# and the deployed compose is identical to the repo file on origin/main (ignoring trailing newline).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"

ID="${1:?stackId}"; NAME="${2:?stackName}"; EP="${3:?endpointId}"
REPO_URL="${HOMELAB_REPO_URL:?set in scripts/.env}"
REPO_DIR="${HOMELAB_REPO_DIR:-$(cd "$HERE/../.." && pwd)}"   # only used for `git fetch`/`git show`

"$HERE/backup.sh" "$ID" "$EP"                       # (re)writes $B/stack$ID.json + .compose.yml

jq -e --arg n "$NAME" --argjson e "$EP" '.GitConfig==null and .Name==$n and .EndpointId==$e' \
  "$B/stack$ID.json" >/dev/null || { echo "precondition failed: stack $ID is not a non-Git '$NAME' on endpoint $EP" >&2; exit 1; }

git -C "$REPO_DIR" fetch -q origin main
# $(...) strips trailing newlines: jq -r adds one to the deployed text, so compare ignoring them
if [ "$(cat "$B/stack$ID.compose.yml")" != "$(git -C "$REPO_DIR" show "origin/main:$NAME/docker-compose.yml")" ]; then
  echo "ABORT: deployed compose differs from origin/main:$NAME/docker-compose.yml." >&2
  echo "The deployed stack is the source of truth: fix the repo via a PR (a human merges it), then rerun." >&2
  diff "$B/stack$ID.compose.yml" <(git -C "$REPO_DIR" show "origin/main:$NAME/docker-compose.yml") >&2 || true
  exit 1
fi

snap "$EP" "$NAME" "$B/pre-$NAME.json"
echo "pre-change containers:"; jq -c '{Name,Id,ImageId,State}' "$B/pre-$NAME.json"

BODY=$(jq -c --arg n "$NAME" --arg url "$REPO_URL" '{
  name:$n, repositoryURL:$url, repositoryReferenceName:"refs/heads/main",
  composeFile:($n+"/docker-compose.yml"), repositoryAuthentication:false,
  autoUpdate:{interval:"5m", forcePullImage:false, forceUpdate:false},
  env:[.Env[]|{name,value}]}' "$B/stack$ID.json")

T0=$(date +%s)
echo "delete: HTTP $(api -o /dev/null -w '%{http_code}' -X DELETE "$P/stacks/$ID?endpointId=$EP&external=false")"
T1=$(date +%s)
echo "$BODY" | api -w '\nHTTP %{http_code}\n' -X POST -H 'Content-Type: application/json' -d @- \
  "$P/stacks/create/standalone/repository?endpointId=$EP" > "$B/create-$NAME.out"
T2=$(date +%s)
tail -1 "$B/create-$NAME.out"
head -n -1 "$B/create-$NAME.out" | jq -r 'if .Id then "new stack id: \(.Id)  git: \(.GitConfig!=null)  autoUpdate: \(.AutoUpdate)" else (.message // .details // .) end'
echo "downtime-ish: delete ${T1}-${T0}=$((T1-T0))s, create $((T2-T1))s"

sleep 15
snap "$EP" "$NAME" "$B/post-$NAME.json"
echo "post-change containers:"; jq -c '{Name,Id,ImageId,State}' "$B/post-$NAME.json"
echo "image ids before vs after (must match unless :latest was re-pulled):"
diff <(jq -r '[.Name,.ImageId]|@tsv' "$B/pre-$NAME.json") <(jq -r '[.Name,.ImageId]|@tsv' "$B/post-$NAME.json") && echo "  identical"
echo "NOW verify the app on its LAN port (see the handoff note) before converting the next stack."
unset TOKEN BODY
