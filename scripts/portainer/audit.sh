#!/usr/bin/env bash
# Read-only audit of every Portainer stack:
#   1. how many are Git-backed, and which are not
#   2. Git-backed stacks with GitOps auto-update OFF
#   3. for each of those: does the DEPLOYED compose equal the repo's origin/main version? (SAFE vs DRIFT)
#   4. stacks on environments Portainer no longer lists (orphans)
# usage: audit.sh            (no arguments; writes nothing except temp files under $B/audit)
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"
REPO_DIR="${HOMELAB_REPO_DIR:-$(cd "$HERE/../.." && pwd)}"
git -C "$REPO_DIR" fetch -q origin main
mkdir -p "$B/audit"

ENDPOINTS=$(api "$P/endpoints" | jq -r '[.[].Id]|join(",")'); echo "live endpoints: $ENDPOINTS"
ALL=$(api "$P/stacks")
echo "$ALL" | jq -r '"TOTAL \(length)  git-backed \([.[]|select(.GitConfig!=null)]|length)  NOT git-backed \([.[]|select(.GitConfig==null)]|length)"'
echo "--- NOT git-backed:";  echo "$ALL" | jq -r '.[]|select(.GitConfig==null)|"  \(.Id)\t\(.Name)\tendpoint=\(.EndpointId)"'
echo "--- git-backed, auto-update OFF (id name endpoint -> compose vs origin/main):"
echo "$ALL" | jq -r '.[]|select(.GitConfig!=null and (.AutoUpdate==null or ((.AutoUpdate.Interval//"")=="" and (.AutoUpdate.Webhook//"")=="")))|[.Id,.Name,.EndpointId,.GitConfig.ConfigFilePath,.GitConfig.ConfigHash]|@tsv' |
while IFS=$'\t' read -r id name ep path hash; do
  if ! grep -qw "$ep" <<<"${ENDPOINTS//,/ }"; then echo "  $id $name ep=$ep ORPHANED (endpoint gone)"; continue; fi
  api "$P/stacks/$id/file" | jq -r .StackFileContent > "$B/audit/dep_$id.yml"
  git -C "$REPO_DIR" show "origin/main:$path" > "$B/audit/repo_$id.yml" 2>/dev/null || { echo "  $id $name ep=$ep path $path missing on origin/main"; continue; }
  # $(cat f) strips trailing newlines: jq -r adds one to the deployed text, so compare ignoring them
  if [ "$(cat "$B/audit/dep_$id.yml")" = "$(cat "$B/audit/repo_$id.yml")" ]; then v=SAFE; else v=DRIFT; fi
  echo "  $id $name ep=$ep compose=$v  (stored hash ${hash:0:7})"
done
echo "--- non-main refs:"; echo "$ALL" | jq -r '.[]|select(.GitConfig!=null and (.GitConfig.ReferenceName!="refs/heads/main"))|"  \(.Id) \(.Name) ref=\(.GitConfig.ReferenceName|if .=="" then "(default)" else . end)"'
unset TOKEN
