#!/usr/bin/env bash
set -Eeuo pipefail

# ============================================================
# Jellyfin Homelab - Universal Installer
# Supported: Arch Linux, CachyOS, EndeavourOS,
#            Debian, Ubuntu, Linux Mint
# ============================================================

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"

log()  { printf '\033[1;34m[INFO]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[SUCCESS]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[WARNING]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[ERROR]\033[0m %s\n' "$*" >&2; exit 1; }

# Use sudo only when necessary.
if [[ $EUID -eq 0 ]]; then
    SUDO=()
else
    command -v sudo >/dev/null 2>&1 || die "sudo is required."
    SUDO=(sudo)
fi

# ------------------------------------------------------------
# Distribution detection
# ------------------------------------------------------------

[[ -r /etc/os-release ]] || die "Cannot detect Linux distribution."

# shellcheck source=/dev/null
source /etc/os-release

DISTRO="${ID:-}"
DISTRO_LIKE="${ID_LIKE:-}"

case "$DISTRO $DISTRO_LIKE" in
    *arch*)
        PLATFORM="arch"
        ;;
    *debian*|*ubuntu*)
        PLATFORM="debian"
        ;;
    *)
        die "Unsupported distribution: $DISTRO"
        ;;
esac

log "Detected distribution: ${PRETTY_NAME:-$DISTRO}"
log "Platform family: $PLATFORM"

# ------------------------------------------------------------
# Docker installation
# ------------------------------------------------------------

apt_candidate() {
    LC_ALL=C apt-cache policy "$1" | awk '/Candidate:/ && $2 != "(none)" {print $2}'
}

install_debian_packages() {
    local package version base suite repo key
    local engine=()
    "${SUDO[@]}" apt-get update
    if ! command -v docker >/dev/null; then
        engine=(docker.io)
    fi
    for package in docker-compose-plugin docker-compose-v2 docker-compose; do
        version=$(apt_candidate "$package")
        if [[ -z "$version" ]] || ! dpkg --compare-versions "$version" ge 2; then
            continue
        fi
        if [[ ${#engine[@]} == 0 || -n $(apt_candidate docker.io) ]]; then
            "${SUDO[@]}" apt-get install --no-remove -y "${engine[@]}" "$package"
            return
        fi
    done

    base=$DISTRO
    suite=${VERSION_CODENAME:-}
    if [[ $DISTRO == linuxmint && -n ${UBUNTU_CODENAME:-} ]]; then
        base=ubuntu
        suite=$UBUNTU_CODENAME
    elif [[ $DISTRO == linuxmint && -r /etc/debian_version ]]; then
        base=debian
        case "$(cat /etc/debian_version)" in
            12.*) suite=bookworm ;;
            13.*) suite=trixie ;;
        esac
    fi
    case "$base/$suite" in
        debian/bullseye|debian/bookworm|debian/trixie|ubuntu/jammy|ubuntu/noble|ubuntu/resolute|ubuntu/stonking) ;;
        *) die "No Docker repository configured for $DISTRO ($suite). Install Docker and Compose manually." ;;
    esac

    repo="https://download.docker.com/linux/$base"
    log "Using Docker's signed repository for $base $suite."
    "${SUDO[@]}" apt-get install --no-remove -y ca-certificates curl
    "${SUDO[@]}" install -d -m 0755 /etc/apt/keyrings
    key=$(mktemp)
    if ! curl -fsSL "$repo/gpg" -o "$key"; then
        rm -f "$key"
        die "Could not download the Docker signing key."
    fi
    "${SUDO[@]}" install -m 0644 "$key" /etc/apt/keyrings/docker.asc
    rm -f "$key"
    printf 'deb [arch=%s signed-by=/etc/apt/keyrings/docker.asc] %s %s stable\n' \
        "$(dpkg --print-architecture)" "$repo" "$suite" |
        "${SUDO[@]}" tee /etc/apt/sources.list.d/jellyfin-homelab-docker.list >/dev/null
    "${SUDO[@]}" apt-get update
    if (( ${#engine[@]} )); then
        engine=(docker-ce docker-ce-cli containerd.io)
    fi
    "${SUDO[@]}" apt-get install --no-remove -y "${engine[@]}" docker-compose-plugin
}

install_docker() {
    log "Docker is not installed. Installing..."

    case "$PLATFORM" in
        arch)
            "${SUDO[@]}" pacman -S --needed --noconfirm docker docker-compose
            ;;
        debian)
            install_debian_packages
            ;;
    esac
}

if command -v docker >/dev/null 2>&1; then
    ok "Docker is already installed."
else
    install_docker
fi

