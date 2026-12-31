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

## Optional local semantic search

The default deployment and Nogon settings are unchanged. On Docker Standalone
Portainer, `COMPOSE_PROFILES=semantic` opts this stack into the Ollama sidecar;
it does **not** turn on semantic search in Nogon. Ollama has no published port,
cloud features are disabled, and queries and document chunks go only to the
local stack endpoint. Do not attach Ollama to a shared network or proxy it.

1. Before the first enablement, confirm in Nogon Settings that semantic search
   is off. Keep all existing stack variables and back up the main config (if
   present) and persistent Nogon data, including web settings, rules, database,
   index and previews. Use a private, consistent backup (stop writers for a
   filesystem copy; include SQLite sidecars) and verify an isolated restore.
2. In the existing Git-backed stack settings, set `COMPOSE_PROFILES=semantic`
   and temporarily set `NOGON_OLLAMA_CACHE_MODE=rw`, then redeploy. In the
   **Ollama** container console, run `ollama pull nomic-embed-text` and
   `ollama list`. Pull only this model (about 274 MB). The stack-local volume
   contains rebuildable model artifacts, not Nogon data or a backup. The
   writable bootstrap has no volume quota; do not leave it enabled.
3. Remove `NOGON_OLLAMA_CACHE_MODE` and redeploy to remount the same cache
   read-only. Confirm `ollama list` still shows the model and the container
   has no Docker host port bindings. From the **Nogon** container console,
   test the actual local OpenAI-compatible endpoint with synthetic text:

   ```sh
   wget -qO- --header='Content-Type: application/json' \
     --post-data='{"model":"nomic-embed-text","input":"search_query: automobile maintenance"}' \
     http://ollama:11434/v1/embeddings
   ```

   Require HTTP success and one 768-number vector at `data[0].embedding`.
   `ollama list`/container health alone does not test inference.
4. In Nogon **Settings → Semantic search**, set these values in one draft
   after Ollama passes the check. Leave the API key and extra headers empty;
   clear any previous values rather than sending old credentials to Ollama.

   | Setting | Value |
   | --- | --- |
   | Enable semantic search | On |
   | Embedding endpoint | `http://ollama:11434/v1/embeddings` |
   | Embedding model / dimensions | `nomic-embed-text` / `768` |
   | Document prefix / query prefix | `search_document: ` / `search_query: ` (each ends with one space) |
   | Maximum context length / chunk overlap | `512` / `50` |
   | Embedding batch size / concurrency | `4` / `1` |
   | Embedding timeout | `60` seconds |
   | Query embedding concurrency / timeout | `1` / `5` seconds |

   Review the destination when prompted, then save and verify the active
   settings. In v0.23, precedence is explicit startup flags, environment,
   main YAML, saved web selections, then defaults. Settings shows locked
   sources; do not work around them by editing the managed file while Nogon
   runs. `nogon config show` includes saved selections for the data directory
   it resolves, but is not a query of the running instance.
5. Submit a harmless test document, e.g. title `Car servicing`, text
   `Regular oil changes and tire inspections keep your motor vehicle running
   reliably.` Use the normal authenticated submit route. Query `automobile
   maintenance` with semantic off and on, and require the fixture to be
   absent with it off and present with it on. The JSON search route is
   `/search?format=json&q=automobile%20maintenance&semantic=true` (repeat with
   `semantic=false`). Use the existing authentication and private client URL.

### Backfill and rollback

Saving settings does not rebuild existing vectors. First test `nogon reindex`
against an isolated restore. In v0.23 it is a synchronous whole-index request,
not a resumable background job: there is no limit or date-range flag. Pause
document submissions and watched-file changes for the maintenance window and
avoid concurrent scans. Using the normal authenticated admin CLI connection,
run one supervised job, e.g. `timeout 1800 nogon reindex` (seconds; use a
measured window), and monitor free disk, memory, Ollama errors, and Nogon
health. Disconnecting the client cancels the server request; a cancellation
may leave partially rebuilt vectors. Do not retry blindly. Do **not** pass
`--exclude-sensitive`: despite its name, it bypasses sensitive-content checks
in v0.23. Keep rules and patterns intact. Compare document counts and repeat
the synthetic search after reindexing; investigate unexpected changes.

To roll back, first turn off semantic search in Nogon Settings and verify
keyword search. Stop only the Ollama container and remove the `semantic`
profile from the stack variables, then redeploy and verify the sidecar stays
stopped or is absent. Retain the model volume and the existing Nogon data;
no database restore, volume deletion, or reindex is required merely to turn
semantic search off.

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
