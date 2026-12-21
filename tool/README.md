# Smoke test

`smoke_test.py` streams a WAV file to a running server and prints the
transcription events it sends back.

```bash
cd tool
python3 -m venv .venv
source .venv/bin/activate
pip install "websockets>=13"

# 11-second sample, mono 16-bit WAV
curl -fL -o jfk.wav https://raw.githubusercontent.com/NVIDIA/NeMo-Speech.cpp/6315159a53bb17472d36e0e08b38c805aa45a30d/test_files/asr/wav/test/jfk.wav

ASR_API_KEY=<secret> python smoke_test.py wss://<pod-id>-8080.proxy.runpod.net jfk.wav
```

The sample is [`jfk.wav`](https://github.com/NVIDIA/NeMo-Speech.cpp/blob/6315159a53bb17472d36e0e08b38c805aa45a30d/test_files/asr/wav/test/jfk.wav)
from NeMo-Speech.cpp's test files. Any mono 16-bit WAV works.

Expected output: `session.created`, `...transcription.delta` events while the
audio plays, `...transcription.completed` with the final text, then
`input_audio_buffer.committed`.
