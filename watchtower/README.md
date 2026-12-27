# Watchtower

Updates containers once a day, but only to images that are at least 3 days old
(`WATCHTOWER_COOLDOWN_DELAY`), so a bad release has time to be pulled. This also delays security
fixes: update an app by hand when one is urgent.

Optional Portainer stack variables, set per host:

- `WATCHTOWER_DISABLE_CONTAINERS`: comma-separated container names that Watchtower must leave alone.
- `WATCHTOWER_NOTIFICATION_URL`: a [Shoutrrr](https://shoutrrr.nickfedor.com) URL. It is a secret, so
  never commit it. A message is sent only when an update fails.

To exclude a container in its own compose file, use the label
`com.centurylinklabs.watchtower.enable: "false"`.
