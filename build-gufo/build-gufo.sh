#!/usr/bin/env bash
# Rebuild the benchmark's pinned Gufo source with its reviewed ROCm 10.2 recipe.
# Equivalent to: docker compose --profile gufo-build build gufo-build
# Works with Docker or Podman; override the choice with CONTAINER_CLI.
set -Eeuo pipefail
gufo_commit=ca42c1761cc900cd823961e58d9c02ee9bf86133
image=gufo-local:ca42c1-rocm102

cli=${CONTAINER_CLI:-}
if [ -z "$cli" ]; then
    if command -v docker >/dev/null 2>&1; then
        cli=docker
    elif command -v podman >/dev/null 2>&1; then
        cli=podman
    else
        echo "Neither docker nor podman found; set CONTAINER_CLI." >&2
        exit 1
    fi
fi

# --progress is Docker-only; Podman prints plain build steps by default.
# The ${arr[@]+...} guard keeps bash 3.2 happy with an empty array under set -u.
progress=()
[ "$cli" = docker ] && progress=(--progress=plain)

# The Dockerfile lives next to this script; use its directory as the build context.
directory=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

"$cli" build ${progress[@]+"${progress[@]}"} --platform linux/amd64 \
    --build-arg GUFO_REPOSITORY=https://github.com/gufo-org/gufo.git \
    --build-arg "GUFO_COMMIT=$gufo_commit" \
    --tag "$image" "$directory"

"$cli" run --rm --network none --platform linux/amd64 "$image" gufo --version
