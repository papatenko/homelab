# Agent Workflow: Add a Homelab Service

This workflow is written for humans and coding agents. Use it only when adding a new service to this homelab repository and deploying it through Portainer.

The key idea: **discover upstream, codify in Git, deploy from Portainer, then optionally expose/auth/integrate.**

This runbook follows the repo's current layout: **service directories live at the repository root**. Do not create a `services/` directory as part of normal service onboarding. The separate repo organization plan is long-term planning material, not an instruction to reorganize while adding a service.

## Safety Rules

- Open PRs freely for repo changes.
- Do **not** make SSH, sudo, Portainer, Nginx Proxy Manager, Authentik, DNS, or API-token changes without Justin confirming the exact target and scope.
- Do not commit secrets. Use `example.env`, Portainer stack variables, `pass`, or Bitwarden.
- Prefer Git-backed Portainer stacks with Git updates enabled.
- Persistent data must live outside Portainer's Git checkout. See [`storage-layout.md`](storage-layout.md).
- Keep public Git generic: avoid LAN IPs, private domains, hostnames, and tokens unless explicitly approved.
- **Never link to or monitor a service by domain name or hostname.** Homepage cards, monitors, and any other service links must use the host's IP and the service port only, e.g. `http://{{HOMEPAGE_VAR_NAS_IP}}:4433`, with the IP supplied by a deployment variable (see the "Addressing rule" in the root `README.md`). NPM hostnames are optional access paths, never what Homepage points at.
- **Every new service gets a Homepage entry. Never skip it.** Adding a service is not complete until its LAN-only Homepage card exists (see Step 4). Do not wait to be asked.
- Keep the PR scoped to adding the requested service. Do not reorganize existing directories or introduce new top-level categories unless Justin explicitly asks for a repo reorganization.
- Do not commit host recommendations or Portainer deployment notes into service files. Keep those operational details in the PR body, PR comments, or chat so the repo stays reusable and not tied to a specific deployment target.

## Step 1 — Find the Upstream Docker Compose

Start with official sources:

1. Official docs.
2. Official GitHub/GitLab repository.
3. Official `compose.yaml` / `docker-compose.yml`.
4. Official Docker run command that can be translated into Compose.
5. Maintained community examples only if upstream has no good Compose source.

Record:

- Upstream docs URL.
- Image names and versions.
- Required ports.
- Required volumes.
- Required environment variables.
- Secrets and generation commands.
- Healthcheck/readiness endpoint.
- Authentication model.
- Reverse-proxy requirements: base URL, websockets, upload limits, trusted proxy headers.
- Resource needs: CPU, RAM, disk, GPU, architecture.

Do not blindly copy demo Compose. Fix persistence, secrets, restart policy, and image tags for this repo.

## Step 2 — Check Deployment Fit Outside the Committed Files

Before deployment, confirm operational fit in the PR body, a PR comment, or chat — not inside the committed service files.

Consider:

- Architecture compatibility: amd64 vs arm64.
- Port conflicts.
- Storage needs and backup expectations.
- Public vs LAN-only exposure.
- Data sensitivity.
- CPU/GPU requirements.
- Proximity to Nginx Proxy Manager, Authentik, NAS storage, or existing dependencies.

Do not add a committed "recommended host" section to service READMEs or other repo files unless Justin explicitly asks for that service to document a permanent placement rule.

## Step 3 — Add the Service to the Repo Root

Current repo convention is one service directory at repo root, for example:

```text
parakeet/
  docker-compose.yml
  example.env
  README.md
```

When adding a new service, follow this root-directory convention. Do not place the new service under `services/` for normal onboarding.

Required files:

```text
<service>/
  docker-compose.yml      # or compose.yaml if adjacent services use it
  example.env             # placeholders only; no secrets
  README.md               # deployment and integration notes
```

Do not move existing stacks while adding a service. If the service needs shared documentation or automation, add only the minimum files required for that service and document follow-up work in the PR.

### Compose Guidelines

- Use stable persistent host paths through variables.
- Prefer `DATA_DIR=/opt/stacks/<service>` unless a service-specific variable is clearer.
- Use defaults that keep the stack deployable if a variable is missing:

```yaml
volumes:
  - ${DATA_DIR:-/opt/stacks/example}/data:/app/data
```