command -v docker >/dev/null 2>&1 || die "Docker installation failed."

# ------------------------------------------------------------
# Docker daemon
# ------------------------------------------------------------

if ! "${SUDO[@]}" systemctl is-active --quiet docker; then
    log "Starting Docker daemon..."
    "${SUDO[@]}" systemctl enable --now docker
fi

"${SUDO[@]}" docker info >/dev/null 2>&1 \
    || die "Docker daemon is not operational."

ok "Docker daemon is operational."

# ------------------------------------------------------------
# Docker Compose detection
# ------------------------------------------------------------

COMPOSE=()

if "${SUDO[@]}" docker compose version >/dev/null 2>&1; then
    COMPOSE=(docker compose)
elif command -v docker-compose >/dev/null 2>&1; then
    COMPOSE=(docker-compose)
else
    case "$PLATFORM" in
        arch) "${SUDO[@]}" pacman -S --needed --noconfirm docker-compose ;;
        debian) install_debian_packages ;;
    esac
    "${SUDO[@]}" docker compose version >/dev/null || die "Compose plugin installation failed."
    COMPOSE=(docker compose)
fi

ok "Docker Compose is available."

# ------------------------------------------------------------
# Project configuration
# ------------------------------------------------------------

cd "$PROJECT_DIR"

if [[ ! -f compose.yaml ]]; then
    die "compose.yaml not found in $PROJECT_DIR"
fi

if [[ ! -f .env ]]; then
    log "Creating .env from .env.example..."

    if [[ -f .env.example ]]; then
        install -m 600 .env.example .env
    else
        die ".env.example is missing."
    fi
fi

# ------------------------------------------------------------
# Persistent directories
# ------------------------------------------------------------

# Compose resolves .env and relative paths exactly as it will for deployment.
command -v python3 >/dev/null || die "Python 3 is required to read the Compose configuration."
urls=$("${SUDO[@]}" "${COMPOSE[@]}" config --format json | python3 -c '
import json, sys
from pathlib import Path

service = json.load(sys.stdin)["services"]["jellyfin"]
for mount in service["volumes"]:
    path = Path(mount["source"])
    path.mkdir(parents=True, exist_ok=True)
    target = mount["target"]
    print(f"{target} <- {path}", file=sys.stderr)

port = service["ports"][0]["published"]
bind = service["ports"][0]["host_ip"]
if bind in ("0.0.0.0", "127.0.0.1"):
    print(f"Local URL: http://localhost:{port}")
if bind == "0.0.0.0":
    print(f"LAN URL: http://<YOUR-LAN-IP>:{port}")
elif bind != "127.0.0.1":
    host = f"[{bind}]" if ":" in bind else bind
    print(f"Server URL: http://{host}:{port}")
')

# ------------------------------------------------------------
# Deploy Jellyfin
# ------------------------------------------------------------

log "Pulling Jellyfin image..."
"${SUDO[@]}" "${COMPOSE[@]}" pull

existing=$("${SUDO[@]}" docker ps -aq --no-trunc --filter 'name=^/jellyfin$')
if [[ -n "$existing" ]]; then
    managed=$("${SUDO[@]}" "${COMPOSE[@]}" ps --all -q jellyfin)
    if ! grep -Fxq "$existing" <<< "$managed"; then
        saved="jellyfin-previous-${existing:0:12}"
        warn "Another container owns the name jellyfin. Its current mounts are:"
        "${SUDO[@]}" docker inspect --format '{{range .Mounts}}{{println .Destination "<-" .Source}}{{end}}' "$existing"
        log "Compare these with the new mounts printed above."
        if ! read -r -p "Stop that container and rename it to $saved? [y/N] " answer ||
            [[ ! "$answer" =~ ^([Yy]|[Yy][Ee][Ss])$ ]]; then
            die "Cancelled. The existing container keeps its name and state."
        fi
        # Rename first so a name collision cannot take the existing server offline.
        "${SUDO[@]}" docker rename "$existing" "$saved"
        log "Previous container saved as $saved."
        "${SUDO[@]}" docker stop "$existing"
    fi
fi

log "Starting Jellyfin..."
"${SUDO[@]}" "${COMPOSE[@]}" up -d

# ------------------------------------------------------------
# Completion
# ------------------------------------------------------------

ok "Jellyfin deployment completed."

echo
echo "============================================================"
echo " Jellyfin is starting!"
echo "============================================================"
echo
echo "$urls"

echo
echo " Useful commands:"
echo "   docker compose ps"
echo "   docker compose logs -f jellyfin"
echo "   docker compose restart jellyfin"
echo
echo " Project directory: $PROJECT_DIR"
echo "============================================================"
