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

container=$("${SUDO[@]}" "${COMPOSE[@]}" ps --all -q jellyfin)
if [[ -n "$container" ]]; then
    config=$("${SUDO[@]}" docker inspect --format '{{range .Mounts}}{{if eq .Destination "/config"}}{{.Source}}{{end}}{{end}}' "$container")
else
    config=$("${SUDO[@]}" "${COMPOSE[@]}" config --format json | python3 -c '
import json, sys
mounts = json.load(sys.stdin)["services"]["jellyfin"]["volumes"]
print(next(m["source"] for m in mounts if m["target"] == "/config"))
')
fi
[[ -d "$config" ]] || { echo "[ERROR] Missing configuration directory: $config" >&2; exit 1; }

umask 077
backup_dir="$PROJECT_DIR/backups"
install -d -m 700 "$backup_dir"
if [[ "$(realpath "$backup_dir")/" == "$(realpath "$config")/"* || "$(realpath "$config")" == / ]]; then
    echo "[ERROR] The backup destination must be outside the configuration directory." >&2
    exit 1
fi
temp=$(mktemp "$backup_dir/.partial-XXXXXXXX")
archive="$backup_dir/jellyfin-backup-$(date +%Y%m%d-%H%M%S)-${temp##*-}.tar.gz"

restart=false
cleanup() {
    rm -f -- "$temp"
    if [[ "$restart" == true ]]; then
        "${SUDO[@]}" "${COMPOSE[@]}" start jellyfin
    fi
}
trap cleanup EXIT

running=$("${SUDO[@]}" "${COMPOSE[@]}" ps --status running -q jellyfin)
if [[ -n "$running" ]]; then
    restart=true
    "${SUDO[@]}" "${COMPOSE[@]}" stop jellyfin
fi

# The calling user owns the output file. Only reading the configuration needs sudo.
"${SUDO[@]}" tar -czf - --exclude='./log' \
    --transform='flags=rh;s,^\.\(/\|$\),config\1,' \
    -C "$PROJECT_DIR" compose.yaml .env -C "$config" . > "$temp"
mv -T -- "$temp" "$archive"
echo "[SUCCESS] Backup created: $archive"
