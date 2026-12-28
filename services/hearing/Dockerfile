FROM python:3.12-slim-bookworm AS model
WORKDIR /model
RUN pip install --no-cache-dir sentencepiece==0.2.1
COPY words.txt prepare.py ./
RUN python prepare.py /ready

FROM python:3.12-slim-bookworm
ENV PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1 OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
    MALLOC_ARENA_MAX=2 \
    HEARING_MODEL_DIR=/opt/hearing/model
RUN useradd --create-home --uid 10002 hearing
WORKDIR /opt/hearing
COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt
COPY --from=model /ready ./model
COPY server.py ./
USER hearing
EXPOSE 8000
CMD ["uvicorn", "server:app", "--host", "0.0.0.0", "--limit-concurrency", "16", "--no-access-log"]
