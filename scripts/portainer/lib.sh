#!/usr/bin/env bash
# Shared helpers for the portainer-gitops scripts. SOURCE this file, do not run it.
#
# Provides:  P (Portainer API base), B (private backup dir), api() (curl with auth), snap()
# Secrets:   the Portainer API token is read from Bitwarden Secrets Manager (key name
#            PORTAINER_API_TOKEN) into the shell variable TOKEN. It is never printed.
#            NEVER run an unscoped `bws secret list` (it prints every secret value);
#            this file filters to the single id inside the pipe, on purpose.

set -euo pipefail
umask 077

ENV_FILE="$(dirname "${BASH_SOURCE[0]}")/../.env"
[[ -r "$ENV_FILE" ]] || { echo "Missing $ENV_FILE; copy example.env to .env and fill it in." >&2; exit 2; }
# shellcheck disable=SC1090
. "$ENV_FILE"
: "${PORTAINER_URL:?set in scripts/.env}"
P="$PORTAINER_URL"
# Backups contain stack env values (secrets). Keep them OUTSIDE the vault and the repo.
B="${PORTAINER_GITOPS_BACKUP_DIR:-$HOME/.cache/portainer-gitops-backups}"
mkdir -p "$B"
chmod 700 "$B"

set -a
# shellcheck disable=SC1091
. "$HOME/.env.bitwarden"   # exports BWS_ACCESS_TOKEN only
set +a

_ID=$(bws secret list -o json 2>/dev/null | jq -r '.[]|select(.key=="PORTAINER_API_TOKEN")|.id' | head -1)
[ -n "${_ID:-}" ] || { echo "PORTAINER_API_TOKEN not found in BWS" >&2; exit 1; }
TOKEN=$(bws secret get "$_ID" -o json 2>/dev/null | jq -r .value)
unset _ID
[ -n "${TOKEN:-}" ] || { echo "could not read token" >&2; exit 1; }

# api <curl args...>   e.g. api "$P/stacks" | jq ...
api() { curl -sk -H "X-API-Key: $TOKEN" "$@"; }

# snap <endpointId> <compose-project-name> <outfile>
# Writes a JSON-lines snapshot (container id, image id, created, state, ports, mounts) for every
# container of a compose project. Used to prove a change did not recreate or alter containers.
snap() {
  local ep="$1" proj="$2" out="$3" filt
  filt=$(jq -rn --arg p "$proj" '{label:["com.docker.compose.project=\($p)"]}|tojson|@uri')
  api "$P/endpoints/$ep/docker/containers/json?all=1&filters=$filt" | jq -r '.[].Id' | while read -r id; do
    api "$P/endpoints/$ep/docker/containers/$id/json" | jq -c '{
      Id:.Id[0:12], Name, Created, ImageId:.Image[0:19], ImageRef:.Config.Image,
      State:{Status:.State.Status, Health:(.State.Health.Status // null), StartedAt:.State.StartedAt, Restarts:.RestartCount},
      Ports:.HostConfig.PortBindings,
      Mounts:[.Mounts[]|{Type,Source,Destination,RW}]}'
  done | sort > "$out"
}
