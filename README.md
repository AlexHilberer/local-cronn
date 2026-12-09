# local-cronn

Homelab setup of [cronn](https://github.com/umputun/cronn), a small cron scheduler with a web dashboard (job list, run history, manual runs). This repository only holds the configuration; the program is the upstream image `ghcr.io/umputun/cronn`.

## Files

| File | Purpose |
|------|---------|
| `scripts/docker-cleanup.sh` | Daily disk cleanup: logs above 10 MB are truncated, dangling images and build cache older than 24 hours are removed; volumes are never touched |
| `Dockerfile` | The upstream image plus bash and the Docker CLI |
| `docker-compose.yml` | The `cronn` service, dashboard on host port 8090, history in the volume `data` |
| `crontab` | The jobs, standard 5-field crontab syntax; changes are picked up without a restart |
| `.env.example` | Settings; copy to `.env` (git-ignored) |

## Run

```bash
cp .env.example .env     # set CRONN_WEB_PASSWORD_HASH, see the comment in the file
docker compose up -d
```

Open `http://<host>:8090` and sign in as `cronn` with the password behind the hash.

## Notes

- Jobs run inside the container, not on the host. The Docker socket and `~/central_postgres` are mounted, so jobs can run `central_postgres/scripts/backup.sh` (daily at 00:00); anyone with the dashboard password can therefore control Docker.
- Edit `crontab`; `--update` reloads it automatically.
- Update: `docker compose pull && docker compose up -d`; pin a release with `CRONN_VERSION`.
