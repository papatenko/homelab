#!/usr/bin/env bash
# Enable Portainer GitOps polling (5m) on ONE existing Git-backed stack, with proof that no container
# was recreated. This does NOT redeploy; it only changes the stack's Git/auto-update settings.
#
# usage: autoupdate.sh <stackId> snap|enable|verify|all
#   snap    save container ids/created/images for the stack before changing anything
#   enable  POST /api/stacks/<id>/git?endpointId=<ep>  (AutoUpdate.Interval=5m, same env, same ref)
#   verify  check AutoUpdate is on, env names unchanged, and containers unchanged vs the snapshot
#           (run it again after ~6 minutes: the first poll redeploys once because ConfigHash is old)
#   all     snap + enable, then tells you to run verify later
#
# NOTE: the `POST /stacks/<id>/git` body shape is untested here (the original run was blocked before
# the first write). If Portainer 2.39.x rejects it, read the 400 message, or set "Automatic updates"
# for the stack in the Portainer UI (Stacks > <stack> > Git configuration), then run `verify`.
# DO NOT use /git/redeploy for this: it redeploys immediately.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"
ID="${1:?stackId}"; CMD="${2:?snap|enable|verify|all}"

J=$(api "$P/stacks/$ID")
NAME=$(jq -r .Name <<<"$J"); EP=$(jq -r .EndpointId <<<"$J"); PROJ=$(tr '[:upper:]' '[:lower:]' <<<"$NAME")
jq -e '.GitConfig!=null' <<<"$J" >/dev/null || { echo "stack $ID ($NAME) is not Git-backed: use convert-to-git.sh" >&2; exit 1; }
case "$EP" in 3|4|7|8) ;; *) echo "stack $ID is on endpoint $EP which Portainer no longer lists (orphaned): skipping" >&2; exit 2;; esac

do_snap()   { snap "$EP" "$PROJ" "$B/au-$ID.before.json"; echo "snapshot: $(wc -l <"$B/au-$ID.before.json") containers of project '$PROJ'"; }
do_enable() {
  [ -s "$B/au-$ID.before.json" ] || { echo "run snap first" >&2; exit 1; }
  BODY=$(jq -c '{
    AutoUpdate:{Interval:"5m", ForcePullImage:false, ForceUpdate:false},
    RepositoryReferenceName:(if (.GitConfig.ReferenceName//"")=="" then "refs/heads/main" else .GitConfig.ReferenceName end),
    RepositoryAuthentication:false,
    Env:[.Env[]|{name,value}]}' <<<"$J")
  echo "enable: HTTP $(echo "$BODY" | api -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -d @- "$P/stacks/$ID/git?endpointId=$EP")"
}
do_verify() {
  local J2; J2=$(api "$P/stacks/$ID")
  jq -r '"AutoUpdate: \(.AutoUpdate)\nref: \(.GitConfig.ReferenceName)  hash: \(.GitConfig.ConfigHash[0:7])"' <<<"$J2"
  diff <(jq -r '[.Env[].name]|sort|join(",")' <<<"$J") <(jq -r '[.Env[].name]|sort|join(",")' <<<"$J2") && echo "env names unchanged"
  snap "$EP" "$PROJ" "$B/au-$ID.after.json"
  if diff <(jq -c '{Id,Created,ImageId}' "$B/au-$ID.before.json") <(jq -c '{Id,Created,ImageId}' "$B/au-$ID.after.json") >/dev/null; then
    echo "containers UNCHANGED (same ids/created/images)"
  else
    echo "!! containers CHANGED since snapshot:"; diff <(jq -c '{Name,Id,Created,ImageId}' "$B/au-$ID.before.json") <(jq -c '{Name,Id,Created,ImageId}' "$B/au-$ID.after.json") || true
  fi
}
case "$CMD" in
  snap) do_snap;; enable) do_enable;; verify) do_verify;;
  all) do_snap; do_enable; echo "wait ~6 min for the first poll, then: $0 $ID verify";;
  *) echo "unknown command" >&2; exit 1;;
esac
unset TOKEN
