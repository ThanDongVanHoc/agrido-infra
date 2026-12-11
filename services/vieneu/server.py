from contextlib import asynccontextmanager
from hmac import compare_digest
from io import BytesIO
import os
from threading import Lock
from typing import Annotated, Literal

import numpy as np
import soundfile as sf
from fastapi import FastAPI, HTTPException, Request, Response
from pydantic import BaseModel, StringConstraints, ValidationError
from starlette.concurrency import run_in_threadpool
from vieneu import Vieneu


VOICES = {"north": "Mai Anh", "central": "Ngọc Trân", "south": "Thùy Dung"}
SAMPLE_RATE = 48_000
MAX_BODY_BYTES = 24_000
MAX_WAV_BYTES = 16 * 1024 * 1024
inference_lock = Lock()


class SpeechRequest(BaseModel):
    text: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=2000)]
    voice: Literal["north", "central", "south"]


@asynccontextmanager
async def lifespan(app: FastAPI):
    app.state.token = os.environ.get("VIENEU_TOKEN", "").strip()
    model = Vieneu(mode="v3turbo", backend="onnx", precision="fp32")
    app.state.voices = {region: model.get_preset_voice(name) for region, name in VOICES.items()}
    app.state.model = model
    yield


app = FastAPI(lifespan=lifespan, docs_url=None, redoc_url=None, openapi_url=None)


@app.get("/healthz")
def health():
    return {"status": "ready", "model": "vieneu-v3-turbo", "voices": list(VOICES)}


def generate_wav(app: FastAPI, speech: SpeechRequest) -> bytes:
    with inference_lock:
        samples = app.state.model.infer(speech.text, voice=app.state.voices[speech.voice])
    if samples.ndim != 1 or not samples.size or not np.isfinite(samples).all():
        raise HTTPException(502, "Invalid audio returned by model")
    if samples.size * 2 + 44 > MAX_WAV_BYTES:
        raise HTTPException(422, "Audio exceeds size limit")
    wav = BytesIO()
    peak = np.max(np.abs(samples))
    if peak > 0:
        samples = samples * (0.9 / peak)
    sf.write(wav, samples, SAMPLE_RATE, format="WAV", subtype="PCM_16")
    return wav.getvalue()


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

    wav = await run_in_threadpool(generate_wav, request.app, speech_request)
    return Response(wav, media_type="audio/wav", headers={"Cache-Control": "no-store"})
