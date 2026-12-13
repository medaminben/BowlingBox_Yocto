---
title: Troubleshooting
order: 7
summary: Every problem met so far while building and running the image, with the cause and the fix.
---

## Building {#building}

- `Nothing RPROVIDES 'libusbgx-config'`: a recipe from meta-tegra's USB device mode is in `IMAGE_INSTALL`. It needs meta-openembedded, which this project does not use. Use `usb-gadget-net` instead.
- `found a virtual manifest` while building the game: the buildkit `[patch]` points at the root of the buildkit-rust workspace. `buildkit_rust_app_fix_patch` in `buildkit-rust-app.bbclass` fixes the path; check that it still runs.
- Cargo builds into the game's own `build/target`: the game's `.cargo/config.toml` wins over the cargo class. The recipe exports `CARGO_TARGET_DIR`.
- A changed setting in `local.conf` has no effect on the next image: BitBake parsed the old file. Run the build again, and check the value with `bitbake -e`.
- `installed vs shipped` QA error for `psplash-systemd.service`: a unit removed from `SYSTEMD_SERVICE` must also be deleted in `do_install`.
- The disk fills up: `build/qemu/tmp` can go once the Nano build is the only one in use.

## Writing the card {#card}

- `cmp` reports a difference: the card or the reader is faulty. Try another reader; if the difference stays, replace the card. A card can fail this way while the write itself reports no error.

### A file instead of the card {#dev-file}

`dd` reports more than 1 GB/s and stops with "no space left on device": `/dev/sda` is a regular file, not the card, and `ls -l /dev/sda` starts with `-`. An earlier write created it while the reader had no card. Run `sudo rm /dev/sda`, unplug the reader, plug it in again, and check that `ls -l /dev/sda` starts with `b`.

## Booting {#booting}

<p align="center">
  <img src="../../../images/diagrams/manual-troubleshooting-boot.svg" alt="Decision tree for boot problems, from HDMI signal to the game on screen">
  <br>
  <sub><a href="../../../diagrams/manual-troubleshooting-boot.mmd">source</a></sub>
</p>

- No HDMI signal: the QSPI bootloader does not match L4T R32.7.6. Flash it once ([Flashing](flashing.md#qspi)).
- Black screen, the game never appears, `systemctl show kiosk -p NRestarts` grows: the game exits at start. `journalctl -u kiosk -b` shows why. Seen so far:
  - `libX11-xcb.so.1: cannot open shared object file`: a library winit loads at runtime is missing; add it to `RDEPENDS:${PN}:append` in the app's recipe, or to the class if every app needs it.
  - `RequestAdapterError(NotFound { active_backends: GL, ... })`: the game tries OpenGL on NVIDIA. `/etc/default/kiosk` must have `WGPU_BACKEND=vulkan`.
  - `panicked at ... cpal ... the default host should always be available`: a game older than `b2a426c` with a broken `/etc/asound.conf`. Fix the file or update the game.
- The splash flashes by too fast to see: `splash-hold.service` is not enabled, or `SPLASH_HOLD_SECONDS` is 0.
- Kernel messages over the splash: `quiet` is missing from `/boot/extlinux/extlinux.conf`.

## Running {#running}

- The board resets when the game starts, on PC USB power: the supply voltage drops, as in [Power](#power) below. Stop the kiosk before copying files, and use a proper supply.
- After Ctrl+Alt+F2 the screen returns to the game after about 30 s: the kiosk takes vt1 back. To work on a console, log in fast and run `systemctl stop kiosk`, or use SSH.
- The power dialog does not react to the mouse: X hides the pointer (`-nocursor`). Use S, R or Esc.

### Power {#power}

The ball hangs and the pins fall in slow motion during fast rolls, and `dmesg` shows `soctherm: OC ALARM`: the supply voltage drops and the board throttles. Use a 5 V 4 A barrel-jack supply with the J48 jumper. A stronger micro-USB charger helps but may not be enough.

## Sound {#sound}

<p align="center">
  <img src="../../../images/diagrams/manual-troubleshooting-sound.svg" alt="Decision tree for sound problems from the kiosk log">
  <br>
  <sub><a href="../../../diagrams/manual-troubleshooting-sound.mmd">source</a></sub>
</p>

- No sound, and the log has `sound disabled: The requested audio device is not available`: ALSA's default device does not exist. `/etc/asound.conf` must route `default` to `hw:tegrahda,3`.
- No sound, and the log has `sound disabled: Alsa: ALSA is not available: ... snd_config_update`: `/etc/asound.conf` has an error. `speaker-test -D default -c 2 -t sine -l 1` prints ALSA's message with the line number. A device named `hdmi` clashes with ALSA's own; use another name.
- Constant crackling or static: the stream runs out of data. `hw_params` shows a small `buffer_size` (512). Use the dmix configuration with `buffer_size 4096`.
- Static or rumble only in the outdoor theme: an outdoor ambience from before game commit `44174dd`.
- No sound and no error: check the screen's own volume, and that the game is not muted (the bottom line shows `sound muted`; press M).
