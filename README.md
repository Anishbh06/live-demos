# live-demos

One small container that runs three of my backend projects behind a single URL, so each can be tried in a browser.

| Path | Project |
|---|---|
| `/social/docs` | [fastapi-social-backend](https://github.com/Anishbh06/fastapi-social-backend) |
| `/documents/docs` | [document-intelligence-api](https://github.com/Anishbh06/document-intelligence-api) |
| `/tasks/docs` | [distributed-task-notification-engine](https://github.com/Anishbh06/distributed-task-notification-engine) |

## Screenshots

**Social API**: feed with JWT auth, ownership checks and a live API-call log (`/social-app/`)
![Social API](screenshots/social.png)

**Document Intelligence**: ask a PDF a question, answer cites its sources (`/documents-app/`)
![Document Intelligence](screenshots/documents.png)

**Task Engine**: five background jobs streaming progress over WebSocket (`/tasks-app/`)
![Task Engine](screenshots/tasks.png)

## How it works

- The Dockerfile clones each project and installs it in its own virtualenv, because their pinned dependency versions differ.
- `start.sh` runs migrations, starts the three apps on local ports, then starts nginx on the public port and routes by path prefix.
- The full versions of document-intelligence-api and task-engine use a Celery worker and Redis. A free host can't run a worker, so here they run with `INLINE_TASKS=true`: the job runs in a thread inside the API and progress goes straight to the WebSocket. Same code path, one process.
- Each project has its own database on one free Neon Postgres.

## Limits

- Free hosting. The container sleeps after a while without traffic, and the first request after that is slow.
- A thread is not a worker queue. Jobs are lost if the container restarts mid-task. That is fine for a demo, not for production.
- Shared database. Please don't upload anything private.

## Running it yourself

```
docker build -t live-demos .
docker run -p 10000:10000 -e NEON_BASE=postgresql://user:pass@host -e GEMINI_API_KEY=... live-demos
```

`NEON_BASE` is the Postgres server without a database name. It needs three databases: `social`, `docintel` and `tasks`.

CI builds the image against a throwaway Postgres and checks that every app answers.
