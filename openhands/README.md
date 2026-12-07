# OpenHands (Agent Canvas)

Self-hosted, all-in-one deployment of [OpenHands](https://github.com/OpenHands/OpenHands) using the official pinned image `ghcr.io/openhands/agent-canvas:1.50.0`.

The single container bundles the full environment behind one ingress on port 8000:

| Component | Internal port | Public path |
|---|---|---|
| Agent Server (SDK runtime) | 18000 | `/api/*`, `/sockets` |
| Automation backend (`openhands-automation`) | 18001 | `/api/automation/*` |
| Canvas frontend (static build + proxy) | — | `/canvas` (editor at `/vscode`) |

Pinned versions (from upstream `config/defaults.json`): agent-canvas **1.50.0** ↔ agent-server **1.66.0** ↔ automation **1.39.0**.

## Quickstart

```bash
cd openhands
cp .env.example .env          # optional — defaults work out of the box
mkdir -p projects && sudo chown 10001:10001 projects   # /projects must be writable by uid 10001
docker compose up -d
```

Then open <http://localhost:8000/canvas> — the onboarding flow walks through backend + LLM credentials. (The port is published loopback-only, so use `localhost`, not a LAN IP.)

## Notes

- **Persistence** — settings, secrets, conversations and the automation DB live in the named volume `openhands-state` (`/home/openhands/.openhands`). The container runs as uid 10001; use a named volume (auto-chowned) rather than a root-owned bind mount, which makes the container exit with "Persistence directory is not writable".
- **Session key** — `AGENT_CANVAS_ALLOW_LAN_SESSION_KEY=true` injects the generated session API key into the served HTML so the UI authenticates automatically. It is safe only because the port is published to `127.0.0.1`. If you expose the port on another interface, set this to `false` and paste the key manually (it's stored in the state volume).
- **LLM credentials** — enter them in Canvas's onboarding "Set up credentials" step, or pre-fill via `.env` (`ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, `GEMINI_API_KEY`, …). Works with any LLM provider the SDK supports (OpenAI-compatible endpoints included, i.e. local models).
- **Health** — `docker compose ps` shows healthy once `/server_info` answers; the image also self-restarts via `restart: unless-stopped`.

## Teardown

```bash
docker compose down          # keep data
docker compose down -v       # also wipe openhands-state (conversations, secrets!)
```
