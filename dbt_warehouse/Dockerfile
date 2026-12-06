FROM python:3.11-slim

ENV DEBIAN_FRONTEND=noninteractive \
    DBT_PROFILES_DIR=/app/dbt_warehouse

RUN apt-get update && apt-get install -y --no-install-recommends \
    git \
    libpq-dev \
    && rm -rf /var/lib/apt/lists/*

RUN pip install --no-cache-dir \
    dbt-core==1.8.9 \
    dbt-postgres==1.8.2

WORKDIR /app/dbt_warehouse
