#!/bin/sh
# Runs the three APIs and an nginx front door in one container.
# Needs: NEON_BASE (postgresql://user:pass@host), GEMINI_API_KEY. PORT is set by the host.
set -e
export PORT="${PORT:-10000}"
export PGSSLMODE="${PGSSLMODE:-require}"   # libpq and asyncpg both read this, so the URLs need no query string

# Accept either the bare server or a full connection string: keep scheme, credentials and host only.
NEON_BASE="$(printf '%s' "$NEON_BASE" | sed -E 's#^(postgres(ql)?://[^/?]+).*#\1#')"
NEON_BASE="postgresql://${NEON_BASE#*://}"

SECRET="${APP_SECRET:-$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n')}"

# 1. social backend (sync psycopg2)
cd /srv/social
DATABASE_URL="$NEON_BASE/social" SECRET_KEY="$SECRET" ALGORITHM=HS256 ACCESS_TOKEN_EXPIRE_MINUTES=60 \
  .venv/bin/alembic upgrade head
DATABASE_URL="$NEON_BASE/social" SECRET_KEY="$SECRET" ALGORITHM=HS256 ACCESS_TOKEN_EXPIRE_MINUTES=60 \
  .venv/bin/uvicorn app.main:app --host 127.0.0.1 --port 8001 --root-path /social &

# 2. document intelligence (no Celery worker, tasks run inline)
cd /srv/documents
export_docs="DATABASE_URL=postgresql+asyncpg://${NEON_BASE#postgresql://}/docintel INLINE_TASKS=true SECRET_KEY=$SECRET GEMINI_API_KEY=${GEMINI_API_KEY:-unset} RATE_LIMIT_REQUESTS=120"
env $export_docs .venv/bin/alembic upgrade head
env $export_docs .venv/bin/uvicorn app.main:app --host 127.0.0.1 --port 8002 --root-path /documents &

# 3. task engine (no Celery worker, no Redis, progress goes straight to WebSockets)
cd /srv/tasks
export_tasks="DATABASE_URL=postgresql+asyncpg://${NEON_BASE#postgresql://}/tasks INLINE_TASKS=true JWT_SECRET_KEY=$SECRET"
env $export_tasks .venv/bin/alembic upgrade head
env $export_tasks .venv/bin/uvicorn app.main:app --host 127.0.0.1 --port 8003 --root-path /tasks &

envsubst '${PORT}' < /etc/nginx/nginx.conf.template > /etc/nginx/nginx.conf
exec nginx -g 'daemon off;'
