#!/bin/bash
# pmm-setup.sh

set -e

PMM_SERVER="pmm:8080"
PMM_USER="admin"
PMM_PASS="admin"

echo "Waiting for PMM Server..."
until curl -f -s "$PMM_SERVER" > /dev/null; do
  echo "PMM not ready, waiting..."
  sleep 5
done

echo "Configuring PMM Client..."
pmm-agent setup \
  --server-address="$PMM_SERVER" \
  --server-username="$PMM_USER" \
  --server-password="$PMM_PASS" \
  --server-insecure-tls

echo "Adding PostgreSQL service..."
pmm-agent add postgresql \
  --service-name="pgbench-postgres" \
  --host="postgres" \
  --port=5432 \
  --username="postgres" \
  --password="postgres" \
  --query-source=pgstatements

echo "PMM monitoring started!"
tail -f /dev/null
