
# Configuration Guide

## Environment variables

| Variable | Default | Description |
|---|---|---|
| JELLYFIN_VERSION | 12.4 | Jellyfin container image tag |
| JELLYFIN_PORT | 8096 | Host HTTP port |
| BIND_ADDRESS | 127.0.0.1 | Host bind address |
| TZ | Etc/UTC | Container timezone |
| CONFIG_DIR | ./config | Persistent configuration |
| CACHE_DIR | ./cache | Transcoding cache |
| MEDIA_DIR | ./media | Host media directory |

## Host versus container paths

This distinction is important.

Example:

```dotenv
MEDIA_DIR=/srv/media/movies
```

Docker maps that host directory to:

```text
/media
```

Therefore:

Host:

```text
/srv/media/movies
```

Container:

```text
/media
```

Jellyfin must use:

```text
/media
```

Never enter the host path in the Jellyfin library configuration.

## Network configuration

### Localhost only

```dotenv
BIND_ADDRESS=127.0.0.1
```

Accessible only from the host.

### LAN access

```dotenv
BIND_ADDRESS=0.0.0.0
```

Accessible through the host's LAN address, subject to
firewall rules.

Find the host address:

```bash
hostname -I
```

Example:

```text
http://192.168.1.105:8096
```

Do not expose Jellyfin directly to the public internet
without an appropriately secured remote-access setup.

## Firewall

Binding to `0.0.0.0` publishes Jellyfin on every IPv4 interface. Docker’s
published ports can bypass ordinary host firewall rules. Restrict forwarded
traffic to your trusted subnet using Docker-aware firewall rules, and leave
router port forwarding disabled. [Docker firewall documentation](https://docs.docker.com/engine/network/packet-filtering-firewalls/)

## Storage

Persistent data:

```text
config/
cache/
```

The media mount is read-only:

```text
/media:ro
```

If Jellyfin cannot read files, check host directory
permissions and execute permissions on parent directories.

Useful commands:

```bash
namei -l /srv/media/movies
```

```bash
sudo docker exec jellyfin id
```

```bash
sudo docker exec jellyfin ls -lah /media
```

Do not solve permission problems by making your entire
home directory world-readable.
