# Nogon

Nogon is a private, self-hosted search engine for indexed web pages and files.
This stack runs the official container and is intended to remain LAN-only.

## Upstream

- Repository: <https://github.com/asciimoo/nogon>
- Docker documentation: <https://nogon.eu/docs/docker>
- Configuration reference: <https://nogon.eu/docs/configuration>

## Portainer deployment

Create a Git-backed stack named `nogon` using this directory's
`docker-compose.yml`. Keep the `/hister/data` container path when upgrading.

Set these stack variables in Portainer:

- `HISTER_IMAGE`: `ghcr.io/asciimoo/nogon:latest`
- `HISTER_BIND_ADDRESS`: a private bind address, not `0.0.0.0`
- `HISTER_PORT`: `4433`, unless the port is already in use
- `HISTER_BASE_URL`: the URL clients already use, such as `https://example.com`
- `HISTER_DATA_DIR`: the persistent Nogon data directory

At cutover, check `HISTER_IMAGE` and `HISTER_DATA_DIR` in Portainer. Existing
values override the Compose image default and select the host data directory.

The data directory must be created and writable by container UID/GID
`65532`. Do not place it in Portainer's Git checkout, and do not use an NFS/SMB
mount for Nogon's SQLite state.

The published port is bound to a private bind address so Nogon is not exposed on
other host interfaces. Do not add router forwarding for this service.

## Initial setup

1. Open the LAN URL in a browser.
2. Install the Firefox or Chrome Nogon extension.
3. Configure the extension to use the LAN Nogon URL.
4. Visit a test page and confirm it appears in search.
5. If local files are needed, configure narrowly scoped directories and exclusions.

Nogon stores indexed content and page previews in its data directory. Treat the
index as private data even though this deployment is LAN-only.

## Verification

- Container is running and healthy.
- The container mount points to the persistent Nogon data directory.
- The LAN URL returns the Nogon web interface.
- A test page can be indexed and searched.
- Homepage links to the same LAN address.
- Uptime Kuma monitors the LAN URL without credentials.

## Rollback

Stop Nogon and restore the previous Git revision, image, and data path through
Portainer. Keep the original data untouched until verification is complete.
