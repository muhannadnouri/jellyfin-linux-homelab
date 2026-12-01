#!/usr/bin/env bash
set -euo pipefail

# Exercise the installer with an existing Docker host and a PATH without ".".
root=$(cd -- "$(dirname -- "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/project/scripts" "$tmp/bin"
cp "$root/scripts/install.sh" "$tmp/project/scripts/"
cp "$root"/{compose.yaml,.env.example} "$tmp/project/"
printf 'ID=cachyos\nID_LIKE=arch\n' > "$tmp/os-release"
sed -i "s|/etc/os-release|$tmp/os-release|g" "$tmp/project/scripts/install.sh"
printf '#!/bin/sh\nexec "$@"\n' > "$tmp/bin/sudo"
printf '#!/bin/sh\nexit 0\n' > "$tmp/bin/systemctl"
REAL_DOCKER=$(command -v docker)
export REAL_DOCKER
cat > "$tmp/bin/docker" <<'MOCK'
#!/bin/sh
echo "$*" >> "$CALLS"
case "$1 $2" in
    'compose config') exec "$REAL_DOCKER" "$@" ;;
    'ps -aq') printf '%s\n' "${EXISTING:-}" ;;
    'compose ps') printf '%s\n' "${MANAGED:-}" ;;
esac
MOCK
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH" CALLS="$tmp/calls"
cd "$tmp"
project/scripts/install.sh
cmp project/.env project/.env.example
printf 'MEDIA_DIR="./my movies"\n' > project/.env
cat >> project/.env <<'ENV'
TZ="$(touch SHELL_RAN)"
BIND_ADDRESS=0.0.0.0
JELLYFIN_PORT=9096
ENV
project/scripts/install.sh > install.log
grep -Fq 'LAN URL: http://<YOUR-LAN-IP>:9096' install.log
test ! -e project/SHELL_RAN
test -d "project/my movies"
grep -Fxq 'compose up -d' "$CALLS"

export EXISTING=abcdef1234567890
: > "$CALLS"
if project/scripts/install.sh </dev/null; then exit 1; fi
if grep -Eq '^(stop|rename|compose up) ' "$CALLS"; then exit 1; fi
project/scripts/install.sh <<< yes
grep -Fxq "rename $EXISTING jellyfin-previous-abcdef123456" "$CALLS"
grep -Fxq "stop $EXISTING" "$CALLS"
grep -Fxq 'compose up -d' "$CALLS"
: > "$CALLS"
MANAGED="$EXISTING" project/scripts/install.sh </dev/null
grep -Fxq 'compose up -d' "$CALLS"
if grep -Eq '^(stop|rename) ' "$CALLS"; then exit 1; fi
