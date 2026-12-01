#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/project/scripts" "$tmp/project/config" "$tmp/active config/log" "$tmp/bin"
cp "$root/scripts/backup.sh" "$tmp/project/scripts/"
cp "$root/compose.yaml" "$tmp/project/"
cd "$tmp/project"
printf 'CONFIG_DIR="../active config"\n' > .env
touch config/stale "$tmp/active config/database" "$tmp/active config/log/private"
REAL_DOCKER=$(command -v docker)
export REAL_DOCKER CALLS="$tmp/calls" ACTIVE="$tmp/active config"
printf '#!/bin/sh\nexec "$@"\n' > "$tmp/bin/sudo"
cat > "$tmp/bin/docker" <<'MOCK'
#!/bin/sh
echo "$*" >> "$CALLS"
case "$1 $2 $3" in
    'compose config --format') exec "$REAL_DOCKER" "$@" ;;
    'compose ps --all'|'compose ps --status') echo "${CONTAINER:-}" ;;
    'inspect --format '*) echo "$ACTIVE" ;;
esac
MOCK
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH"
umask 022
./scripts/backup.sh
archives=(backups/*.tar.gz)
test "$(stat -c %a backups)" = 700
test "$(stat -c %a "${archives[0]}")" = 600
contents=$(tar -tzf "${archives[0]}")
for entry in config/database compose.yaml .env; do grep -Fxq "$entry" <<< "$contents"; done
if grep -Eq 'stale|private' <<< "$contents"; then exit 1; fi
if grep -Eq '^compose (start|stop)' "$CALLS"; then exit 1; fi

# An edited .env can differ from the mounted configuration of a running server.
export CONTAINER=container-id
printf 'CONFIG_DIR=./config\n' > .env
./scripts/backup.sh
archives=(backups/*.tar.gz)
test "${#archives[@]}" = 2
for archive in "${archives[@]}"; do
    tar -tzf "$archive" config/database >/dev/null
done
grep -Fxq 'compose stop jellyfin' "$CALLS"
grep -Fxq 'compose start jellyfin' "$CALLS"

: > "$CALLS"
printf '#!/bin/sh\nexit 1\n' > "$tmp/bin/tar"
chmod +x "$tmp/bin/tar"
if ./scripts/backup.sh; then exit 1; fi
test -z "$(find backups -name '.partial-*' -print -quit)"
archives=(backups/*.tar.gz)
test "${#archives[@]}" = 2
grep -Fxq 'compose start jellyfin' "$CALLS"
