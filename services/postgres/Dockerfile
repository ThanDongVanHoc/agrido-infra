# Same server as the base stack, plus the vector extension used by semantic search.
FROM postgres:16
RUN apt-get update \
  && apt-get install -y --no-install-recommends postgresql-16-pgvector \
  && rm -rf /var/lib/apt/lists/*
