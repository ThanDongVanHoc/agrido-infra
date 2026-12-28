"""Turns a short recording into Vietnamese text on this machine. Nothing is stored or sent on."""

import asyncio
from concurrent.futures import ThreadPoolExecutor
from contextlib import asynccontextmanager
import ctypes
from io import BytesIO
import os
from pathlib import Path
from threading import BoundedSemaphore

import av
import numpy as np
import sherpa_onnx
from fastapi import FastAPI, HTTPException, Request

RATE = 16_000
MAX_SECONDS = 31
MAX_BODY_BYTES = 1_500_000
# Memory grows with the length of what is heard at once, so a long recording is cut at quiet places.
LONGEST_PIECE = 14
SHORTEST_PIECE = 2
STEP = RATE // 50
here = Path(__file__).parent
model_dir = Path(os.environ.get("HEARING_MODEL_DIR", here / "model"))
# One thread: every further one would keep memory of its own.
listening = ThreadPoolExecutor(1)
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
        hotwords_score=2.0,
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


def pieces_of(samples: np.ndarray):
    longest = LONGEST_PIECE * RATE
    while len(samples) > longest:
        # What is left must be long enough to be heard as speech.
        first, last = longest * 9 // 20, min(longest, len(samples) - SHORTEST_PIECE * RATE)
        window = samples[first:last]
        steps = window[: len(window) // STEP * STEP].reshape(-1, STEP)
        loudness = np.convolve((steps**2).mean(1), np.ones(9) / 9, "same")
        cut = first + int(loudness.argmin()) * STEP + STEP // 2
        yield samples[:cut]
        samples = samples[cut:]
    yield samples


def words_of(model, samples: np.ndarray) -> str:
    stream = model.create_stream()
    stream.accept_waveform(RATE, samples)
    model.decode_stream(stream)
    return stream.result.text


def release_memory():
    """Hands freed memory back to the machine. Only glibc has it, and that is what the image uses."""
    trim = getattr(ctypes.CDLL(None), "malloc_trim", None) if os.name == "posix" else None
    if trim:
        trim(0)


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
    text = " ".join(words_of(app.state.model, piece) for piece in pieces_of(samples))
    release_memory()
    return {"text": " ".join(text.lower().split()), "seconds": seconds}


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
        loop = asyncio.get_running_loop()
        return await loop.run_in_executor(listening, text_of, request.app, bytes(body))
    finally:
        places_in_line.release()
