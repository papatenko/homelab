# Open WebUI

Chat and document search. Course files arrive through [oikb](../oikb/), which is a separate stack and can run on another host.

- **Data:** everything is in `OPEN_WEBUI_DATA_DIR`: the SQLite database, uploads and the built-in vector store. Back it up before an update, because new versions can change the database. The `cache` folder can be left out.
- **Search:** embeddings use OpenAI's `text-embedding-3-small`, combined with keyword search. After changing the embedding model, reindex every knowledge base in Admin Settings > Documents.
- **Updates:** follows the `main` tag.

## Single sign-on

Login can go through an OIDC provider, using a public client with PKCE, so there's no client secret. SSO can't create accounts. It signs in to the existing account with the same email.

1. Create the OIDC application with redirect URI `<OPEN_WEBUI_PUBLIC_URL>/oauth/oidc/callback`.
2. Set the `OPEN_WEBUI_*` variables from `example.env` in Portainer.
3. Once SSO works, set `OPEN_WEBUI_ENABLE_LOGIN_FORM=false` to turn off password login. API keys keep working.

`rag-sync-mcp/` is retired and isn't deployed.
