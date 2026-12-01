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
    echo "[ERROR] Docker Compose unavailable."
    exit 1
fi

echo "This will remove the Jellyfin container."
echo "Your media, configuration, and cache will be preserved."
echo

read -r -p "Are you sure? (y/N): " ANSWER

if [[ ! "$ANSWER" =~ ^[Yy]$ ]]; then
    echo "Cancelled."
    exit 0
fi

"${SUDO[@]}" "${COMPOSE[@]}" down

echo "[SUCCESS] Jellyfin container removed."
echo "[INFO] Persistent data was preserved."
