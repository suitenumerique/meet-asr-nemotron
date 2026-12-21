#!/usr/bin/env python3
"""Stream a WAV file to the realtime ASR endpoint and print every server event.

    pip install "websockets>=13"
    ASR_API_KEY=<secret> python smoke_test.py wss://<pod-id>-8080.proxy.runpod.net sample.wav

The WAV must be mono 16-bit PCM (any sample rate from 8 to 96 kHz).
"""
import asyncio
import json
import os
import sys
import wave

from websockets.asyncio.client import connect


async def main(base_url, wav_path):
    with wave.open(wav_path, "rb") as wav:
        if wav.getnchannels() != 1 or wav.getsampwidth() != 2:
            sys.exit("the WAV file must be mono 16-bit PCM")
        rate = wav.getframerate()
        pcm = wav.readframes(wav.getnframes())

    url = base_url.rstrip("/") + "/v1/audio/transcriptions/realtime"
    headers = {"Authorization": "Bearer " + os.environ["ASR_API_KEY"]}

    async with connect(url, additional_headers=headers) as ws:

        async def print_events():
            async for message in ws:
                event = json.loads(message)
                print(event)
                if event.get("type") in ("input_audio_buffer.committed", "error"):
                    return

        events = asyncio.create_task(print_events())

        await ws.send(json.dumps({"type": "session.update", "session": {"sample_rate": rate}}))

        chunk = rate * 2 // 10  # 100 ms of 16-bit mono audio
        for start in range(0, len(pcm), chunk):
            await ws.send(pcm[start : start + chunk])
            await asyncio.sleep(0.1)  # real-time pace

        await ws.send(json.dumps({"type": "input_audio_buffer.commit"}))
        try:
            await asyncio.wait_for(events, timeout=30)
        except asyncio.TimeoutError:
            print("no commit acknowledgement within 30 s")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    asyncio.run(main(sys.argv[1], sys.argv[2]))
