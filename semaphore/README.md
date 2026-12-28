# Semaphore UI

Web UI and scheduler for Ansible playbooks (replaces PatchMon for fleet patching). Source: https://github.com/semaphoreui/semaphore

Semaphore follows `latest` through Watchtower. PostgreSQL stays on major 17 and is excluded from Watchtower because major upgrades require a data migration.

Portainer must supply `POSTGRES_PASSWORD`, `ADMIN_EMAIL`, `ADMIN_PASSWORD`, `ACCESS_KEY_ENCRYPTION` (base64, 32 bytes) and `SEMAPHORE_BIND_ADDRESS` (private LAN address). Generate secrets through the approved secret manager, never Git. The port is not forwarded by the router, so access is LAN only.

Back up the database with `pg_dump` and save the `semaphore_data` volume. Keep `ACCESS_KEY_ENCRYPTION` in the approved secret manager; losing it makes stored keys unrecoverable. Test the backup in isolation. If an upgrade fails, use the previous app image with the pre-upgrade database and configuration.
