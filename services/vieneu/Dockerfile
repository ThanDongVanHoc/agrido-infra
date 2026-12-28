FROM python:3.11-slim-bookworm

ENV PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1 \
    HF_HOME=/opt/vieneu/cache HF_HUB_DISABLE_XET=1 \
    OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1

RUN apt-get update \
    && apt-get install -y --no-install-recommends libgomp1 \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home --uid 10001 tts \
    && mkdir -p /opt/vieneu/cache \
    && chown tts:tts /opt/vieneu/cache

WORKDIR /opt/vieneu
COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt

# int8 needs a quarter of the memory and a CPU with VNNI, otherwise the voice is distorted.
ARG VIENEU_PRECISION=fp32
ENV VIENEU_PRECISION=$VIENEU_PRECISION
USER tts
RUN python -c "from vieneu import Vieneu; Vieneu(mode='v3turbo', backend='onnx', precision='$VIENEU_PRECISION')"
# Two threads work here, so two pools of memory are enough.
ENV MALLOC_ARENA_MAX=2
COPY server.py ./
EXPOSE 8000
CMD ["uvicorn", "server:app", "--host", "0.0.0.0", "--limit-concurrency", "8", "--no-access-log"]
