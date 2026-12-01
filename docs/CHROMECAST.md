
# Chromecast Streaming Guide

Connect the Chromecast to an HDMI port on your TV and select that HDMI input.
Any TV with a compatible HDMI input can serve as the display. Your phone
controls playback, and the Chromecast streams the video from Jellyfin.

## 1. Enable LAN access

Edit .env:

```dotenv
BIND_ADDRESS=0.0.0.0
```

Restart Jellyfin:

```bash
docker compose up -d
```

Find your LAN address:

```bash
hostname -I
```

Example:

```text
192.168.1.105
```

## 2. Connect your phone

Connect your phone to the same trusted Wi-Fi network.

Open:

```text
http://192.168.1.105:8096
```

Log in to Jellyfin.

## 3. Cast to Chromecast

Open the Jellyfin Android application.

1. Connect to your Jellyfin server.
2. Select a movie.
3. Select the Cast icon.
4. Choose your Chromecast.
5. Start playback.

The Chromecast must be able to reach the Jellyfin
server using its LAN address.

Do not configure the Chromecast to use localhost.

## 4. Troubleshooting audio without video

A common symptom is:

- Movie poster appears.
- Audio plays.
- Video remains black.
- Playback eventually stops.

Possible causes include:

- Unsupported video codec or profile.
- Unsupported container or streaming format.
- Transcoding failures.
- Network connectivity issues.
- Chromecast playback compatibility.

## 5. Inspect media codecs

Run:

```bash
docker exec jellyfin sh -c '
for f in /media/*.mp4; do
    echo "FILE: $f"

    /usr/lib/jellyfin-ffmpeg/ffprobe \
      -v error \
      -select_streams v:0 \
      -show_entries stream=codec_name,profile,pix_fmt,width,height \
      -of default=noprint_wrappers=1 "$f"

    /usr/lib/jellyfin-ffmpeg/ffprobe \
      -v error \
      -select_streams a:0 \
      -show_entries stream=codec_name,channels \
      -of default=noprint_wrappers=1 "$f"
done
'
```

H.264 video and AAC audio are commonly supported
formats, but actual compatibility depends on the
Chromecast model and playback profile.

## 6. Check Jellyfin logs

```bash
docker logs --since 10m jellyfin
```

Search for transcoding activity:

```bash
docker logs --since 10m jellyfin 2>&1 |
grep -iE 'ffmpeg|transcod|error|exception|playback'
```

Inspect Jellyfin logs inside the container:

```bash
docker exec jellyfin ls -lah /config/log
```

## 7. Inspect transcoding cache

```bash
docker exec jellyfin ls -lah /cache/transcodes/
```

A transcoding session can create:

- .m3u8 playlist files
- .ts video segments
- Temporary transcoding files

Files can disappear after a session finishes or
is cancelled. An empty directory after playback
does not prove transcoding failed.

## 8. Verify video decoding

```bash
docker exec jellyfin sh -c '
for f in /media/*.mp4; do
    echo "Testing: $f"

    /usr/lib/jellyfin-ffmpeg/ffmpeg \
      -v error \
      -i "$f" \
      -map 0:v:0 \
      -f null - \
      && echo "VIDEO DECODE: OK" \
      || echo "VIDEO DECODE: FAILED"
done
'
```

A successful decode verifies that FFmpeg can decode
the source video. It does not guarantee that the
Chromecast can play the resulting stream.

## 9. Check network accessibility

Verify that the Chromecast and phone are on the
same LAN.

Check that:

- Port 8096 is accessible from the LAN.
- The host firewall permits the connection.
- Wi-Fi client isolation is disabled.
- The server advertises a reachable LAN address.
- The Chromecast is not using a stale server URL.

## 10. Recommended approach

Start with software transcoding enabled in Jellyfin.

Do not disable transcoding simply because direct
playback works on your phone.

A phone and Chromecast can have different codec
and playback capabilities.

If playback fails, inspect the active session and
FFmpeg logs before changing transcoding settings.
