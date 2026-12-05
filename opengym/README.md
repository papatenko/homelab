# openGym

Self-hosted workout tracker with passkey sign-in and API-backed remote MCP.
See [upstream](https://github.com/DuarteSantos8/openGym), [self-hosting](https://github.com/DuarteSantos8/openGym/blob/main/docs/SELF_HOSTING.md), and [remote MCP](https://github.com/DuarteSantos8/openGym/blob/main/docs/MCP_REMOTE.md).

Set a stable HTTPS origin and matching passkey RP ID in stack variables. The data directory holds user records, authentication material, workout state and uploads; back it up securely. No MCP data mount or token is required in this stack. All three images use the same release channel; validate compatibility before updates.

Bootstrap only on a trusted, access-restricted route: the first profile becomes administrator and signup is initially open. After creating the owner's profile, set `INVITE_ONLY=1` and redeploy before allowing untrusted clients. Guest mode is disabled. Changing RP ID invalidates existing passkeys. The default web bind is loopback; configure an appropriate private bind for a remote reverse proxy. Protect the internal plaintext path and never expose initial registration to the public.

Use scoped, expiring API tokens for MCP and store them in an approved secret manager. Never put tokens in Git, URLs, logs or stack variables. Back up all of the data directory, including hidden files, and test recovery in isolation. Roll back by restoring the previous image set and a compatible backup without overwriting newer data.