- Add `restart: unless-stopped` unless upstream says not to.
- Follow [AGENTS.md](../AGENTS.md#versions-and-updates) for image tags and updates.
- Add a healthcheck when a reliable endpoint/command exists.
- Avoid committing `.env`; commit `example.env` only.
- Avoid repo-relative persistent data paths such as `./data`.

### README Checklist

Each service README should include:

- Purpose.
- Upstream source links.
- Persistent data paths.
- Service ports and runtime variables from `example.env`.
- Nginx Proxy Manager notes only when they are generic service requirements, not deployment-target details.
- Authentik/OIDC/forward-auth notes only when they are generic service capabilities, not a concrete deployment plan.
- API-key notes if Hermes or integrations use the service, without committing credentials.
- Validation and rollback notes.

## Step 4 — Add the LAN-only Homepage Entry (Required)

**Always do this for every new service, in the same PR.** It is easy to forget, so treat the service as unfinished until this step is done. Do not ask whether to add it.

1. Add a card to the right section of `homepage/config/services.yaml` (create a new section only if none fits; new sections must also be declared in `homepage/config/settings.yaml` with `style: row` and four columns, per the root `README.md`).
2. Use the LAN-only addressing format: IP and port only, never a domain or NPM hostname.

```yaml
    - <Service>:
        icon: <service-icon>
        href: http://{{HOMEPAGE_VAR_<HOST>_IP}}:<port>
        siteMonitor: http://{{HOMEPAGE_VAR_<HOST>_IP}}:<port>
```

3. Keep it concise: label, icon, `href`, `siteMonitor`. Omit descriptions.
4. Use an existing `HOMEPAGE_VAR_*_IP` variable for the target host (e.g. `HOMEPAGE_VAR_NAS_IP`, `HOMEPAGE_VAR_RASPI_IP`). If the host has none, add the variable to `homepage/docker-compose.yaml` and mention it in the PR so Justin can set it in Portainer. Never commit a literal LAN IP.
5. Mirror the change into the embedded `services.yaml` (and `settings.yaml`, if touched) blocks in `homepage/docker-compose.yaml` so they stay in sync with the standalone files.
6. Do this even if the service also gets an NPM hostname. Homepage still points at IP and port.

## Step 5 — Open a PR

Use a branch like:

```text
feat/add-<service>-stack
```

PR body should include:

```markdown
## Summary
- Add <service> stack
- Add example env and deployment notes
- Add LAN-only Homepage card (IP and port via `HOMEPAGE_VAR_*`)

## Upstream sources
- <docs URL>
- <compose URL>

## Deployment fit
- Architecture/platform support checked outside committed service files.
- Port conflicts and storage needs reviewed outside committed service files.

## Optional follow-ups
- [ ] Nginx Proxy Manager hostname
- [ ] Authentik provider/forward-auth
- [ ] API key for Hermes

## Validation
- [ ] `docker compose -f <service>/docker-compose.yml config` or YAML parse
- [ ] Homepage card added to `services.yaml` and mirrored in `homepage/docker-compose.yaml`
- [ ] Homepage card uses `{{HOMEPAGE_VAR_*_IP}}:<port>` only (no hostnames, no literal IPs)
- [ ] `git diff --check`
- [ ] Diff reviewed for secrets/topology
```

## Step 6 — Deploy in Portainer

Only after Justin confirms deployment.

Create the stack from Git:

- Repository: this homelab repository.
- Branch/ref: usually `main` after merge.
- Compose path: `<service>/docker-compose.yml` or `<service>/compose.yaml`.
- Git updates: enabled.
- Stack variables: set from `example.env`, with real secrets supplied out of band.

Verify after deployment:

- Stack is Git-backed.
- Git updates are enabled.
- Containers are running/healthy.
- Persistent mounts point to `/opt/stacks/<service>` or the documented path.
- Local service endpoint responds.
- Homepage card appears and its `siteMonitor` dot is green (redeploy/refresh the Homepage stack if needed).
- Logs show no boot loop or permission errors.

## Optional Step — Nginx Proxy Manager

Add NPM only if public or friendly-hostname access is requested.

Confirm:

- LAN-only or public.
- Desired hostname.
- Upstream container/host and port.
- SSL requirement.
- Websocket/SSE requirement.
- Authentik gate requirement.

Verify:

- DNS resolves correctly.
- HTTPS works.
- NPM points to the right upstream.
- Service works from browser.

## Optional Step — Authentik

Prefer native OIDC/OAuth/SAML if the service supports it. Use NPM/Authenik forward-auth if the service lacks good native auth.

Verify:

- Provider/application exists.
- Redirect URI matches the public hostname.
- Login works.
- Logout behavior is acceptable.
- Changes are scoped to this service only.

## Optional Step — API Key for Agents

Only create an API key when explicitly requested or required for an integration.

Flow:

1. Identify minimum permissions.
2. Prefer read-only/scoped token.
3. Store in `pass`, for example:

```bash
pass insert infra/<service>/api-token
# or
pass insert mcp/<service>/api-token
```

4. Verify with a minimal read-only API call.
5. Do not print or commit the token.

## Rollback Checklist

If a deployment fails or is abandoned:

- Remove the Portainer stack, if created.
- Remove the Homepage card (and its embedded copy in `homepage/docker-compose.yaml`).
- Remove dedicated NPM proxy host, if created.
- Remove dedicated Authentik app/provider/outpost entry, if created.
- Remove dedicated DNS record, if created.
- Remove dedicated API key from `pass`, if created.
- Remove dedicated host data path only after explicit confirmation.
- Preserve shared services, shared networks, shared outposts, and unrelated DNS.
