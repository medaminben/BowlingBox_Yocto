# BowlingBox Yocto

<p align="center">
  <img src="docs/images/bowlingbox-banner.png" alt="BowlingBox: a dedicated bowling game unit, powered by NVIDIA Jetson Nano and Yocto" width="720">
</p>

<p align="center">
  <a href="https://github.com/medaminben/BowlingBox_Yocto/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/medaminben/BowlingBox_Yocto/actions/workflows/ci.yml/badge.svg?branch=main"></a>
  <img alt="Yocto Kirkstone" src="https://img.shields.io/badge/Yocto-Kirkstone-0B6EB6">
  <img alt="board: Jetson Nano" src="https://img.shields.io/badge/board-Jetson%20Nano-76B900">
  <img alt="build host: Docker, Ubuntu 22.04" src="https://img.shields.io/badge/build%20host-Docker%20%7C%20Ubuntu%2022.04-2496ED">
  <a href="LICENSE"><img alt="license: MIT" src="https://img.shields.io/github/license/medaminben/BowlingBox_Yocto"></a>
</p>

<p align="center">
  <a href="#quick-start">Quick start</a> ·
  <a href="#documentation">Docs</a>
</p>

A minimal Linux, built with Yocto Kirkstone, that boots a Jetson Nano Developer Kit straight into
one fullscreen app. Power on, a splash with a progress bar for 5 seconds, then the app. There is
no login or desktop, and no Ubuntu on the device. Ubuntu 22.04 runs only inside the Docker
container on your PC, as the build machine.

The repo is a base for such kiosks. `meta-jetson-kiosk` holds the board: image, kiosk session,
splash, sound, development access. Each app is one more layer with a `conf/app.conf`. The first
app is the Bowlingbox game, in `meta-bowlingbox`; `scripts/new-app.sh` writes the layer for
another Rust app made with buildkit-rust ([Adding an app](docs/manual/content/en/add-an-app.md)).

The same layers build a `qemuarm64` image, to test the boot chain without the board.

![How a PC in a Docker container builds the SD card image that the Jetson Nano boots](docs/images/diagrams/readme-overview.svg)
<sub>[source](docs/diagrams/readme-overview.mmd)</sub>

## Status

Runs on a Jetson Nano B01, with BowlingBox:

- The game draws with Vulkan on the Nano's GPU, with sound over HDMI.
- Esc in the game asks to shut down or restart the board.
- Development images take updates over the micro-USB cable by SSH, without a new card.

Open: a final image without development access, a read-only root filesystem, a boot time
measurement, and a 5 V 4 A barrel-jack supply for the board. The commit log tells how each part
came about.

## Quick start

On your PC (Linux, or WSL2 on Windows), in this folder:

```
scripts/run-docker.sh
```

Inside the container, the Jetson Nano image with BowlingBox:

```
MACHINE=jetson-nano-devkit BUILD_DIR=build/nano source scripts/setup.sh
bitbake kiosk-image               # the first build takes hours
```

`scripts/build-nano.sh` does the same and adds limits for a 16 GB PC.

`KIOSK_APP_LAYER` picks the app when a build directory is first set up; it defaults to
`meta-bowlingbox`. For another app, start from a `build/nano` that is not set up yet:

```
KIOSK_APP_LAYER=meta-<name> scripts/build-nano.sh
```

On a `build/nano` set up for another app, `setup.sh` stops with an error
([Limits and gotchas](docs/manual/content/en/add-an-app.md#limits)).

Then flash the bootloader once, make the SD card image, and write it:
[Flashing](docs/manual/content/en/flashing.md).

The QEMU image instead:

```
source scripts/setup.sh
bitbake kiosk-image
runqemu qemuarm64 slirp publicvnc     # screen: VNC viewer on localhost:5900
```

## Development

After cloning, turn on the pre-commit check that keeps board IDs, private paths and dates out of
commits:

```
git config core.hooksPath scripts/hooks
```

`scripts/check-no-ids.sh --all` runs the same check over every tracked file.

## Layout

```
scripts/                  run-docker.sh: opens a shell in the build container (crops/poky:ubuntu-22.04)
                          setup.sh: clones poky, meta-lts-mixins (and meta-tegra for the Nano),
                            creates build/qemu/ or build/nano/, adds the layers
                          new-app.sh: writes meta-<name>/ for a buildkit-rust app
                          build-nano.sh, build-game.sh, make-sdcard-image.sh, run-qemu.sh, ...
                          update-crates.py: an app's crate list from its Cargo.lock
                          check-no-ids.sh and hooks/: the pre-commit check
conf-templates/           settings appended to build/<qemu|nano>/conf/local.conf
meta-jetson-kiosk/        the board layer, shared by every app
  recipes-core/images/            kiosk-image
  recipes-graphics/kiosk-session/ systemd service: X + one app; the Nano's sound config
  recipes-core/psplash/           the boot splash and its timed hold
  recipes-connectivity/usb-gadget-net/  development: network over the USB cable
  recipes-graphics/libxkbcommon/  makes the keyboard library's packages installable
  classes/buildkit-rust-app.bbclass     builds a buildkit-rust app with Rust 1.92
meta-bowlingbox/          the first app layer
  conf/app.conf                   which app the kiosk runs, its arguments and splash
  recipes-apps/bowlingbox/        the game, built from source
  recipes-core/psplash/           the game's splash picture
docs/                     architecture, manual
```

## What's in the image

`packagegroup-core-boot` (kernel, systemd, shell), X server, `xinit`, the app and its kiosk
service. On the Nano: NVIDIA's X and Vulkan drivers, psplash, and an ALSA configuration for HDMI.
Development images add a USB network adapter, the dropbear SSH server and `alsa-utils`, and let
root log in with no password; remove these before a final image
([Configuration](docs/manual/content/en/configuration.md#dev)).

## Documentation

| Doc | Topic |
|---|---|
| [Architecture](docs/ARCHITECTURE.md) | Board and app layers, image contents, boot chain, sound path, development network |
| [Manual](docs/manual/content/en/index.md) | Building, flashing, configuration, development, adding an app, troubleshooting |
| [Adding an app](docs/manual/content/en/add-an-app.md) | The kiosk contract, `new-app.sh`, dependencies, limits |
| [Changelog](CHANGELOG.md) | What the image contains |
| [Docs index](docs/README.md) | Every document, by audience |

The early commits rebuild the project's milestones for reading; only the latest tree has been built.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for the checks to run and the commit rules, and
[CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md). Report security problems privately, as
[SECURITY.md](SECURITY.md) describes. The default image is a development image with root SSH
and no password: don't put it on a network you don't trust.

## License

MIT, see [LICENSE](LICENSE). Each app has its own license in its repository; the game's is MIT.
