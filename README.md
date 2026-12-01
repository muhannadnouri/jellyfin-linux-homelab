# Jellyfin Linux Homelab

A reproducible, cross-distribution Jellyfin media server deployment
using Docker Compose.

Designed for Arch-based and Debian-based Linux distributions.

## Quick start

Set `MEDIA_DIR` to your host media directory in `.env`. For Chromecast on your
trusted LAN, also set `BIND_ADDRESS=0.0.0.0`.

```bash
git clone https://github.com/muhannadnouri/jellyfin-linux-homelab.git
cd jellyfin-linux-homelab
install -m 600 .env.example .env
nano .env
./scripts/install.sh
```

Open [Jellyfin](http://localhost:8096) and add `/media` as the library folder.

## Features

- Universal Linux installation script
- Docker installation when missing
- Existing Docker installation detection
- Docker Compose deployment
- Persistent configuration and cache
- Configurable media directory
- Localhost and LAN access
- Chromecast support
- Update, backup, and uninstall scripts
- Distribution-independent Compose configuration

## Supported distributions

### Arch-based
- Arch Linux
- CachyOS
- EndeavourOS

### Debian-based
- Debian
- Ubuntu
- Linux Mint

Other distributions may work but are not officially supported
by the installer.

## Requirements

- Linux host
- Python 3
- systemd
- sudo privileges
- Internet connection for initial installation
- Docker and Docker Compose (automatically installed if missing)

## Access Jellyfin

Default local address:

http://localhost:8096

For LAN access, configure:

```dotenv
BIND_ADDRESS=0.0.0.0
```

Then restart:

```bash
docker compose up -d
```

Find your LAN IP:

```bash
hostname -I
```

Connect from your phone:

```text
http://YOUR_LAN_IP:8096
```

## Maintenance

To upgrade, back up your configuration, then set `JELLYFIN_VERSION` in `.env` to
the desired release tag. The default is 12.4. Review the release notes before
upgrading. After updating, check `sudo docker compose ps` and the server logs.
The backup script archives the mounted configuration under `config/` alongside
`.env` and `compose.yaml`. It stops a running server during backup and starts it
again afterward. Archives in `backups/` are readable only by their owner.

Apply the configured version:

```bash
./scripts/update.sh
```

Backup:

```bash
./scripts/backup.sh
```

Uninstall container:

```bash
./scripts/uninstall.sh
```

## Directory structure

```text
jellyfin-linux-homelab/
├── compose.yaml
├── .env
├── config/
├── cache/
├── media/
├── backups/
├── docs/
└── scripts/
```

The actual media directory can live anywhere on the host.

Inside Jellyfin, it is always mounted at:

```text
/media
```

## Documentation

- [Installation](docs/INSTALLATION.md)
- [Configuration](docs/CONFIGURATION.md)
- [Chromecast](docs/CHROMECAST.md)
- [Troubleshooting](docs/TROUBLESHOOTING.md)

## Data safety

The uninstall script does not delete persistent data.

The media directory is mounted read-only in the container.

Backups include application configuration, not the original
movie collection.

## License

MIT
