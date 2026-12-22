#!/usr/bin/env bash
# Update OpenViking client credentials on each configured host.
set -euo pipefail
set +x

ENV_FILE="$(dirname "${BASH_SOURCE[0]}")/../.env"
[[ -r "$ENV_FILE" ]] || { echo "Missing $ENV_FILE; copy example.env to .env and fill it in." >&2; exit 2; }
# shellcheck disable=SC1090
. "$ENV_FILE"
: "${OPENVIKING_URL:?set in scripts/.env}" "${OPENVIKING_HOSTS:?set in scripts/.env}" "${HERMES_SSH_HOST:?set in scripts/.env}"

PYCODE=$(cat <<'PY'
import json
import os
import stat
import sys
import tempfile

def update(path, key):
    path = os.path.expanduser(path)
    if not os.path.isfile(path):
        print("MISSING config")
        raise SystemExit(3)
    with open(path, encoding="utf-8") as f:
        config = json.load(f)
    if os.path.basename(path) == "ovcli.conf.hermes":
        if config.get("url") != "__OPENVIKING_URL__" or config.get("actor_peer_id") != "hermes":
            raise SystemExit("Hermes OpenViking config does not match the expected endpoint and actor.")
    config["api_key"] = key
    mode = 0o600
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".ovcli.")
    try:
        try:
            os.fchmod(fd, mode)
        except (AttributeError, OSError):
            os.chmod(tmp, mode)
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(config, f, indent=2)
            f.write("\n")
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except FileNotFoundError:
            pass
        raise
    print("OK config updated")

if sys.argv[1] == "--self-test":
    import tempfile
    with tempfile.TemporaryDirectory() as d:
        p = os.path.join(d, "ovcli.conf.hermes")
        with open(p, "w", encoding="utf-8") as f:
            json.dump({"url": "__OPENVIKING_URL__", "api_key": "old-test", "actor_peer_id": "hermes"}, f)
        os.chmod(p, 0o600)
        update(p, "new-test-only")
        result = json.load(open(p, encoding="utf-8"))
        assert result == {"url": "__OPENVIKING_URL__", "api_key": "new-test-only", "actor_peer_id": "hermes"}
        assert stat.S_IMODE(os.stat(p).st_mode) == 0o600
        try:
            update(os.path.join(d, "missing.conf"), "new-test-only")
        except SystemExit as error:
            assert error.code == 3
        else:
            raise AssertionError("missing config was treated as success")
        with open(p, "w", encoding="utf-8") as f:
            json.dump({"url": "https://unexpected.example", "api_key": "old-test", "actor_peer_id": "hermes"}, f)
        try:
            update(p, "new-test-only")
        except SystemExit as error:
            assert "expected endpoint and actor" in str(error)
        else:
            raise AssertionError("unexpected Hermes endpoint was accepted")
    print("self-test passed")
else:
    key = sys.stdin.read()
    if not key:
        raise SystemExit("empty key input")
    update(sys.argv[1], key)
PY
)
PYCODE="${PYCODE//__OPENVIKING_URL__/$OPENVIKING_URL}"
REMOTE_PYCODE=$(printf '%s' "$PYCODE" | base64 | tr -d '\n')

config_path_for_host() {
  case "$1" in
    "$HERMES_SSH_HOST") printf '%s\n' '~/.openviking/ovcli.conf.hermes' ;;
    *) printf '%s\n' '~/.openviking/ovcli.conf' ;;
  esac
}

if [[ "${1:-}" == "--self-test" ]]; then
  [[ "$(config_path_for_host "$HERMES_SSH_HOST")" == '~/.openviking/ovcli.conf.hermes' ]]
  [[ "$(config_path_for_host some-other-host)" == '~/.openviking/ovcli.conf' ]]
  python3 -c "$PYCODE" --self-test
  exit
fi

[[ -r "$HOME/.openviking/ovcli.conf" && -w "$HOME/.openviking/ovcli.conf" ]] || {
  echo 'Local OpenViking config is not readable and writable.' >&2
  exit 2
}
preflight_failed=0
for host in $OPENVIKING_HOSTS; do
  config_path=$(config_path_for_host "$host")
  if [[ "$host" == "$HERMES_SSH_HOST" ]]; then
    validation="assert d.get(\"url\")==\"$OPENVIKING_URL\" and d.get(\"actor_peer_id\")==\"hermes\""
  else
    validation='pass'
  fi
  if ! ssh -T -o BatchMode=yes -o ConnectTimeout=5 "$host" \
    "python3 -c 'import json,os; p=os.path.expanduser(\"$config_path\"); assert os.access(p,os.R_OK|os.W_OK); d=json.load(open(p)); $validation'" \
    >/dev/null 2>&1; then
    echo "NOT READY host: $host (config unavailable or SSH failed)" >&2
    preflight_failed=1
  fi
done
(( preflight_failed == 0 )) || exit 1

if [[ -t 0 ]]; then
  IFS= read -r -s -p 'New OpenViking API key: ' NEW_KEY
  printf '\n' >&2
else
  IFS= read -r NEW_KEY || [[ -n "${NEW_KEY:-}" ]]
fi
[[ -n "${NEW_KEY:-}" ]] || { echo 'No key received.' >&2; exit 2; }

apply_local() {
  printf '%s' "$NEW_KEY" | python3 -c "$PYCODE" "$HOME/.openviking/ovcli.conf"
}

apply_remote() {
  local host="$1"
  local config_path
  config_path=$(config_path_for_host "$host")
  if printf '%s' "$NEW_KEY" | ssh -T "$host" "python3 -c \"exec(__import__('base64').b64decode('$REMOTE_PYCODE'))\" '$config_path'"; then
    return 0
  fi
  echo "FAILED host: $host" >&2
  return 1
}

failed=0
hermes_updated=0
apply_local || failed=1
for host in $OPENVIKING_HOSTS; do
  if apply_remote "$host"; then
    [[ "$host" != "$HERMES_SSH_HOST" ]] || hermes_updated=1
  else
    failed=1
  fi
done
if (( hermes_updated )); then
  if ! ssh -T -o BatchMode=yes -o ConnectTimeout=5 "$HERMES_SSH_HOST" 'systemctl restart hermes-gateway.service'; then
    echo 'FAILED host: hermes (gateway restart)' >&2
    failed=1
  else
    echo 'Hermes gateway restarted.'
  fi
fi
unset NEW_KEY
(( failed == 0 )) || exit 1
echo 'Key update complete. Restart any other long-running clients that cache OpenViking credentials.'
