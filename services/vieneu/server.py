import asyncio
from concurrent.futures import ThreadPoolExecutor
from contextlib import asynccontextmanager, contextmanager, nullcontext
import ctypes
from hmac import compare_digest
from io import BytesIO
import os
from threading import Event, Lock, local
from time import monotonic
from typing import Annotated, Literal

import numpy as np
import onnxruntime as ort
import soundfile as sf
from fastapi import FastAPI, HTTPException, Request, Response
from pydantic import BaseModel, StringConstraints, ValidationError
from vieneu import Vieneu


VOICES = {"north": "Mai Anh", "central": "Ngọc Trân", "south": "Thùy Dung"}
SAMPLE_RATE = 48_000
MAX_BODY_BYTES = 24_000
MAX_WAV_BYTES = 16 * 1024 * 1024
FRAMES_PER_STEP = 25
SMALL_RATE = 24_000
MAX_TALKERS = 4
# A phone uses its own voice after four seconds, so a sentence that has waited this long is given up.
MAX_WAIT_SECONDS = 5


class Turns:
    """People in a conversation are answered first. Articles wait between two sounds until then."""

    def __init__(self):
        self.quiet = Event()
        self.quiet.set()
        self.counting = Lock()
        self.talkers = 0
        self.thread = local()

    @contextmanager
    def talk(self):
        with self.counting:
            if self.talkers >= MAX_TALKERS:
                raise HTTPException(503, "Busy")
            self.talkers += 1
            self.quiet.clear()
        try:
            yield
        finally:
            with self.counting:
                self.talkers -= 1
                if not self.talkers:
                    self.quiet.set()

    def talks(self):
        self.thread.urgent = True

    def give_way(self):
        if not getattr(self.thread, "urgent", False):
            self.quiet.wait()


turns = Turns()
# One thread each. Every further thread would keep memory of its own, and a few of them together
# with an article take more than the container has.
talking = ThreadPoolExecutor(1, initializer=turns.talks)
reading = ThreadPoolExecutor(1)


class SpeechRequest(BaseModel):
    text: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=2000)]
    voice: Literal["north", "central", "south"]
    # A small file for a phone on a slow connection.
    format: Literal["wav", "mp3"] = "wav"
    # Someone is waiting for this answer.
    urgent: bool = False


def use_little_memory(model: Vieneu):
    """Turns a sentence into sound in short steps instead of all at once.

    The result is the same. Decoding a whole sentence takes over 1 GB, the steps stay small.
    """
    engine = model.engine

    def decode(frames: np.ndarray) -> np.ndarray:
        state = engine._stream_new_state()
        parts = []
        for at in range(0, len(frames), FRAMES_PER_STEP):
            turns.give_way()
            parts.append(engine._stream_decode(frames[at : at + FRAMES_PER_STEP], state))
        return np.concatenate(parts)

    if engine.sess_codec_step is not None:
        engine._decode_codes = decode
        engine.sess_codec_dec = None
    engine.denoiser = None  # Only for cloning a voice from a recording.


def let_talk_go_first(model: Vieneu):
    """The engine keeps nothing between two sounds, so another sentence can go in between."""
    engine = model.engine
    next_sound = engine._acoustic_frame

    def sound(*args, **kwargs):
        turns.give_way()
        return next_sound(*args, **kwargs)

    engine._acoustic_frame = sound
    engine._lock = nullcontext()


def lean_session_options():
    options = SessionOptions()
    options.enable_cpu_mem_arena = False
    options.enable_mem_pattern = False
    return options


SessionOptions = ort.SessionOptions
ort.SessionOptions = lean_session_options


@asynccontextmanager
async def lifespan(app: FastAPI):
    app.state.token = os.environ.get("VIENEU_TOKEN", "").strip()
    model = Vieneu(
        mode="v3turbo",
        backend="onnx",
        precision=os.environ.get("VIENEU_PRECISION", "fp32"),
        threads=int(os.environ.get("VIENEU_THREADS", "0")),
    )
    use_little_memory(model)
    let_talk_go_first(model)
    app.state.voices = {region: model.get_preset_voice(name) for region, name in VOICES.items()}
    app.state.model = model
    yield


app = FastAPI(lifespan=lifespan, docs_url=None, redoc_url=None, openapi_url=None)


@app.get("/healthz")
def health():
    return {"status": "ready", "model": "vieneu-v3-turbo", "voices": list(VOICES)}


def release_memory():
    """Hands freed memory back to the machine. Only glibc has it, and that is what the image uses."""
    trim = getattr(ctypes.CDLL(None), "malloc_trim", None) if os.name == "posix" else None
    if trim:
        trim(0)


def generate(app: FastAPI, speech: SpeechRequest, asked: float) -> bytes:
    if speech.urgent and monotonic() - asked > MAX_WAIT_SECONDS:
        raise HTTPException(503, "Busy")
    samples = app.state.model.infer(speech.text, voice=app.state.voices[speech.voice])
    if samples.ndim != 1 or not samples.size or not np.isfinite(samples).all():
        raise HTTPException(502, "Invalid audio returned by model")
    if samples.size * 2 + 44 > MAX_WAV_BYTES:
        raise HTTPException(422, "Audio exceeds size limit")
    peak = np.max(np.abs(samples))
    if peak > 0:
        samples = samples * (0.9 / peak)
    sound = BytesIO()
    if speech.format == "mp3":
        pairs = samples[: samples.size // 2 * 2].reshape(-1, 2).mean(1)
        sf.write(sound, pairs, SMALL_RATE, format="MP3", bitrate_mode="CONSTANT", compression_level=0.75)
    else:
        sf.write(sound, samples, SAMPLE_RATE, format="WAV", subtype="PCM_16")
    return sound.getvalue()


@app.post("/v1/speech")
async def speech(request: Request):
    token = request.app.state.token
    provided = request.headers.get("authorization", "").encode()
    if token and not compare_digest(provided, f"Bearer {token}".encode()):
        raise HTTPException(401, "Unauthorized")

    body = bytearray()
    async for chunk in request.stream():
        if len(body) + len(chunk) > MAX_BODY_BYTES:
            raise HTTPException(413, "Request body exceeds size limit")
        body.extend(chunk)
    try:
        speech_request = SpeechRequest.model_validate_json(body)
    except ValidationError:
        raise HTTPException(422, "Provide text and a supported voice") from None

    loop = asyncio.get_running_loop()
    job = (request.app, speech_request, monotonic())
    if speech_request.urgent:
        with turns.talk():
            sound = await loop.run_in_executor(talking, generate, *job)
    else:
        sound = await loop.run_in_executor(reading, generate, *job)
    release_memory()
    media_type = "audio/mpeg" if speech_request.format == "mp3" else "audio/wav"
    return Response(sound, media_type=media_type, headers={"Cache-Control": "no-store"})
