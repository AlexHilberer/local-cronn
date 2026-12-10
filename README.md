# local-cronn

Homelab setup of [cronn](https://github.com/umputun/cronn), a small cron scheduler with a web dashboard (job list, run history, manual runs). This repository only holds the configuration; the program is the upstream image `ghcr.io/umputun/cronn`.

## Files

| File | Purpose |
|------|---------|
| `scripts/docker-cleanup.sh` | Daily disk cleanup: logs above 10 MB are truncated, dangling images and build cache older than 24 hours are removed; volumes are never touched |
| `Dockerfile` | The upstream image plus bash and the Docker CLI |
| `docker-compose.yml` | The `cronn` service, dashboard on port 8090 of the Docker bridge, history in the volume `data` |
| `crontab` | The jobs, standard 5-field crontab syntax; changes are picked up without a restart |
| `.env.example` | Settings; copy to `.env` (git-ignored) |

## Run

```bash
cp .env.example .env
docker compose up -d
```

Open `https://cronn.hilberer.dev`; the sign-in is done by authentik (caddy forward auth). The container has no password of its own and port 8090 is bound to the Docker bridge (`172.17.0.1`), so it is not reachable from the LAN.

## Notes

- Jobs run inside the container, not on the host. The Docker socket and `~/central_postgres` are mounted, so jobs can run `central_postgres/scripts/backup.sh` (daily at 00:00); anyone with the dashboard password can therefore control Docker.
- Edit `crontab`; `--update` reloads it automatically.
- Update: `docker compose pull && docker compose up -d`; pin a release with `CRONN_VERSION`.
