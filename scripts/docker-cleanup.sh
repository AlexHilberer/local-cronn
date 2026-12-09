#!/usr/bin/env bash
# Frees disk space: truncates container logs above 10 MB, removes dangling images and build cache older than 24 hours. Volumes are never touched.
set -euo pipefail

echo "disk before:"; df -h / | tail -1

# Docker's log files are root-owned, so a short-lived container does the truncating.
docker run --rm -v /var/lib/docker/containers:/c busybox sh -c \
  'for f in /c/*/*-json.log; do [ -f "$f" ] && [ "$(stat -c %s "$f")" -gt 10485760 ] && { echo "truncate $f"; : > "$f"; }; done; true'

docker image prune -f
docker builder prune -f --filter until=24h

echo "disk after:"; df -h / | tail -1
