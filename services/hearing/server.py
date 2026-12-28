"""Turns a short recording into Vietnamese text on this machine. Nothing is stored or sent on."""

from contextlib import asynccontextmanager
from io import BytesIO
import os
from pathlib import Path
from threading import BoundedSemaphore, Lock

import av
import numpy as np
import sherpa_onnx
from fastapi import FastAPI, HTTPException, Request
from starlette.concurrency import run_in_threadpool

RATE = 16_000
MAX_SECONDS = 31
MAX_BODY_BYTES = 1_500_000
here = Path(__file__).parent
model_dir = Path(os.environ.get("HEARING_MODEL_DIR", here / "model"))
one_at_a_time = Lock()
places_in_line = BoundedSemaphore(6)


def load_model():
    def file(pattern: str) -> str:
        return str(next(model_dir.glob(pattern)))

    return sherpa_onnx.OfflineRecognizer.from_transducer(
        encoder=file("encoder*.onnx"),
        decoder=file("decoder*.onnx"),
        joiner=file("joiner*.onnx"),
        tokens=file("tokens.txt"),
        num_threads=int(os.environ.get("HEARING_THREADS", "2")),
        decoding_method="modified_beam_search",
        max_active_paths=4,
        # Words of the field that sound like more common ones.
        modeling_unit="bpe",
        bpe_vocab=file("bpe.vocab"),
        hotwords_file=file("words.txt"),
        hotwords_score=1.5,
    )


def samples_of(recording: bytes) -> np.ndarray:
    """Phones record WebM, MP4 or Ogg. Only the sound is read, as one 16 kHz channel."""
    parts: list[np.ndarray] = []
    length = 0
    with av.open(BytesIO(recording)) as container:
        resampler = av.AudioResampler(format="flt", layout="mono", rate=RATE)
        frames = container.decode(container.streams.audio[0])
        for frame in frames:
            for piece in resampler.resample(frame):
                parts.append(piece.to_ndarray().reshape(-1))
                length += piece.samples
            if length > MAX_SECONDS * RATE:
                raise HTTPException(413, "Recording is too long")
        parts.extend(piece.to_ndarray().reshape(-1) for piece in resampler.resample(None))
    return np.concatenate(parts) if parts else np.zeros(0, dtype=np.float32)


def text_of(app: FastAPI, recording: bytes) -> dict:
    try:
        samples = samples_of(recording)
    except HTTPException:
        raise
    except Exception:
        raise HTTPException(422, "Not a recording that can be read") from None
    seconds = round(len(samples) / RATE, 1)
    if seconds < 0.2 or not np.isfinite(samples).all():
        return {"text": "", "seconds": seconds}
    # A phone held at arm's length is quiet.
    peak = float(np.abs(samples).max())
    if peak < 0.003:
        return {"text": "", "seconds": seconds}
    samples = samples * min(20.0, 0.7 / peak)
    with one_at_a_time:
        stream = app.state.model.create_stream()
        stream.accept_waveform(RATE, samples)
        app.state.model.decode_stream(stream)
    return {"text": " ".join(stream.result.text.lower().split()), "seconds": seconds}


@asynccontextmanager
async def lifespan(app: FastAPI):
    app.state.model = load_model()
    yield


app = FastAPI(lifespan=lifespan, docs_url=None, redoc_url=None, openapi_url=None)


@app.get("/healthz")
def health():
    return {"status": "ready"}


@app.post("/v1/text")
async def text(request: Request):
    body = bytearray()
    async for chunk in request.stream():
        if len(body) + len(chunk) > MAX_BODY_BYTES:
            raise HTTPException(413, "Recording is too large")
        body.extend(chunk)
    if not places_in_line.acquire(blocking=False):
        raise HTTPException(503, "Busy")
    try:
        return await run_in_threadpool(text_of, request.app, bytes(body))
    finally:
        places_in_line.release()
