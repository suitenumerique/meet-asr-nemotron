# meet-asr-nemotron

Docker image serving NVIDIA's Nemotron 3.5 streaming speech recognition model
with [NeMo-Speech.cpp](https://github.com/NVIDIA/NeMo-Speech.cpp), behind Caddy.
It is built for a single-container GPU host such as RunPod.

Only speech recognition is compiled in: no speech synthesis, translation,
diarization or gRPC.

## Run

```bash
docker run --gpus all -p 8080:8080 \
  -e NEMO_SPEECH_HTTP_API_KEY=<secret> \
  lasuite/meet-asr-nemotron:main
```

The image is built for H100 and H200 GPUs only. The host needs an NVIDIA driver
that supports CUDA 12.8 or newer.

| Endpoint | Use |
|---|---|
| `ws://<host>:8080/v1/audio/transcriptions/realtime` | realtime transcription (PCM16 frames) |
| `GET /ready` | readiness, without authentication |

Clients authenticate with `Authorization: Bearer <secret>`. Without
`NEMO_SPEECH_HTTP_API_KEY` the API is open.

On RunPod, expose HTTP port 8080: its proxy terminates TLS, so Caddy serves
plain HTTP.

## Self-hosting on a VM

The VM needs an NVIDIA driver and the NVIDIA Container Toolkit.

Behind a reverse proxy or load balancer that already terminates TLS, nothing
changes: forward to port 8080, WebSocket upgrades included.

Without one, give Caddy the public hostname and it serves HTTPS itself, with a
certificate from Let's Encrypt. The DNS record must point to the VM and ports
80 and 443 must be reachable:

```yaml
services:
  asr:
    image: lasuite/meet-asr-nemotron:main
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
    environment:
      SITE_ADDRESS: asr.example.org
      NEMO_SPEECH_HTTP_API_KEY: <secret>
    volumes:
      # Keeps the certificate across restarts. Must be writable by uid 1000:
      # mkdir caddy-data && sudo chown 1000:1000 caddy-data
      - ./caddy-data:/home/ubuntu/.local/share/caddy
    deploy:
      resources:
        reservations:
          devices:
            - driver: nvidia
              count: all
              capabilities: [gpu]
```

## Configuration

- [`asr.yaml`](asr.yaml) is the server configuration. `asr.batching.state_arena_slots`
  caps concurrent streams and `http.threads` must stay above it, because each
  open WebSocket holds one worker.
- Any key can be overridden at run time with a `NEMO_SPEECH_<KEY>` environment
  variable, for example `NEMO_SPEECH_HTTP_THREADS=80`.
- [`Caddyfile`](Caddyfile) forwards port 8080 to the server on loopback.

## Build

```bash
docker build --target production -t meet-asr-nemotron .
```

The Dockerfile pins NeMo-Speech.cpp to a commit (`NEMO_SPEECH_REF`) and the
model to a revision and checksum. Pushes to `main` and `v*` tags publish
`lasuite/meet-asr-nemotron` to Docker Hub.
