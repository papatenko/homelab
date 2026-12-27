# Rules for AI agents

These override your defaults.

## Start
- Read `AGENTS.local.md`. If it's missing, ask; don't guess.
- Adding a service? Read `docs/agent-service-onboarding.md`.

## Versions and updates
- Use the latest version. Don't pin, even during a move or fix.
- Exceptions: databases, and apps whose `latest` tag is wrong or frozen. Explain each in a comment beside the image.
- Keep Git polling on for every live stack. Ask before pinning anything or pausing polling.
- Portainer applies repo changes; Watchtower fetches images after a 3-day wait. Leave Portainer's re-pull and force options off.

## Changes
- Deploy only through Portainer Git stacks, never `docker compose up` by hand.
- Keep Docker Compose simple.
- Open a PR and let the owner merge, unless they've said you can merge fixes. Say what changes, which stacks redeploy and how to undo it.
- Before changing a live machine, say what you'll change and wait for approval, unless this task already has it.

## New services
- Prefer an existing maintained project and the fewest containers.
- Not done without a Homepage card (no description), an Uptime Kuma monitor with alerts, a tested backup and a README.

## Addresses
- Homepage and Uptime Kuma use direct IP and port. In this repo, use variables for them.
- Everything else uses a domain, set through a variable. Containers in the same stack use internal service names.

## Privacy: this repo is public
- Never put these in files, commits, branch names or PRs: domains, IPs, machine names, emails, usernames, IDs, real paths, which service runs where, security gaps or secrets.
- Use `example.com` and required variables. Never print secret values anywhere.
- Before pushing, run the local pre-push check and review the full diff, commit messages, branch names and PR text for private details.

## Moving or removing a service
- Test a restore first. Never run two copies on the same data.
- Keep the old copy for 7 days, and ask before deleting data.

## Keeping this current
- When the owner states a lasting preference, propose adding it here, or to the local file if it's private.
