# local-cronn

Job scheduler for a single-host homelab, based on [cronn](https://github.com/umputun/cronn): a small cron daemon with a web dashboard (job list, run history, manual runs). This repository holds the configuration only; the program is the upstream image `ghcr.io/umputun/cronn`.

## What it does

| Job | Schedule | Action |
|-----|----------|--------|
| Database backup | daily 00:00 | Runs `central_postgres/scripts/backup.sh` (rotating dumps of the central PostgreSQL) |
| Disk cleanup | daily 03:30 | Runs `scripts/docker-cleanup.sh` |
| Question import | daily 03:00 | Runs CertPrepper's `ingest/run.sh`, which imports new question packages from its inbox |
| Question sync | daily 04:00 | Runs CertPrepper's `sync/run.sh`, which compares the question bank with its peer system. It only reports (dry run) until `SYNC_APPLY=1` is set in CertPrepper's `sync/.env` |
| CertPrepper PDF refresh | Sundays 05:00 | Runs `python -m app.weekly` in the CertPrepper exporter container; queues missing, outdated and failed exam PDFs for its worker (the first run builds all variants) |
| CertPrepper budget resume | Sundays 05:30 | Runs `resume_budget_jobs`; re-queues imports and checks that stopped for the monthly model budget and embeds questions without a vector |
| System snapshot | every 5 minutes | Runs `scripts/system-snapshot.sh`: load, memory, top processes and how fast Docker answers, appended to `monitoring/snapshot-<date>.log` on the backup HDD (14 days kept). After a freeze the last entries show what the host was doing |
| Job scraper | daily 23:00 | Runs SkillAtlas's `jobs` container (`docker compose run --rm jobs`), only when `SkillAtlas/.env` exists |
| Activity sync | daily 23:00 | Optional: runs a container image from a private repository, only when `ACTIVITY_DIR` is set |

The cleanup script truncates container log files above 10 MB, removes dangling images and build cache older than 24 hours, and never touches volumes. It prints the free disk space before and after, so the run history in the dashboard doubles as a disk-usage log.

## How it works

- The image is the upstream cronn image plus `bash` and the Docker CLI (with the compose and buildx plugins), so jobs can drive the host's Docker daemon through the mounted socket.
- Jobs are plain 5-field crontab lines in `crontab`. cronn runs with `--update`, so edits apply without a restart.
- The CertPrepper weekly jobs call `docker compose -f "$CERTPREPPER_DIR/deployment/local/docker-compose.yml" exec -T exporter|backend ...`, so they use the stack's own `.env` and container environment and need no host environment of their own.
- The dashboard listens on port 8090, bound to the Docker bridge address only. It is reached through the reverse proxy, which asks the SSO provider before forwarding (forward authentication). The container has no password of its own.
- Run history is stored in the Docker volume `data`.

## Layout

| Path | Purpose |
|------|---------|
| `crontab` | The jobs |
| `scripts/docker-cleanup.sh` | Disk cleanup job |
| `scripts/system-snapshot.sh` | Host health snapshot job |
| `Dockerfile` | Upstream image plus bash and the Docker CLI |
| `docker-compose.yml` | The `cronn` service, mounts, port binding |
| `.env.example` | Settings; copy to `.env` (git-ignored) |
| `.github/workflows/deploy.yml` | Deploys on push to `main` via a self-hosted runner |

## Configuration

| Variable | Default | Meaning |
|----------|---------|---------|
| `CRONN_PORT` | `8090` | Host port of the dashboard |
| `CRONN_BIND` | `172.17.0.1` | Address the port is bound to (Docker bridge) |
| `TIME_ZONE` | `Europe/Berlin` | Time zone of the schedule |
| `CRONN_VERSION` | `latest` | Upstream release to build on |
| `ACTIVITY_DIR` | empty | Host path for the optional 23:00 job; empty disables it |
| `CERTPREPPER_DIR` | `/home/pi/CredPrepper` | Path of the CertPrepper checkout: daily `ingest` and `sync` jobs plus the Sunday `exporter`/`backend` compose commands, mounted at the same path inside the container |
| `SKILLATLAS_DIR` | `/home/pi/SkillAtlas` | Path of the SkillAtlas checkout with the daily `jobs` run, mounted at the same path inside the container |
| `POSTGRES_BACKUP_DIR` | `/home/pi/central_postgres` | Path of the `central_postgres` checkout, mounted at the same path inside the container |
| `BACKUP_DISK_DIR` | `/mnt/bulk/backups` | Folder on the backup HDD, mounted at the same path inside the container; `central_postgres/.env` sends the dumps there with `BACKUP_DIR` |

## Host setup for crash diagnosis

One-time steps on the host (run as root), so a freeze leaves logs and the host can recover on its own:

```bash
# Keep the system journal across reboots, capped at 100 MB on the SD card
sudo mkdir -p /var/log/journal /etc/systemd/journald.conf.d
printf '[Journal]\nStorage=persistent\nSystemMaxUse=100M\nSystemKeepFree=2G\nMaxRetentionSec=14day\nSyncIntervalSec=1min\n' | sudo tee /etc/systemd/journald.conf.d/persistent.conf
sudo systemctl restart systemd-journald

# Reboot by itself when the system stops answering (hardware watchdog) or panics
sudo mkdir -p /etc/systemd/system.conf.d
printf '[Manager]\nRuntimeWatchdogSec=15\nRebootWatchdogSec=2min\n' | sudo tee /etc/systemd/system.conf.d/watchdog.conf
echo 'kernel.panic = 10' | sudo tee /etc/sysctl.d/90-panic.conf
sudo sysctl --system
sudo systemctl daemon-reexec

# Memory accounting for containers (docker stats, memory limits); takes effect after a reboot
sudo cp /boot/firmware/cmdline.txt /boot/firmware/cmdline.txt.bak
sudo sed -i '1 s/$/ cgroup_enable=memory cgroup_memory=1/' /boot/firmware/cmdline.txt
sudo reboot
```

After a freeze and a restart, `journalctl -b -1 -e` shows the end of the previous boot, and `monitoring/snapshot-<date>.log` shows the last five-minute snapshots.

## Run

```bash
cp .env.example .env
docker compose up -d --build
```

Update the scheduler with `docker compose build --pull && docker compose up -d`.

## Security notes

- The Docker socket is mounted, so anyone who can open the dashboard can control Docker on the host. Keep the port off the LAN (the default bind does this) and put authentication in front of it.
- Jobs run inside the container, not on the host.
