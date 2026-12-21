# NeMo-Speech.cpp realtime ASR (Nemotron 3.5) behind Caddy

# ---- base image to inherit from ----
FROM nvidia/cuda:12.8.1-base-ubuntu24.04 AS base

# Runtime libraries: cuBLAS for the CUDA backend, OpenMP and SentencePiece for nemo-speech
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    libcublas-12-8 \
    libgomp1 \
    libsentencepiece0 \
    && rm -rf /var/lib/apt/lists/*


# ---- Builder image ----
FROM nvidia/cuda:12.8.1-devel-ubuntu24.04 AS builder

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    cmake \
    git \
    libsentencepiece-dev \
    ninja-build \
    pkg-config \
    && rm -rf /var/lib/apt/lists/*

# main as of 2026-12-16 (0.3.1)
ARG NEMO_SPEECH_REF=6315159a53bb17472d36e0e08b38c805aa45a30d

WORKDIR /src

RUN git clone https://github.com/NVIDIA/NeMo-Speech.cpp.git . \
    && git checkout ${NEMO_SPEECH_REF} \
    && git submodule update --init --depth 1 llama.cpp third_party/cpp-httplib

# GPU architecture the CUDA kernels are compiled for: 90 is Hopper (H100, H200).
# The image does not run on older GPUs. In a ";"-separated list, each entry
# is a full compile of every kernel.
ARG CUDA_ARCHITECTURES="90"

# ASR and the HTTP server only: no TTS, NMT, diarization or gRPC.
# GGML_NATIVE=OFF keeps the binary portable across host CPUs.
# GGML_CUDA_NCCL=OFF avoids linking a multi-GPU library the base image lacks.
RUN scripts/configure.sh cuda-asr \
    -DNEMO_SPEECH_BUILD_HTTP=ON \
    -DNEMO_SPEECH_BUILD_DIAR=OFF \
    -DNEMO_SPEECH_BUILD_MIC_CAPTURE=OFF \
    -DGGML_NATIVE=OFF \
    -DGGML_CUDA_NCCL=OFF \
    "-DCMAKE_CUDA_ARCHITECTURES=${CUDA_ARCHITECTURES}" \
    && cmake --build --preset cuda-asr \
    && cmake --install build/cuda-asr --prefix /opt/nemo-speech


# ---- Production image ----
FROM base AS production

COPY --from=caddy:2.11 /usr/bin/caddy /usr/local/bin/caddy
COPY --from=builder /opt/nemo-speech /opt/nemo-speech

ENV PATH="/opt/nemo-speech/bin:$PATH"

# Create the directory first: when ADD creates it, --chmod applies to it too,
# and a 644 directory cannot be entered by the unprivileged user.
RUN mkdir /models

# Nemotron 3.5 streaming ASR model (revision and checksum from NeMo-Speech.cpp's models/index.json)
ADD --chmod=644 \
    --checksum=sha256:a5c435f294eea8f88ce68dd27b8c3bfea7f777cb2fbba04fcd30eaa555f429ae \
    https://huggingface.co/nvidia/nemotron-3.5-asr-streaming-0.6b/resolve/1c8deaecc64b91f034d73e08dd8b64625eb3395d/nemotron-3.5-asr-streaming-0.6b.q8_0.gguf \
    /models/nemotron-3.5-asr-streaming-0.6b.q8_0.gguf

COPY Caddyfile /etc/caddy/Caddyfile
COPY asr.yaml /etc/nemo-speech/asr.yaml
COPY --chmod=755 entrypoint /usr/local/bin/entrypoint

# Un-privileged user running the application
ARG DOCKER_USER=1000
USER ${DOCKER_USER}

EXPOSE 8080

ENTRYPOINT ["/usr/local/bin/entrypoint"]
