#!/bin/bash
set -euo pipefail

ENV="${1:-dev}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
NOTEBOOK_DIR="$(cd "${SCRIPT_DIR}/../notebooks" && pwd)"

if [ "$ENV" = "dev" ]; then
  DATABASE="DEV_DB"
  SCHEMA="NOTEBOOKS"
elif [ "$ENV" = "prod" ]; then
  DATABASE="PROD_DB"
  SCHEMA="NOTEBOOKS"
else
  echo "Usage: $0 <dev|prod>"
  exit 1
fi

PROJECT_NAME="SNOWPARK_NOTEBOOK_PROJECT"

echo "=== Deploying notebooks to ${DATABASE}.${SCHEMA}.${PROJECT_NAME} ==="
echo "Environment: ${ENV}"
echo "Notebook dir: ${NOTEBOOK_DIR}"
echo ""

cd "${SCRIPT_DIR}"
python deploy_notebooks.py "${DATABASE}" "${SCHEMA}" "${PROJECT_NAME}" "${NOTEBOOK_DIR}"

echo ""
echo "=== Deployment complete ==="
