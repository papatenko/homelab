#!/bin/bash
# Prune Docker images created over 30 days ago, then report the result to Kuma.
# The Push URL is a secret: it comes from the systemd credential, is validated,
# and reaches curl on stdin so it never appears in arguments or logs.
set -u

docker=${DOCKER_BIN:-/usr/bin/docker}
curl=${CURL_BIN:-/usr/bin/curl}

url=$(<"${CREDENTIALS_DIRECTORY:-/nonexistent}/push-url") 2>/dev/null
# Plain http(s) URL without whitespace, quotes, backslashes, shell or curl-config metacharacters, query or fragment.
if [[ ! $url =~ ^https?://[A-Za-z0-9._~:/@%+-]+$ ]]; then
    echo 'Invalid or missing heartbeat credential; nothing was pruned' >&2
    exit 1
fi

status=up
"$docker" image prune --all --filter until=720h --force || status=down

if ! printf 'url = "%s?status=%s&msg=%s"\n' "$url" "$status" "$status" |
    "$curl" --silent --fail --max-time 15 --proto '=http,https' --output /dev/null --config - 2>/dev/null; then
    echo 'Heartbeat delivery failed' >&2
    exit 1
fi

[[ $status == up ]]
