#!/bin/bash
# vivoglow uninstaller — removes the system service, drop-in, and /etc/hosts entry.
# Leaves user state in ~/.config/vrgb/ alone (delete it manually if you want).

set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Run with sudo: sudo bash uninstall.sh" >&2
  exit 1
fi

systemctl disable --now vrgb-web.service 2>/dev/null || true
rm -f /usr/local/bin/vrgb-web
rm -f /etc/systemd/system/vrgb-web.service
rm -rf /etc/systemd/system/vrgb-default.service.d

if grep -qE '^[^#]*\bkeyboard\.lan\b' /etc/hosts; then
  sed -i '/[[:space:]]keyboard\.lan\(\b\|$\)/d' /etc/hosts
fi

systemctl daemon-reload
systemctl restart vrgb-default.service 2>/dev/null || true

echo "vivoglow removed. User state in ~/.config/vrgb/ left intact."
echo "Remove vivobook-rgb itself with: yay -R vivobook-rgb"
