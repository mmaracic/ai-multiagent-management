# UseAgent

Self-hosted deployment of [UseAgent](https://github.com/useagenthq/useagent), faithful to the upstream `compose.local.yaml` (project name `useagent-local`). All ports are published loopback-only.

| Component | Port | Image / pin |
|---|---|---|
| postgres | 5432 (internal) | `pgvector/pgvector:pg16-bookworm@sha256:ccc6e…d6b` (digest-pinned, same digest as upstream) |
| backend | 3201 | built from the useagent repo at `RELEASE_COMMIT` → `useagent-local/backend:${RELEASE_COMMIT}` |
| gateway | 3202 | built from the useagent repo at `RELEASE_COMMIT` → `useagent-local/gateway:${RELEASE_COMMIT}` |
| frontend | 3400 | built from the useagent repo at `RELEASE_COMMIT` → `useagent-local/frontend:${RELEASE_COMMIT}` |

The three app images are **built from source**: upstream's Dockerfiles `COPY` from the repo root, so the build context must be a full checkout. `./prepare.sh` clones the repo into `./src/useagent` at your pinned commit; the compose file points its build contexts there (override with `USEAGENT_SRC_DIR`).

## Quickstart

If scripts are not runnanable make sure they have execute permissions:
```bash
chmod +x prepare.sh start.sh
```

```bash
cd useagent
./start.sh
```

That's it. `start.sh` auto-generates secrets, pins the release commit, clones
source, builds, starts everything, and bootstraps an admin user. The script
prints your login credentials at the end — also persisted in `.env` under
`BOOTSTRAP_ADMIN_EMAIL` / `BOOTSTRAP_ADMIN_PASSWORD`. Open <http://localhost:3400>.

> First build pulls base images and compiles — takes a while.

## Making agent runs work (sandbox provider)

The stack boots healthy with just the secrets above, but **agent runs are refused (403)** until the gateway is reachable from the sandbox infrastructure:

1. Expose the gateway at a public HTTPS origin and set it in `.env`:
   `GATEWAY_PUBLIC_URL=https://your-gateway.example` — tunnels work well (Cloudflare Tunnel / ngrok pointed at `localhost:3202`). A localhost URL is *not* valid; Daytona/Box sandboxes must be able to reach it.
2. Provide a sandbox provider (where agent code actually executes):
   - **Daytona** (default): free key from <https://app.daytona.io> → `DAYTONA_API_KEY` in `.env`.
   - Box (`box.ascii.dev`) or an external Cube VM: see the commented alternatives in upstream `deploy/compose/env.example`.
3. Restart: `docker compose up -d`.

## Notes

- **Persistence** — postgres data, artifacts, runs and engine runtimes live in named volumes (`useagent-postgres`, `useagent-artifacts`, …). Wipe with `docker compose down -v` (destroys all data).
- **Upgrading** — change `RELEASE_COMMIT` in `.env`, rerun `./prepare.sh`, then `docker compose up -d --build`. The built images are tagged per commit, so old versions stay pullable locally.
- **Sign-in** — `start.sh` bootstraps an admin account on first run (idempotent; safe to re-run). Google sign-in is enabled when `GOOGLE_CLIENT_ID/SECRET` are set; public sign-up stays closed unless you open it (`SIGNUP_OPEN=1` + the email connector vars). An OIDC provider (Okta, Entra ID, Keycloak, Authentik) works instead — see `.env.example`.
- **Local LLMs** — model providers are configured per-user in the UI (Settings), so any OpenAI-compatible endpoint (e.g. a local llama.cpp/Ollama server) can be added from there; nothing needs to change in this compose file.

## Teardown

```bash
docker compose down          # keep data
docker compose down -v       # also wipe postgres + artifact volumes
rm -rf src/useagent          # remove the pinned source checkout
```
