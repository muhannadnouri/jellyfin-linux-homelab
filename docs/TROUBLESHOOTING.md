
# Troubleshooting

## Docker daemon is not operational

Check:

```bash
sudo systemctl status docker
```

Start Docker:

```bash
sudo systemctl enable --now docker
```

Check:

```bash
sudo docker info
```

## Docker Compose is unavailable

Check:

```bash
docker compose version
```

Arch:

```bash
sudo pacman -S docker-compose
```

Debian/Ubuntu:

```bash
sudo apt install docker-compose-v2
```

If unavailable in your release, install the Compose
plugin from Docker's official package repository.

## Container name already in use

The installer recognizes the Jellyfin container managed by this Compose project.
If another container owns the name, the installer shows its mounts. Press Enter
to cancel, or answer `y` to rename and stop the old container and start the
Compose deployment. The new server uses the directories in `.env`. To keep
existing accounts and libraries, check the old `/config` mount and back up its
contents before switching. A fresh configuration directory starts a fresh server.

If startup fails after the switch, use `sudo docker compose down` in this
repository to release the name and port. Rename the saved container using
`sudo docker rename SAVED_NAME jellyfin`, then run `sudo docker start jellyfin`
if it was previously running. Renaming preserves the container and its mounts.
If both servers use the same configuration directory, a version upgrade may
also require restoring your pre-upgrade configuration backup.

## Jellyfin container is not running

```bash
docker compose ps
```

Inspect logs:

```bash
docker compose logs --tail=100 jellyfin
```

Restart:

```bash
docker compose restart jellyfin
```

## Media library is empty

Check the host directory:

```bash
ls -lah "/srv/media/movies"
```

Check the container:

```bash
docker exec jellyfin ls -lah /media
```

If the files appear inside /media, the Docker bind mount
is working.

In Jellyfin, add:

```text
/media
```

Do not add the host path.

## Directory not found

Example error:

```text
Could not find a part of the path
/srv/media/movies
```

This usually means Jellyfin is being given a host path
that does not exist inside the container.

Correct the library folder to:

```text
/media
```

Check the Compose mapping:

```yaml
- "${MEDIA_DIR:-./media}:/media:ro"
```

After changing MEDIA_DIR, recreate the container:

```bash
docker compose up -d --force-recreate
```

## Files appear but cannot be read

Check permissions:

```bash
namei -l /path/to/media
```

Check the container:

```bash
docker exec jellyfin id
docker exec jellyfin ls -lah /media
```

The container needs execute permission on every
parent directory and read permission on the files.

## Chromecast plays audio but no video

Inspect:

1. Source codecs.
2. Chromecast compatibility.
3. FFmpeg transcoding logs.
4. Transcoding cache.
5. LAN connectivity.

See [CHROMECAST.md](CHROMECAST.md).

## Check server logs

```bash
docker logs --since 15m jellyfin
```

Search:

```bash
docker logs --since 15m jellyfin 2>&1 |
grep -iE 'error|warning|exception|ffmpeg|transcod'
```

## Check port availability

```bash
sudo ss -ltnp | grep 8096
```

## Recreate the container

```bash
docker compose down
docker compose up -d
```

This preserves bind-mounted configuration, cache,
and media directories.

## Resetting the deployment

Do not delete config/ unless you intend to reset
Jellyfin's database, users, and settings.

Always create a backup first.
