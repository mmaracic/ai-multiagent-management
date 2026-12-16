#!/usr/bin/env bash
# Clones the useagent repo at the pinned RELEASE_COMMIT into ./src/useagent so
# docker compose can build the app images (upstream's Dockerfiles COPY from the
# repo root, so the full source tree is required as build context).
set -euo pipefail
cd "$(dirname "$0")"

env_file=".env"
[ -f "$env_file" ] || { echo "Missing .env — copy .env.example to .env and fill it in first."; exit 1; }
release_commit="$(grep -E '^RELEASE_COMMIT=' "$env_file" | head -n1 | cut -d= -f2-)"
if [ -z "$release_commit" ] || [ "${#release_commit}" -lt 40 ]; then
  echo "RELEASE_COMMIT in .env must be a full 40-char git commit (git ls-remote https://github.com/useagenthq/useagent main)"; exit 1;
fi

src_dir="src/useagent"
current=""
if [ -d "$src_dir/.git" ]; then
  current="$(git -C "$src_dir" rev-parse HEAD)"
  if [ "$current" = "$release_commit" ]; then
    echo "Already at $release_commit."
  else
    git -C "$src_dir" restore Dockerfile.frontend
    git -C "$src_dir" fetch --depth 1 origin "$release_commit" || \
      git -C "$src_dir" fetch --unshallow || true
    git -C "$src_dir" checkout --detach "$release_commit"
  fi
else
  mkdir -p src
  git clone https://github.com/useagenthq/useagent.git "$src_dir"
  git -C "$src_dir" fetch --depth 1 origin "$release_commit" || \
    git -C "$src_dir" fetch --unshallow || true
  git -C "$src_dir" checkout --detach "$release_commit"
fi

# Next rewrites are generated during `next build`, so the runtime environment
# alone cannot retarget the standalone frontend from localhost to the backend
# service. Upstream versions that do not expose this build argument need this
# small, repeatable adjustment before Docker builds.
frontend_dockerfile="$src_dir/Dockerfile.frontend"
if ! grep -q '^ARG USEAGENT_API_ORIGIN$' "$frontend_dockerfile"; then
  sed -i \
    '/FROM ${NODE_IMAGE} AS build/,/ENV NEXT_PUBLIC_USEAGENT_RELEASE_COMMIT/{
      /ARG RELEASE_COMMIT/a\
ARG USEAGENT_API_ORIGIN\
ENV USEAGENT_API_ORIGIN=${USEAGENT_API_ORIGIN}
    }' \
    "$frontend_dockerfile"
fi

echo "Prepared $src_dir at $release_commit"
