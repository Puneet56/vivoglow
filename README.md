# vivoglow

A small local web UI for controlling the RGB keyboard on ASUS Vivobook laptops
(M5406WA / S5406SA / M5606KA and similar — any model using the ITE5570 HID
LampArray controller, vendor `0B05` product `5570`).

- **Solid / Rainbow / Breathe / Off** effects, with a speed slider
- **Persists across reboots** — your last effect re-applies before login
- **Localhost-only** web UI at `http://keyboard.lan` (no network exposure)
- Plays nicely with Hyprland / Omarchy as a floating PWA

![vivoglow web UI in Rainbow mode](assets/screenshot.png)

## Why this exists

ASUS Vivobook keyboards use the HID **LampArray** protocol (Windows Dynamic
Lighting standard), not the WMI interface that `asusctl` uses for ROG/TUF
laptops. So `asusd` runs on Linux but never exposes the Aura DBus interface
for these models — color control simply doesn't work.

[`vivobook-rgb`](https://github.com/matcraft94/vivobook-rgb) bridges that gap
with a `vrgb` CLI that talks raw HID. **vivoglow** adds a UI on top: a small
HTTP server with a color picker, real animated effects (the firmware's
"autonomous" mode doesn't actually cycle on this 1-zone keyboard), and
boot-time persistence.

## Requirements

- Arch Linux (or derivative). Other distros should work — adjust install paths.
- An ASUS Vivobook with the ITE5570 RGB controller. Verify with:
  ```
  grep -l '0000B05.*00005570' /sys/class/hidraw/*/device/uevent
  ```
  If nothing prints, your keyboard isn't compatible.
- [`vivobook-rgb`](https://aur.archlinux.org/packages/vivobook-rgb) from the AUR
  (provides the `vrgb` CLI this project builds on):
  ```
  yay -S vivobook-rgb
  ```
  After installing, log out and back in (or reboot) so the udev rules grant
  your user access to `/dev/hidraw*`.
- `python3` (stdlib only — no extra Python deps).
- `systemd`.

## Install

```bash
git clone https://github.com/Puneet56/vivoglow.git
cd vivoglow
sudo bash install.sh
```

The installer:

1. Verifies `vrgb` is on `PATH`.
2. Copies `vrgb-web` to `/usr/local/bin/`.
3. Installs `/etc/systemd/system/vrgb-web.service` (system service running as
   your user via `CAP_NET_BIND_SERVICE` so it can bind port 80).
4. Drops in an override on `vrgb-default.service` so the boot-time color
   tracks `~/.config/vrgb/color`.
5. Adds `127.0.0.1 keyboard.lan` to `/etc/hosts`.
6. Seeds `~/.config/vrgb/color` with cyan if missing.
7. Enables & starts the service.

Open **http://keyboard.lan** when it's done.

## Usage

The web UI is self-explanatory: pick **Solid**, **Rainbow**, **Breathe**, or
**Off**, choose a color, drag the speed slider. Every change is saved
immediately and re-applied on reboot.

CLI alternative (the underlying tool):

```bash
vrgb color ff5500    # solid color
vrgb off             # turn off
vrgb info            # device info
```

## How it works

```
┌──────────────────────────────┐         ┌────────────────────┐
│  Browser at keyboard.lan     │ ──────▶ │  vrgb-web (port 80)│
│  (or PWA via omarchy webapp) │  HTTP   │  Python stdlib only│
└──────────────────────────────┘         └─────────┬──────────┘
                                                   │ ioctl
                                                   ▼
                                         ┌────────────────────┐
                                         │ /dev/hidraw* (ITE) │
                                         │  HID LampArray     │
                                         └────────────────────┘
```

- `vrgb-web` talks HID LampArray directly via `ioctl` (no subprocess per
  frame, so rainbow/breathe animate smoothly).
- State lives in `~/.config/vrgb/state.json` (effect + color + speed) and
  `~/.config/vrgb/color` (single hex line, used by the boot service).
- The boot service (`vrgb-default.service`, shipped by `vivobook-rgb`) sets
  a solid color *before login* so there's no white flash. `vrgb-web` then
  takes over for animated effects.

## API

The server exposes a tiny JSON API:

| Method | Path      | Body                                                  | Response                            |
| ------ | --------- | ----------------------------------------------------- | ----------------------------------- |
| GET    | `/`       | —                                                     | HTML UI                             |
| GET    | `/state`  | —                                                     | `{ok, effect, color, speed}`        |
| POST   | `/effect` | `{"effect":"solid","color":"00ffff","speed":1.0}`     | `{ok, effect, color, speed}`        |

Effects: `solid`, `rainbow`, `breathe`, `off`. Colors: 6 hex chars
(case-insensitive, leading `#` allowed). Speed: `0.1`–`5.0`.

```bash
curl -X POST -H 'Content-Type: application/json' \
  -d '{"effect":"rainbow","speed":2.0}' http://keyboard.lan/effect
```

## Optional: Omarchy / Hyprland integration

Register as an Omarchy webapp so it appears in walker:

```bash
omarchy-webapp-install "Keyboard Color" "http://keyboard.lan" <icon-url-or-name>
```

Float it in Hyprland by adding to `~/.config/hypr/hyprland.conf`:

```
windowrule = tag +floating-window, match:title ^Keyboard Color
windowrule = size 560 780, match:title ^Keyboard Color
```

(Matches by title because Chromium ignores `--class` in `--app=` mode on
Wayland.)

## Configuration via environment

| Variable           | Default                              | Notes                          |
| ------------------ | ------------------------------------ | ------------------------------ |
| `VRGB_WEB_HOST`    | `127.0.0.1`                          | Listen address                 |
| `VRGB_WEB_PORT`    | `80`                                 | Listen port                    |
| `VRGB_STATE_FILE`  | `$XDG_CONFIG_HOME/vrgb/state.json`   | Effect/color/speed JSON        |
| `VRGB_COLOR_FILE`  | `$XDG_CONFIG_HOME/vrgb/color`        | Single-line hex for boot       |
| `VRGB_VENDOR_ID`   | `0B05`                               | USB VID (hex) for hidraw match |
| `VRGB_PRODUCT_ID`  | `5570`                               | USB PID (hex) for hidraw match |

## Uninstall

```bash
sudo bash uninstall.sh
```

Leaves `~/.config/vrgb/` intact in case you want to keep your color choices.
Remove the AUR package separately with `yay -R vivobook-rgb`.

## Acknowledgements

- [matcraft94/vivobook-rgb](https://github.com/matcraft94/vivobook-rgb) for
  the `vrgb` HID LampArray CLI this project depends on.
- The asus-linux community for figuring out why `asusctl` doesn't cover these
  newer Vivobook models.

## License

MIT — see [LICENSE](LICENSE).
