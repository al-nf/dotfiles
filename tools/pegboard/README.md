# Nanoleaf Pegboard theme synchronization

The `37fa:8201` pegboard (serial `V25370GD0007N`, USB revision `1.0b`)
retained a dim red frame for the full 30-second no-write test on 2026-12-05,
and was still red after the probe released the interface. This differs from
reports of firmware that returns to its built-in animation when streaming stops.
Longer retention and suspend behavior have not yet been verified.

`pegboard-theme` therefore applies colors once and exits. It sends intermediate
frames only during a theme transition, with no lighting daemon or periodic USB
refresh. It uses the system libusb through Python's standard-library `ctypes`.

## Configuration and behavior

`modules/theme.nix` defines `pegboardLighting` independently of the keyboard:

- `mode`: `gradient` interpolates the two accents vertically; `solid` uses the
  first accent.
- `layout`: `perimeter` folds the gradient around the LED sequence: the first
  and last zones are at the bottom, and the middle zones are at the top. Both
  sides receive the same hue at each height. `strip` preserves linear index
  order for diagnostics. The perimeter mapping was verified visually with
  isolated zone groups and a red-bottom/blue-top gradient on 2026-12-05.
- `brightness`: software brightness multiplier, initially `0.5`.
- `whitePoint`: RGB channel correction, initially `#ffffff` (uncalibrated).
- `powerBudget`: maximum average channel value across a frame, initially 110.
  Frames above that limit are uniformly dimmed, preserving hue.

Each theme uses `pegboardColors` if defined, otherwise its hardware-tuned
`keyboardColors`, falling back to normal desktop `colors`. The overrides accept
two `#rrggbb` accents. This keeps red themes saturated rather than pale pink. `rgbTransitionDuration` also controls
pegboard transitions (0–2 seconds, initially 0.4).

`desktop-theme set`, `next`, `previous`, and `restore` update the pegboard alongside
the desktop, keyboard, and mouse. An absent pegboard is harmless. USB errors are
reported without preventing the other theme updates.

The helper queries the zone count and native power state, writes GRB color data,
and checks each response's TLV framing and success code. It leaves native
brightness and power settings unchanged. A physically switched-off pegboard is
left off; run `pegboard-theme restore` after turning it back on if necessary.

Successful frames are cached under `$XDG_STATE_HOME/desktop-theme/pegboard-frame.json`
(default `~/.local/state/desktop-theme/`). Later transitions fade from that frame.
A reconnect, reboot, or failed transition invalidates the starting frame; the
helper then applies the target directly because the actual LED colors cannot be
read back. The shared theme lock prevents hotplug restore from racing with a
theme switch; the internal `--theme-lock-held` flag is for the parent switcher.

## Permissions and restore

The NixOS module installs `70-petra-pegboard.rules`, scoped to this vendor/product,
with `uaccess` before systemd's seat ACL rule. It also requests the user
`pegboard-theme.service` when the USB device becomes available. The Home Manager
service runs once at graphical login and on reconnect, restoring the saved theme
without starting Wayle or changing the wallpaper. It remains inactive afterward.

Activate the NixOS configuration (including its Home Manager configuration), then
reconnect the pegboard so the new ACL and device activation hook are applied.

```sh
nrsw
pegboard-theme status
pegboard-theme restore
```

The user's sudo password is needed for NixOS activation. A Home Manager switch
alone cannot install the system USB rule. With this repository’s
`home-manager.useUserPackages = true`, NixOS also owns the commands in
`/etc/profiles/per-user/afung/bin`, which precede the standalone Home Manager
profile in PATH. Use `nrsw` for updates to these commands; `hmsw` alone can update
the user services while leaving the default command names on older versions.

## Verification

```sh
python3 tools/pegboard/test_pegboard.py
ruff check modules/programs/pegboard-theme.py tools/pegboard
nixfmt --check modules/theme.nix modules/programs/desktop-theme.nix nixos/default.nix
git diff --check
```

After activation, verify two different themes, rapid cycling, physical power-off,
unplug/replug, login, suspend/resume, and longer idle retention. The red-frame
retention test has been performed. The corrected vertical red/blue gradient
has been visually validated; final theme colors remain subject to calibration.

`probe.py` reproduces the original test. It queries model, firmware, zone count,
power, and brightness; sends five dim red frames while reading acknowledgements;
then stops writing for 30 seconds. It reads unsolicited reports during the hold
and releases/re-attaches the HID interface on exit. Pass `--library` with the
absolute path to `libusb-1.0.so`; use sudo only before the udev rule is installed.
The probe changes the displayed color but does not modify firmware or scenes.

## Research

- [Nanoleaf's USB protocol](https://nanoleaf.atlassian.net/wiki/spaces/nlapid/pages/2615574530/Nanoleaf+USB+Lightstrip+Communication+Protocol)
  covers both the pegboard and PC lightstrip, including the offline retention
  behavior, queries, frame writes, and unsolicited button events.
- [Ivan's Linux investigation](https://crescentro.se/posts/writing-drivers/)
  established GRB ordering, the need to drain acknowledgements, and firmware/power
  quirks. Its retention behavior differs from the locally observed result.
- [mirairoad/nanoleaf-pegboard-linux](https://github.com/mirairoad/nanoleaf-pegboard-linux)
  was inspected at `61563bca18af8575d89d94daa4b20103c6090e73`. Its streaming
  architecture was not adopted after the retention test; no upstream package or
  installer is required.
- [systemd device activation](https://www.freedesktop.org/software/systemd/man/latest/systemd.device.html)
  documents `SYSTEMD_USER_WANTS` and the required `systemd` udev tag.
