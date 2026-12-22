#!/usr/bin/env bash
# Store a BWS machine-account token as a systemd encrypted credential.
set -euo pipefail
set +x

[[ -t 0 ]] || { echo 'Run this from an interactive terminal on the target machine.' >&2; exit 2; }
command -v systemd-creds >/dev/null || { echo 'systemd-creds is required.' >&2; exit 2; }
command -v systemd-run >/dev/null || { echo 'systemd-run is required.' >&2; exit 2; }
command -v bws >/dev/null || { echo 'Install the Bitwarden Secrets Manager CLI first.' >&2; exit 2; }
command -v jq >/dev/null || { echo 'jq is required.' >&2; exit 2; }

read -r -p 'BWS project ID (UUID): ' project_id
[[ "$project_id" =~ ^[[:xdigit:]]{8}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{12}$ ]] || {
  echo 'Project ID must be a UUID.' >&2
  exit 2
}

sudo -v
IFS= read -r -s -p 'BWS machine-account access token: ' token
printf '\n' >&2
[[ -n "$token" ]] || { echo 'No token entered.' >&2; exit 2; }

tmp=$(mktemp "$HOME/.course-rag-bws-token.XXXXXXXX.cred")
stage=''
project_tmp=''
cleanup() {
  unset token
  rm -f -- "${tmp:-}" "${project_tmp:-}"
  if [[ -n "$stage" ]]; then sudo -n rm -f -- "$stage" >/dev/null 2>&1 || true; fi
}
trap cleanup EXIT

printf '%s' "$token" | sudo -n systemd-creds encrypt \
  --with-key=host --name=bitwarden-access-token - "$tmp"
unset token

# Validate the encrypted input through systemd without exposing its contents.
sudo -n systemd-run --system --pipe --quiet --wait --collect \
  --property="User=$(id -un)" \
  --property="WorkingDirectory=$HOME" \
  --property="Environment=HOME=$HOME" \
  --property="Environment=PATH=$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin" \
  --property="Environment=BWS_PROJECT_ID=$project_id" \
  --property="LoadCredentialEncrypted=bitwarden-access-token:$tmp" \
  -- /bin/bash -c '
    set -euo pipefail
    export BWS_ACCESS_TOKEN="$(<"$CREDENTIALS_DIRECTORY/bitwarden-access-token")"
    bws project list --output json |
      env -u BWS_ACCESS_TOKEN jq -e --arg id "$BWS_PROJECT_ID" "any(.[]; .id == \$id)" >/dev/null
    unset BWS_ACCESS_TOKEN
  '

config_dir="$HOME/.config/course-rag-mcp"
install -d -m 700 "$config_dir"
project_tmp=$(mktemp "$config_dir/.project-id.XXXXXXXX")
printf '%s\n' "$project_id" > "$project_tmp"
chmod 600 "$project_tmp"

credential_dir=/etc/credstore.encrypted
credential_path="$credential_dir/course-rag-bws-token.cred"
sudo -n install -d -o root -g root -m 700 "$credential_dir"
stage="$credential_dir/.course-rag-bws-token.$$.cred"
sudo -n install -o root -g root -m 600 "$tmp" "$stage"
sudo -n mv -f -- "$stage" "$credential_path"
stage=''
mv -f -- "$project_tmp" "$config_dir/project-id"
project_tmp=''

echo 'Encrypted BWS credential installed; project access verified.'
