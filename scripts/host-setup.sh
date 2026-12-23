#!/usr/bin/env bash
# One-time host setup for crash diagnosis: persistent journal, hardware watchdog, container memory accounting. Run as root, then reboot.
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "run as root: sudo bash $0" >&2; exit 1; }

mkdir -p /var/log/journal /etc/systemd/journald.conf.d /etc/systemd/system.conf.d
cat > /etc/systemd/journald.conf.d/persistent.conf <<'EOF'
[Journal]
Storage=persistent
SystemMaxUse=100M
SystemKeepFree=2G
MaxRetentionSec=14day
SyncIntervalSec=1min
EOF
cat > /etc/systemd/system.conf.d/watchdog.conf <<'EOF'
[Manager]
RuntimeWatchdogSec=15
RebootWatchdogSec=2min
EOF
echo 'kernel.panic = 10' > /etc/sysctl.d/90-panic.conf

cmdline=/boot/firmware/cmdline.txt
if ! grep -q 'cgroup_enable=memory' "$cmdline"; then
  cp "$cmdline" "$cmdline.bak"
  sed -i '1 s/$/ cgroup_enable=memory cgroup_memory=1/' "$cmdline"
fi

sysctl --system > /dev/null
systemctl restart systemd-journald
systemctl daemon-reexec

echo "cmdline:  $(cat "$cmdline")"
echo "journal:  $(ls /var/log/journal)"
echo "watchdog: $(systemctl show -p RuntimeWatchdogUSec)"
echo "Done. Reboot now: sudo reboot"
