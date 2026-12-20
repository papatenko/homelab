# Glances collector

A Glances 5 API collector for Docker hosts. This stack binds to loopback only, does not mount the Docker socket, disables the web UI and API documentation, and requires an existing private configuration file. It does not by itself expose an API to Homepage on another machine.

Before deploying, provision an authenticated, encrypted, access-restricted path from Homepage to the collector, verify the path from the Homepage container, and set `GLANCES_CONFIG_FILE` to the absolute path of a Glances configuration readable by UID/GID 65534 but not by other untrusted users. Generate a unique Glances 5 password hash using upstream's `--set-password` procedure and put it in the file's `[outputs]` section. Never commit the password or hash. Bind address must remain `0.0.0.0` inside the container; Docker publishes it only on host loopback. The configuration file must be available on the deployment host and to Portainer's Compose parser if applicable.

Set `GLANCES_DISK_PATH` to a non-sensitive directory on the filesystem to measure. It is mounted read-only at `/host`, and the Homepage Glances widget must request disk `/host`. The collector can read accessible files under this directory, so do not mount the entire host root unless that disclosure is acceptable. Verify each host's reported capacity against `df`. Temperature and other sensors may not be available in the container. Host PID visibility is enabled, but no Docker socket or privileged container access is granted.

Upstream documentation: https://glances.readthedocs.io/en/latest/docker.html and https://glances.readthedocs.io/en/latest/quickstart.html.

Validate with `GLANCES_CONFIG_FILE=/absolute/config/path GLANCES_DISK_PATH=/absolute/disk/path docker compose -f glances/compose.yaml config`. Roll back by removing only the collector stack after confirming it owns no persistent data; preserve the external configuration until no consumers need it.
