#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"

if [[ $EUID -eq 0 ]]; then
    SUDO=()
else
    SUDO=(sudo)
fi

cd "$PROJECT_DIR"

if "${SUDO[@]}" docker compose version >/dev/null 2>&1; then
    COMPOSE=(docker compose)
elif command -v docker-compose >/dev/null 2>&1; then
    COMPOSE=(docker-compose)
else
    echo "Docker Compose is unavailable."
    exit 1
fi

echo "[INFO] Pulling configured Jellyfin image..."
"${SUDO[@]}" "${COMPOSE[@]}" pull

echo "[INFO] Recreating Jellyfin container..."
"${SUDO[@]}" "${COMPOSE[@]}" up -d

echo "[SUCCESS] Jellyfin updated."

"${SUDO[@]}" "${COMPOSE[@]}" ps
