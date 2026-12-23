#!/usr/bin/env bash
# Appends a short host health snapshot to a daily file on the HDD, so a freeze leaves a trail. Files older than 14 days are removed.
set -u

dir="${BACKUP_DISK_DIR:-/mnt/bulk/backups}/monitoring"
mkdir -p "$dir"
file="$dir/snapshot-$(date +%F).log"

{
  echo "=== $(date '+%F %T %Z')"
  echo "load: $(cut -d' ' -f1-4 /proc/loadavg)"
  awk '/MemTotal|MemAvailable|SwapTotal|SwapFree/ {printf "%s %d MB  ", $1, $2/1024} END {print ""}' /proc/meminfo
  echo "temp: $(( $(cat /sys/class/thermal/thermal_zone0/temp 2>/dev/null || echo 0) / 1000 )) C"
  echo "pressure:"; head -n 2 /proc/pressure/cpu /proc/pressure/memory /proc/pressure/io 2>/dev/null
  df -h / | tail -n 1
  echo "top by cpu:"; top -b -n 1 | sed -n '8,14p'
  # busybox prints large sizes with an m or g suffix, so convert to KiB before sorting.
  echo "top by rss:"; ps -o pid,rss,args | awk 'NR > 1 {v = $2; if (v ~ /m$/) v *= 1024; else if (v ~ /g$/) v *= 1048576; print v, $0}' | sort -nr | head -n 6 | cut -d' ' -f2- | cut -c1-120
  # A slow or failing docker call is the signal; the timeout keeps this job from hanging with it.
  start=$(date +%s)
  if timeout 20 docker stats --no-stream --format '{{.Name}} {{.MemUsage}} {{.CPUPerc}}' 2>&1 | sort -k5 -nr | head -n 8; then :; else echo "docker stats failed or timed out"; fi
  echo "docker answered in $(( $(date +%s) - start )) s"
} >> "$file" 2>&1

find "$dir" -name 'snapshot-*.log' -mtime +14 -delete
