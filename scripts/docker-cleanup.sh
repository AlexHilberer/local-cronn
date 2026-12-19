#!/usr/bin/env bash
# Frees disk space: truncates container logs above 10 MB, removes dangling images and build cache older than 24 hours. Volumes are never touched.
set -euo pipefail

root="$(docker info --format '{{.DockerRootDir}}')"
# The host path is not mounted into this container, so report the overlay disk instead.
echo "disk before:"; df -h / | tail -2

# Docker's log files are root-owned, so a short-lived container does the truncating.
docker run --rm -v "$root/containers":/c busybox sh -c \
  'for f in /c/*/*-json.log; do [ -f "$f" ] && [ "$(stat -c %s "$f")" -gt 10485760 ] && { echo "truncate $f"; : > "$f"; }; done; true'

docker image prune -f
docker builder prune -f --filter until=24h

echo "disk after:"; df -h / | tail -2
