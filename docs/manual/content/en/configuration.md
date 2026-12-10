---
title: Configuration
order: 4
summary: Every setting in local.conf, and the files the image puts on the board.
---

## Where the settings live {#where}

`scripts/setup.sh` appends [`conf-templates/local.conf.append`](../../../../conf-templates/local.conf.append)
to `build/<qemu|nano>/conf/local.conf` once, when it creates the build directory. Change
settings in that `local.conf`; change the template so new build directories get them too.

![How the local.conf template feeds recipes and the files they install](../../../images/diagrams/manual-configuration-flow.svg)
<sub>[source](../../../diagrams/manual-configuration-flow.mmd)</sub>

## Which app the kiosk runs {#kiosk}

| Setting | Default | Meaning |
|---|---|---|
| `KIOSK_PACKAGES` | `bowlingbox` | Packages that provide the app |
| `KIOSK_APP` | `/usr/bin/bowlingbox` | The program X starts |
| `KIOSK_ARGS` | `--kiosk` | Its arguments, split on spaces |
| `KIOSK_ENV` | empty, plus per-machine values | Extra environment, one `VAR=value` per word |

A fresh `local.conf` sets the `glxgears` demo (`mesa-demos`, `/usr/bin/glxgears`, no arguments)
to test the boot chain first. Comment those three lines and uncomment the `bowlingbox` ones to
run the game.

`KIOSK_ENV` gets these per machine:

| Machine | Added |
|---|---|
| `qemuall` | `WGPU_BACKEND=gl BOWLINGBOX_RENDER=basic WGPU_VALIDATION_INDIRECT_CALL=0` |
| `tegra` | `WGPU_BACKEND=vulkan` |

## Boot {#boot}

| Setting | Value | Meaning |
|---|---|---|
| `SPLASH_HOLD_SECONDS` | `5` | How long the splash stays up before the game starts (psplash bbappend) |
| `UBOOT_EXTLINUX_KERNEL_ARGS:append:tegra` | `" quiet"` | Kernel arguments in `extlinux.conf` on the card |

Do not put kernel arguments in `KERNEL_ARGS` on the Nano: meta-tegra writes it into the device
tree in QSPI, which needs a recovery-mode flash.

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
| `QB_MEM` | `-m 1024` | RAM for QEMU; the default 256 MB leaves the game about 12 MB |
| `PACKAGECONFIG:append:pn-mesa` | `" gallium-llvm"` (commented out) | llvmpipe instead of softpipe: faster drawing, longer build |

## Files on the board {#files}

| File | From | Content |
|---|---|---|
| `/etc/default/kiosk` | `kiosk-session` | `KIOSK_APP`, `KIOSK_ARGS` and the `KIOSK_ENV` lines |
| `/etc/asound.conf` | `kiosk-session` (Nano) | ALSA default: dmix on `hw:tegrahda,3`, buffer 4096 frames |
| `/lib/systemd/system/kiosk.service` | `kiosk-session` | Starts `kiosk-start`; `Restart=always` |
| `/usr/bin/kiosk-start` | `kiosk-session` | Runs `xinit` with the app |
| `/lib/systemd/system/splash-hold.service`, `/usr/bin/splash-hold` | psplash bbappend | Holds the splash |
| `/etc/systemd/network/70-usb0.network` | `usb-gadget-net` | 192.168.55.1 and a DHCP server on `usb0` |
| `/usr/bin/usb-gadget-net`, `usb-gadget-net.service` | `usb-gadget-net` | Creates the USB network adapter |
| `/boot/extlinux/extlinux.conf` | meta-tegra | Kernel command line, with `quiet` |
