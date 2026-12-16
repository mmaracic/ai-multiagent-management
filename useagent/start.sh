#!/usr/bin/env bash
# One-liner:  ./start.sh
# Generates secrets (if missing), pins the release commit (if unset), clones
# source, builds, and starts the stack. No manual secret creation needed.
set -euo pipefail
cd "$(dirname "$0")"

env_file=".env"

# ── 1) .env ────────────────────────────────────────────────────────────────────
if [ ! -f "$env_file" ]; then
  cp .env.example "$env_file"
fi

gen() { openssl rand -hex 32; }
set_var() {
  local key="$1" val="$2"
  if grep -qE "^${key}=" "$env_file"; then
    sed -i.bak -E "s|^${key}=.*|${key}=${val}|" "$env_file" && rm -f "${env_file}.bak"
  else
    echo "${key}=${val}" >> "$env_file"
  fi
}

# Required secrets — generated once, persisted in .env
for s in BETTER_AUTH_SECRET SECRETS_ENCRYPTION_KEY USEAGENT_OPERATOR_SECRET \
         PROVIDER_GATEWAY_SECRET TOOL_GATEWAY_SECRET; do
  cur="$(grep -E "^${s}=" "$env_file" | head -n1 | cut -d= -f2- || true)"
  if [ -z "$cur" ] || [[ "$cur" == replace* ]]; then
    set_var "$s" "$(gen)"
  fi
done

# ── 2) RELEASE_COMMIT — pin to upstream main head ──────────────────────────────
cur_commit="$(grep -E '^RELEASE_COMMIT=' "$env_file" | head -n1 | cut -d= -f2- || true)"
if ! [[ "$cur_commit" =~ ^[0-9a-f]{40}$ ]] || [[ "$cur_commit" =~ ^0{40}$ ]]; then
  commit="$(git ls-remote https://github.com/useagenthq/useagent main | cut -f1)"
  if [ -z "$commit" ]; then
    echo "ERROR: cannot resolve RELEASE_COMMIT — check network access to github.com" >&2
    exit 1
  fi
  sed -i.bak -E "s|^RELEASE_COMMIT=.*|RELEASE_COMMIT=${commit}|" "$env_file" && rm -f "${env_file}.bak"
fi

# ── 3) GATEWAY_PUBLIC_URL — must be a real HTTPS origin reachable from the
#        sandbox provider. Left empty by default; set it in .env before running
#        agent tasks (e.g. via Cloudflare Tunnel or ngrok pointed at :3202).
#        The stack boots fine without it; only agent runs are refused (403).

# ── 4) Fetch source at pinned commit ───────────────────────────────────────────
./prepare.sh

src_dir="${USEAGENT_SRC_DIR:-./src/useagent}"

# ── 5) Stage native runtime (downloaded from GitHub releases, not in git) ─────
staged="$(ls "$src_dir"/backend/runtime-assets/native-runtime-*.tar.gz 2>/dev/null | head -1 || true)"
if [ -z "$staged" ]; then
  echo "Staging native runtime (downloads from GitHub releases)…"
  if command -v bun &>/dev/null; then
    (cd "$src_dir" && bun run deploy/stage-native-runtime.ts)
  else
    # Fallback: download directly via the GitHub release tag
    manifest="$src_dir/backend/runtime-assets/manifest.json"
    archive_name="$(grep -oP '"archiveName"\s*:\s*"\K[^"]+' "$manifest")"
    source_commit="$(grep -oP '"sourceCommit"\s*:\s*"\K[^"]+' "$manifest")"
    tag="native-runtime-${source_commit:0:12}"
    dl_url="https://github.com/useagenthq/useagent/releases/download/${tag}/${archive_name}"
    echo "  $dl_url"
    curl -fsSL -o "$src_dir/backend/runtime-assets/$archive_name" "$dl_url"
  fi
else
  echo "Native runtime already staged."
fi

# ── 6) Build & start ────────────────────────────────────────────────────────────
docker compose up -d --build

# ── 7) Bootstrap admin user (one-shot, idempotent) ─────────────────────────────
admin_email="$(grep -E '^BOOTSTRAP_ADMIN_EMAIL=' "$env_file" | head -n1 | cut -d= -f2- || true)"
admin_password="$(grep -E '^BOOTSTRAP_ADMIN_PASSWORD=' "$env_file" | head -n1 | cut -d= -f2- || true)"
if [ -z "$admin_email" ] || [[ "$admin_email" == replace* ]]; then
  admin_email="admin@local.dev"
  set_var BOOTSTRAP_ADMIN_EMAIL "$admin_email"
fi
if [ -z "$admin_password" ] || [[ "$admin_password" == replace* ]] || [ ${#admin_password} -lt 12 ]; then
  admin_password="$(openssl rand -base64 24)"
  set_var BOOTSTRAP_ADMIN_PASSWORD "$admin_password"
fi
echo "Bootstrapping admin user…"
docker exec \
  -e BOOTSTRAP_ADMIN_EMAIL="$admin_email" \
  -e BOOTSTRAP_ADMIN_PASSWORD="$admin_password" \
  useagent-local-backend-1 bun run scripts/bootstrap-admin.ts

echo ""
echo "✓ UseAgent running → http://localhost:3400"
echo "  Admin login:"
echo "    Email:    $admin_email"
echo "    Password: $admin_password"
echo ""
echo "  Note: agent runs need GATEWAY_PUBLIC_URL set to a sandbox-reachable HTTPS origin."
echo "        (Cloudflare Tunnel / ngrok pointed at localhost:3202)"
