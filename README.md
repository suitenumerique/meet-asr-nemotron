# meet-asr-nemotron

Docker image serving NVIDIA's Nemotron 3.5 streaming speech recognition model
with [NeMo-Speech.cpp](https://github.com/NVIDIA/NeMo-Speech.cpp).

Only speech recognition is compiled in: no speech synthesis, translation,
diarization or gRPC.

## Run

```bash
docker run --gpus all -p 8080:8080 \
  -e NEMO_SPEECH_HTTP_API_KEY=<secret> \
  lasuite/meet-asr-nemotron:main
```

The image is built for Ada (L40, L40S, L4, RTX 40xx) and Hopper (H100, H200)
GPUs only. The host needs an NVIDIA driver that supports CUDA 12.8 or newer.

| Endpoint | Use |
|---|---|
| `ws://<host>:8080/v1/audio/transcriptions/realtime` | realtime transcription (PCM16 frames) |
| `GET /ready` | readiness, without authentication |

Clients authenticate with `Authorization: Bearer <secret>`. Without
`NEMO_SPEECH_HTTP_API_KEY` the API is open.

The server speaks plain HTTP. On RunPod, expose HTTP port 8080: its proxy
terminates TLS.

## Self-hosting on a VM

The VM needs an NVIDIA driver and the NVIDIA Container Toolkit.

The server does not terminate TLS: put a reverse proxy or load balancer in
front of it and forward to port 8080, WebSocket upgrades included.

## Configuration

- [`asr.yaml`](asr.yaml) is the server configuration. `asr.batching.state_arena_slots`
  caps concurrent streams and `http.threads` must stay above it, because each
  open WebSocket holds one worker.
- Any key can be overridden at run time with a `NEMO_SPEECH_<KEY>` environment
  variable, for example `NEMO_SPEECH_HTTP_THREADS=80`.
- To replace the whole file, mount your own over `/etc/nemo-speech/asr.yaml`,
  or mount a directory that contains `asr.yaml` at `/etc/nemo-speech`. It must
  be readable by uid 1000:

  ```bash
  docker run --gpus all -p 8080:8080 \
    -v ./asr.yaml:/etc/nemo-speech/asr.yaml:ro \
    lasuite/meet-asr-nemotron:main
  ```

## Test

[`tool/`](tool) has a script to check a running server.

## Build

```bash
docker build --target production -t meet-asr-nemotron .
```

The Dockerfile pins NeMo-Speech.cpp to a commit (`NEMO_SPEECH_REF`) and the
model to a revision and checksum. `CUDA_ARCHITECTURES` selects the GPUs the
image supports, for example `--build-arg CUDA_ARCHITECTURES=90` for H100 only.

Pushes to `main` publish `lasuite/meet-asr-nemotron:main` to Docker Hub.

## Contribute

Commit titles follow `<gitmoji>(<scope>) <subject>` and commits have a body:
[`.gitlint`](.gitlint) holds the rules, checked on pull requests. A pull
request also adds a line to the `Unreleased` section of
[`CHANGELOG.md`](CHANGELOG.md), or carries the `noChangeLog` label.

## Release

1. In [`CHANGELOG.md`](CHANGELOG.md), move the `Unreleased` entries under a
   new `## [X.Y.Z] - YYYY-MM-DD` heading and update the links at the bottom.
2. Commit on `main` as `🔖(release) release version X.Y.Z`.
3. Tag that commit `vX.Y.Z` and push the tag.

The tag publishes `lasuite/meet-asr-nemotron:vX.Y.Z` to Docker Hub and moves
`latest` to it.
