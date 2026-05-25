#!/bin/bash
# vivoglow installer — must be run with sudo.
# Detects the invoking user via $SUDO_USER, substitutes templates, installs
# the systemd service + drop-in, adds the /etc/hosts entry, and starts everything.

set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Run with sudo: sudo bash install.sh" >&2
  exit 1
fi

TARGET_USER="${SUDO_USER:-}"
if [[ -z "$TARGET_USER" || "$TARGET_USER" == "root" ]]; then
  echo "Cannot determine target user. Invoke with: sudo bash install.sh" >&2
  exit 1
fi
TARGET_HOME=$(getent passwd "$TARGET_USER" | cut -d: -f6)
TARGET_GROUP=$(id -gn "$TARGET_USER")

if [[ -z "$TARGET_HOME" || ! -d "$TARGET_HOME" ]]; then
  echo "Could not resolve home directory for $TARGET_USER" >&2
  exit 1
fi

cd "$(dirname "$0")"

echo "==> Installing vivoglow for user: $TARGET_USER (home: $TARGET_HOME)"

if ! command -v vrgb >/dev/null 2>&1; then
  cat >&2 <<EOF

ERROR: The 'vrgb' CLI is required but was not found.

Install vivobook-rgb from the AUR first:
    yay -S vivobook-rgb
(or paru, makepkg, etc.)

Then re-run this installer.
EOF
  exit 1
fi

echo "==> Installing /usr/local/bin/vrgb-web"
install -m 0755 vrgb-web /usr/local/bin/vrgb-web

echo "==> Installing /etc/systemd/system/vrgb-web.service"
sed -e "s|@USER@|$TARGET_USER|g" \
    -e "s|@GROUP@|$TARGET_GROUP|g" \
    -e "s|@HOME@|$TARGET_HOME|g" \
    systemd/vrgb-web.service.in > /tmp/vivoglow-vrgb-web.service
install -m 0644 /tmp/vivoglow-vrgb-web.service /etc/systemd/system/vrgb-web.service
rm -f /tmp/vivoglow-vrgb-web.service

echo "==> Installing /etc/systemd/system/vrgb-default.service.d/override.conf"
install -d -m 0755 /etc/systemd/system/vrgb-default.service.d
sed -e "s|@HOME@|$TARGET_HOME|g" \
    systemd/vrgb-default-override.conf.in > /tmp/vivoglow-override.conf
install -m 0644 /tmp/vivoglow-override.conf /etc/systemd/system/vrgb-default.service.d/override.conf
rm -f /tmp/vivoglow-override.conf

echo "==> Adding keyboard.lan to /etc/hosts (if missing)"
if ! grep -qE '^[^#]*\bkeyboard\.lan\b' /etc/hosts; then
  printf '127.0.0.1\tkeyboard.lan\n' >> /etc/hosts
else
  echo "    already present, skipping"
fi

echo "==> Seeding $TARGET_HOME/.config/vrgb/color (if missing)"
sudo -u "$TARGET_USER" mkdir -p "$TARGET_HOME/.config/vrgb"
if [[ ! -f "$TARGET_HOME/.config/vrgb/color" ]]; then
  sudo -u "$TARGET_USER" sh -c "echo 00ffff > '$TARGET_HOME/.config/vrgb/color'"
fi

echo "==> Reloading systemd"
systemctl daemon-reload

echo "==> Enabling and starting vrgb-web.service"
systemctl enable --now vrgb-web.service

if systemctl list-unit-files vrgb-default.service >/dev/null 2>&1; then
  echo "==> Restarting vrgb-default.service to pick up drop-in"
  systemctl restart vrgb-default.service || true
fi

echo
echo "Done. Open http://keyboard.lan in your browser."
echo
echo "Optional next steps:"
echo "  - Register as an Omarchy webapp:"
echo "      omarchy-webapp-install \"Keyboard Color\" \"http://keyboard.lan\" <icon>"
echo "  - Add a Hyprland float rule (see README)."
