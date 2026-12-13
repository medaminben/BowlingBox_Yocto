---
title: Configuration
order: 4
summary: Every setting in local.conf, and the files the image puts on the board.
---

## Where the settings live {#where}

`scripts/setup.sh` writes two things into `build/<qemu|nano>/conf/local.conf` once, when it creates the build directory: a `require conf/app.conf` line for the app layer, then [`conf-templates/local.conf.append`](../../../../conf-templates/local.conf.append). Change settings in that `local.conf`; change the template so new build directories get them too. App settings belong in the app layer's `conf/app.conf`.

<p align="center">
  <img src="../../../images/diagrams/manual-configuration-flow.svg" alt="How the local.conf template feeds recipes and the files they install">
  <br>
  <sub><a href="../../../diagrams/manual-configuration-flow.mmd">source</a></sub>
</p>

## Which app the kiosk runs {#kiosk}

The app layer's `conf/app.conf` sets these; `setup.sh` picks the layer from `KIOSK_APP_LAYER` ([Selecting the app](add-an-app.md#select)). A setting below the `require` line in `local.conf` overrides the app's.

| Setting | Board default | BowlingBox | Meaning |
|---|---|---|---|
| `KIOSK_NAME` | `kiosk` | `bowlingbox` | First line of `/etc/default/kiosk`; names the SD card image and the USB adapter's product |
| `KIOSK_PACKAGES` | empty | `bowlingbox` | Packages that provide the app |
| `KIOSK_APP` | empty | `/usr/bin/bowlingbox` | The program X starts; when empty, `kiosk-start` exits with an error |
| `KIOSK_ARGS` | empty | `--kiosk` | Its arguments, split on spaces |
| `KIOSK_ENV` | per-machine values | adds `BOWLINGBOX_RENDER=basic` in QEMU | Extra environment, one `VAR=value` per word |
| `KIOSK_SPLASH` | `splash-default.png` | `splash.png` | The boot splash picture |

To test the boot chain without the app, `local.conf` has three commented lines for the `glxgears` demo (`mesa-demos`, `/usr/bin/glxgears`, no arguments). Uncomment them.

`KIOSK_ENV` gets these per machine:

| Machine | Added |
|---|---|
| `qemuall` | `WGPU_BACKEND=gl WGPU_VALIDATION_INDIRECT_CALL=0`, and `BOWLINGBOX_RENDER=basic` from BowlingBox's `app.conf` |
| `tegra` | `WGPU_BACKEND=vulkan` |

## Boot {#boot}

| Setting | Value | Meaning |
|---|---|---|
| `SPLASH_HOLD_SECONDS` | `5` | How long the splash stays up before the app starts (psplash bbappend) |
| `UBOOT_EXTLINUX_KERNEL_ARGS:append:tegra` | `" quiet"` | Kernel arguments in `extlinux.conf` on the card |

Do not put kernel arguments in `KERNEL_ARGS` on the Nano: meta-tegra writes it into the device tree in QSPI, which needs a recovery-mode flash.

## Features {#features}

| Setting | Value |
|---|---|
| `INIT_MANAGER` | `systemd` |
| `DISTRO_FEATURES:append` | `x11 opengl` |
| `DISTRO_FEATURES:remove` | `wayland ptest pulseaudio bluetooth nfc 3g pcmcia` |
| `DISTRO_FEATURES:remove:qemuall` | `vulkan` |
| `DL_DIR`, `SSTATE_DIR` | `build/downloads`, `build/sstate-cache`, shared by both builds |

## Development settings {#dev}

Remove both before making a final image.

| Setting | Effect |
|---|---|
| `EXTRA_IMAGE_FEATURES ?= "debug-tweaks"` | Root logs in with no password, on the console and over SSH |
| `IMAGE_INSTALL:append:tegra = " usb-gadget-net dropbear alsa-utils"` | USB network adapter, SSH server, `aplay` and `speaker-test` |

## QEMU only {#qemu}

| Setting | Value | Meaning |
|---|---|---|
| `QB_MEM` | `-m 1024` | RAM for QEMU; the default 256 MB left BowlingBox about 12 MB |
| `PACKAGECONFIG:append:pn-mesa` | `" gallium-llvm"` (commented out) | llvmpipe instead of softpipe: faster drawing, longer build |

## Files on the board {#files}

| File | From | Content |
|---|---|---|
| `/etc/default/kiosk` | `kiosk-session` | `KIOSK_NAME`, `KIOSK_APP`, `KIOSK_ARGS` and the `KIOSK_ENV` lines |
| `/etc/asound.conf` | `kiosk-session` (Nano) | ALSA default: dmix on `hw:tegrahda,3`, buffer 4096 frames |
| `/lib/systemd/system/kiosk.service` | `kiosk-session` | Starts `kiosk-start`; `Restart=always` |
| `/usr/bin/kiosk-start` | `kiosk-session` | Runs `xinit` with the app |
| `/lib/systemd/system/splash-hold.service`, `/usr/bin/splash-hold` | psplash bbappend | Holds the splash |
| `/etc/systemd/network/70-usb0.network` | `usb-gadget-net` | 192.168.55.1 and a DHCP server on `usb0` |
| `/usr/bin/usb-gadget-net`, `usb-gadget-net.service` | `usb-gadget-net` | Creates the USB network adapter, product name `KIOSK_NAME` |
| `/boot/extlinux/extlinux.conf` | meta-tegra | Kernel command line, with `quiet` |
