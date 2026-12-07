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

```bash
cd useagent
cp .env.example .env

# 1) Pin a release commit:
git ls-remote https://github.com/useagenthq/useagent main | cut -f1   # → RELEASE_COMMIT in .env

# 2) Generate the secrets (openssl rand -hex 32 each):
#    BETTER_AUTH_SECRET, SECRETS_ENCRYPTION_KEY, USEAGENT_OPERATOR_SECRET,
#    PROVIDER_GATEWAY_SECRET, TOOL_GATEWAY_SECRET

# 3) Fetch source at the pinned commit:
./prepare.sh

# 4) Build and start (first build pulls bases and compiles — takes a while):
docker compose up -d --build
```

Then open <http://localhost:3400>.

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
- **Sign-in** — Google sign-in is enabled when `GOOGLE_CLIENT_ID/SECRET` are set; public sign-up stays closed unless you open it (`SIGNUP_OPEN=1` + the email connector vars). An OIDC provider (Okta, Entra ID, Keycloak, Authentik) works instead — see `.env.example`.
- **Local LLMs** — model providers are configured per-user in the UI (Settings), so any OpenAI-compatible endpoint (e.g. a local llama.cpp/Ollama server) can be added from there; nothing needs to change in this compose file.

## Teardown

```bash
docker compose down          # keep data
docker compose down -v       # also wipe postgres + artifact volumes
rm -rf src/useagent          # remove the pinned source checkout
```
