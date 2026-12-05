# Stage 1: build the document intelligence UI as static files.
FROM node:20-slim AS ui
RUN apt-get update && apt-get install -y --no-install-recommends git ca-certificates && rm -rf /var/lib/apt/lists/*
ADD https://api.github.com/repos/Anishbh06/document-intelligence-api/git/refs/heads/main /tmp/v-ui
RUN git clone --depth 1 https://github.com/Anishbh06/document-intelligence-api /src
WORKDIR /src/frontend
RUN npm ci --no-audit --no-fund
ENV STATIC_EXPORT=1 NEXT_PUBLIC_BASE_PATH=/documents-app NEXT_PUBLIC_API_URL=/documents
RUN npx next build

# Stage 2: the three APIs plus nginx.
FROM python:3.12-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends nginx git gettext-base \
    && rm -rf /var/lib/apt/lists/*

# These three files change whenever a project gets a new commit, so Docker re-clones then.
ADD https://api.github.com/repos/Anishbh06/fastapi-social-backend/git/refs/heads/main /tmp/v-social
ADD https://api.github.com/repos/Anishbh06/document-intelligence-api/git/refs/heads/main /tmp/v-documents
ADD https://api.github.com/repos/Anishbh06/distributed-task-notification-engine/git/refs/heads/main /tmp/v-tasks

# Each project gets its own virtualenv because their pinned versions differ.
RUN set -e; \
    for p in fastapi-social-backend:social document-intelligence-api:documents distributed-task-notification-engine:tasks; do \
      repo="${p%%:*}"; dir="${p##*:}"; \
      git clone --depth 1 "https://github.com/Anishbh06/$repo" "/srv/$dir"; \
      python -m venv "/srv/$dir/.venv"; \
      "/srv/$dir/.venv/bin/pip" install --no-cache-dir -r "/srv/$dir/requirements.txt"; \
    done

COPY nginx.conf.template /etc/nginx/nginx.conf.template
COPY index.html waking.html /srv/
COPY social-app /srv/social-app
COPY tasks-app /srv/tasks-app
COPY --from=ui /src/frontend/out /srv/documents-app
COPY start.sh /start.sh
RUN chmod +x /start.sh

CMD ["/start.sh"]
