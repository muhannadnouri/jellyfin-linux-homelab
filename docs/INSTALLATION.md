
# Installation Guide

## 1. Prepare the host

Update your operating system.

### CachyOS / Arch

```bash
sudo pacman -Syu
```

### Ubuntu / Debian

```bash
sudo apt update
sudo apt upgrade
```

## 2. Clone the repository

```bash
git clone https://github.com/muhannadnouri/jellyfin-linux-homelab.git
cd jellyfin-linux-homelab
```

## 3. Configure the environment

```bash
install -m 600 .env.example .env
nano .env
```

Example:

```dotenv
JELLYFIN_PORT=8096
BIND_ADDRESS=127.0.0.1
TZ=Etc/UTC

CONFIG_DIR=./config
CACHE_DIR=./cache
MEDIA_DIR=/srv/media/movies
```

Use an absolute path for MEDIA_DIR.

If the path contains spaces, quote it:

```dotenv
MEDIA_DIR="/home/user/My Movies"
```

## 4. Install Jellyfin

```bash
chmod +x scripts/*.sh
./scripts/install.sh
```

The installer detects the distribution, checks Docker,
starts its daemon, verifies Compose, creates storage directories,
pulls the Jellyfin image, and starts the container.

On Debian, Ubuntu, and Mint the installer checks apt for Docker and Compose
packages. When the native packages are unavailable, it uses Docker’s signed
repository for a recognized Debian or Ubuntu base release. Apt stops if the
installation would remove existing packages.

## 5. Open Jellyfin

```text
http://localhost:8096
```

Complete the initial setup wizard.

Create your administrator account.

## 6. Add a media library

In Jellyfin:

1. Open Dashboard.
2. Select Libraries.
3. Select Add Media Library.
4. Choose Movies or Shows.
5. Add the folder:

```text
/media
```

Do not enter the host path here.

The host path is mapped to /media inside the container.

## 7. Verify the media mount

On the host:

```bash
docker exec jellyfin ls -lah /media
```

Check that your video files appear.

Check file readability:

```bash
docker exec jellyfin sh -c \
  'find /media -maxdepth 1 -type f -print'
```

## 8. Verify the service

```bash
docker compose ps
docker compose logs -f jellyfin
```

## Notes

The configuration and cache directories persist across
container recreation.

The media directory is mounted read-only.

Changing MEDIA_DIR requires recreating the container:

```bash
docker compose up -d --force-recreate
```

If the directory changes, update the Jellyfin library
to use /media if necessary.
