#!/usr/bin/env sh
set -eu

CONNECT_URL="${CONNECT_URL:-http://localhost:18083}"
CONFIG_PATH="${1:-/app/infra/debezium/tpch-connector.json}"
CONNECTOR_NAME="tpch-postgres-connector"

echo "Waiting for Kafka Connect at ${CONNECT_URL}..."
i=0
until curl -fsS "${CONNECT_URL}/connectors" >/dev/null 2>&1; do
  i=$((i + 1))
  if [ "$i" -ge 60 ]; then
    echo "Timed out waiting for Kafka Connect" >&2
    exit 1
  fi
  sleep 2
done

if curl -fsS "${CONNECT_URL}/connectors/${CONNECTOR_NAME}" >/dev/null 2>&1; then
  echo "Connector ${CONNECTOR_NAME} already registered; checking status..."
else
  echo "Registering connector ${CONNECTOR_NAME}..."
  curl -fsS -X POST "${CONNECT_URL}/connectors" \
    -H "Content-Type: application/json" \
    --data @"${CONFIG_PATH}"
  echo ""
fi

sleep 3
curl -fsS "${CONNECT_URL}/connectors/${CONNECTOR_NAME}/status"
echo ""
