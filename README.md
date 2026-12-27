# Papatenko's Homelab

## Usage

### .env

Rename `example.env` to `.env` in any service directory and change variables for your setup.

### Agent-readable workflows

- **docs/agent-service-onboarding.md** — workflow for adding new services at the repo root through upstream Compose discovery, a required LAN-only Homepage card, PRs, Portainer Git stacks, optional NPM/Auth, and optional API keys.
- **docs/repo-organization-plan.md** — long-term proposal for services, infrastructure, automation, templates, inventories, and runbooks; not part of normal service onboarding.
- **docs/storage-layout.md** — persistent data conventions for Portainer Git stacks.

### Homepage layout convention

Every Homepage section must be declared in `homepage/config/settings.yaml` with
`style: row` and an explicit column count. Use four columns by default so new
sections match the existing dashboard layout. Keep the embedded `services.yaml`
and `settings.yaml` blocks in `homepage/docker-compose.yaml` synchronized with
their standalone files. Service cards should use a concise label, icon, `href`,
and `siteMonitor`; omit descriptions unless they convey essential information
that the label cannot. Never commit literal LAN IP addresses in Homepage or
other homelab configuration. Add or reuse a deployment variable such as
`HOMEPAGE_VAR_*`, and keep the real address only in Portainer or the applicable
runtime environment.

### Addressing rule: IP and port only

Never use a domain name or hostname (for example `*.example.com`, `*.local`,
or an NPM proxy host) to reach a service. Every Homepage `href`, `siteMonitor`,
and `icon` URL, and every other service link or monitor, must be built as
`<scheme>://{{HOMEPAGE_VAR_<HOST>_IP}}:<port>[/path]`. This applies to every
website and service, including ones that also have a proxied public hostname.
The `HOMEPAGE_VAR_*_IP` values must be IP addresses, not hostnames.

### Stacks

- **arr-stack/** — acquisition: Gluetun/qBittorrent + Prowlarr + Lidarr (+ Sonarr/Radarr/Bazarr/Jellyseerr), all profile-gated.
- **jellyfin/** — Jellyfin media server (split from the former media-stack).
- **navidrome/** — Navidrome music server with Explo and Aurral discovery.
- **openwebui/** — Open WebUI + SearXNG + Valkey + Tika + ChromaDB for AI chat with web search and RAG.
- **parakeet/** — CPU speech-to-text API using NVIDIA Parakeet.
- **kokoro/** — CPU text-to-speech API using Kokoro-82M.
- **neutts/** — GPU-backed, on-device NeuTTS-2E API for local speech synthesis.
- **motioneye/** — motionEye camera monitoring and motion detection stack for the Raspberry Pi.
- **wallos/** — Wallos personal subscription tracker.
- **authentik/** — Authentik identity provider for SSO.
- **nextcloud/** — Nextcloud All-in-One instance, with a co-located Nextcloud MCP server (110+ tools) over streamable-HTTP at `/mcp` for remote MCP clients (Claude, ChatGPT). Fronted by nginxproxymanager.
- **termix/** — Termix browser-based SSH and remote desktop management.
- **n8n/** — n8n workflow automation stack.
