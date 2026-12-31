# Glances collector

A Glances 5 API collector for Docker hosts. Glances is not published directly. A Caddy sidecar provides TLS and restricts requests to a configured source address; Glances requires authentication. The stack does not mount the Docker socket and disables the web UI and API documentation.

Before deployment, provision a certificate and private key, set `GLANCES_TLS_CERT` and `GLANCES_TLS_KEY` to their absolute host paths (the Caddyfile is embedded in the compose file, because Portainer cannot bind-mount repository-relative files), set `GLANCES_BIND_ADDRESS` to the intended private LAN interface, and set `GLANCES_ALLOWED_SOURCE` to the Homepage host's observed source address. The proxy must be able to read the private key. Trust the issuing certificate in the Homepage process, and verify hostname or IP subject alternative names against the URL. Docker NAT may affect the source address observed by Caddy, so test permitted and denied clients rather than assuming the restriction works. Do not expose the endpoint to the internet.

Set `GLANCES_CONFIG_FILE` to the absolute path of a Glances configuration readable by UID/GID 65534 but not by other untrusted users. Generate a unique Glances 5 password hash using upstream's `--set-password` procedure and put it in the file's `[outputs]` section. Never commit the password or hash. The Glances bind address must remain `0.0.0.0` inside the container so the proxy can reach it; it is not directly published on the host. The configuration file must be available on the deployment host and to Portainer's Compose parser if applicable.

Set `GLANCES_DISK_PATH` to a non-sensitive directory on the filesystem to measure. It is mounted read-only at `/host`, and the Homepage Glances widget must request disk `/host`. The collector can read accessible files under this directory, so do not mount the entire host root unless that disclosure is acceptable. Verify each host's reported capacity against `df`. Temperature and other sensors may not be available in the container. Host PID visibility is enabled, but no Docker socket or privileged container access is granted.

Upstream documentation: https://glances.readthedocs.io/en/latest/docker.html and https://glances.readthedocs.io/en/latest/quickstart.html.

Validate with `GLANCES_CONFIG_FILE=/absolute/config GLANCES_DISK_PATH=/absolute/disk GLANCES_BIND_ADDRESS=127.0.0.1 GLANCES_ALLOWED_SOURCE=127.0.0.1 GLANCES_TLS_CERT=/absolute/cert GLANCES_TLS_KEY=/absolute/key docker compose -f glances/compose.yaml config`. The example addresses are for rendering only, not a production access policy. Roll back by removing only the collector stack after confirming it owns no persistent data; preserve the external configuration until no consumers need it.

## Optional native MCP pilot

The `mcp` profile starts a separate Glances 5 collector for CPU, memory, load, and their built-in alerts. It does not change the existing collector or its TLS proxy and does not share their network or host mounts. Enable it on only one selected Docker Engine 28+ host. Do not proxy this service or publish its port on another interface.

Its image is built from `mcp/` (the upstream image plus `start-mcp.py`) on every deploy, so the startup check reaches remote Docker hosts without a bind mount. The script exits before Glances starts unless MCP is available and the config holds a valid password hash. Watchtower is disabled for this local build; the base image refreshes on the next redeploy. Before you rely on it, confirm that a Portainer Git-stack deploy can build on the selected endpoint. If it can't, build `mcp/` on that host from the merged commit and use a commit-tagged `image:` with `pull_policy: never`.

1. Provision a dedicated credential in the secret manager. Use Glances `--set-password` to generate the hash and put it in `[outputs] password` in a separate config file readable by UID/GID 65534 but not by other untrusted users. Use the corresponding Basic auth username (`glances` by default). Do not reuse the dashboard password or change the MCP Host allowlist.
2. Verify the selected loopback port is free. Set `GLANCES_MCP_CONFIG_FILE` to the protected file's absolute path and `COMPOSE_PROFILES=mcp` in the selected stack only. `GLANCES_MCP_PORT` optionally changes the loopback port. A missing or invalid hash or MCP dependency prevents startup.
3. Use a loopback-to-loopback SSH forward over approved host access (or a client on the same host). Connect to `http://127.0.0.1:<local-port>/mcp` using Streamable HTTP and Basic credentials from the secret manager. Verify the socket is loopback-only, the host's non-loopback address is unreachable on that port, missing or incorrect credentials receive HTTP 401, and an authenticated session can read CPU, memory and load. Verify the existing dashboard route still works.
4. To roll back, disable the client and SSH forward, stop only `glances-mcp`, then remove `mcp` from `COMPOSE_PROFILES` and its optional settings before redeploying. Verify the loopback listener is gone and the existing collector is still healthy.

Upstream protocol and authentication: https://glances.readthedocs.io/en/latest/api/mcp.html.
