#!/bin/sh
set -e

echo "Applying database migrations..."
alembic upgrade head

if [ "$UVICORN_RELOAD" = "true" ]; then
  echo "Starting API with auto-reload (development)"
  exec uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
else
  exec uvicorn app.main:app --host 0.0.0.0 --port 8000 --workers 2
fi
