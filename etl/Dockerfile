FROM python:3.12-slim

ENV PYTHONUNBUFFERED=1

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    gzip \
    postgresql-client \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app/etl
COPY pyproject.toml ./
COPY warehouse_etl ./warehouse_etl
COPY tests ./tests
RUN pip install --no-cache-dir -e ".[test]"

CMD ["tail", "-f", "/dev/null"]
