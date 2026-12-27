# Immich update policy and alerts

The two app containers follow the `v4` major tag. Watchtower updates them after
its normal waiting period. The database and Redis images are pinned and excluded from
Watchtower. A new major version is never picked up automatically.

## Alerts

Three Uptime Kuma monitors, each using the existing notification channel. Nothing
here is deployed automatically: create them in Uptime Kuma.

| Monitor | Type | URL | Passes when |
|---|---|---|---|
| Health | HTTP keyword | `http://<app-host>:2283/api/server/ping` | body contains `pong` |
| New major version | HTTP JSON query | `https://api.github.com/repos/immich-app/immich/releases/latest` | `$substringBefore(tag_name, ".")` equals `v4` |
| Release compose file changed | HTTP JSON query | `https://api.github.com/repos/immich-app/immich/releases/latest` | `assets[name="docker-compose.yml"].digest` equals the reviewed digest below |

Reviewed digest (v4.0.1):
`sha256:d96e7d9233b5117318b7b63576ad16ea85d92d9b633ffd0c70dad0fb132cd42f`

Check the GitHub monitors every 6 hours; unauthenticated API requests are rate
limited.

## When an alert fires

- New major version: read its migration guide and back up both the library and the
  database before changing the tag.
- Compose file changed: compare the new release file with this folder, apply what
  matters, then update the digest here and in the monitor.
