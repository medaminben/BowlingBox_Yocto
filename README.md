# BowlingBox Yocto

<p align="center">
  <img src="docs/images/bowlingbox-banner.png" alt="BowlingBox: a dedicated bowling game unit, powered by NVIDIA Jetson Nano and Yocto" width="720">
</p>

<p align="center">
  <a href="#quick-start">Quick start</a> ·
  <a href="#documentation">Docs</a>
</p>

A minimal Linux, built with Yocto Kirkstone, that boots a Jetson Nano Developer Kit straight into
the Bowlingbox game. Power on, a splash with a progress bar for 5 seconds, then the game
fullscreen. There is no login or desktop, and no Ubuntu on the device. Ubuntu 22.04 runs only
inside the Docker container on your PC, as the build machine.

The same layer builds a `qemuarm64` image, to test the boot chain without the board.

![How a PC in a Docker container builds the SD card image that the Jetson Nano boots](docs/images/diagrams/readme-overview.svg)
<sub>[source](docs/diagrams/readme-overview.mmd)</sub>

## Status

Runs on a Jetson Nano B01:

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

Inside the container, the Jetson Nano image:

```
MACHINE=jetson-nano-devkit BUILD_DIR=build/nano source scripts/setup.sh
bitbake bowlingbox-image          # the first build takes hours
```

In `build/nano/conf/local.conf`, switch the kiosk from the `glxgears` demo to the game first:
comment the three `glxgears` lines and uncomment the three `bowlingbox` lines.
`scripts/build-nano.sh` does this for you.

Then flash the bootloader once, make the SD card image, and write it:
[Flashing](docs/manual/content/en/flashing.md).

The QEMU image instead:

```
source scripts/setup.sh
bitbake bowlingbox-image
runqemu qemuarm64 slirp publicvnc     # screen: VNC viewer on localhost:5900
```

## Development

After cloning, turn on the pre-commit check that keeps board IDs, private paths and dates out of
commits:

```
git config core.hooksPath scripts/hooks
```

## Layout

```
scripts/                  run-docker.sh: opens a shell in the build container (crops/poky:ubuntu-22.04)
                          setup.sh: clones poky, meta-lts-mixins (and meta-tegra for the Nano),
                            creates build/qemu/ or build/nano/, adds the layers
                          build-nano.sh, build-game.sh, make-sdcard-image.sh, run-qemu.sh, ...
                          and update-crates.py (the game's crate list from its Cargo.lock)
conf-templates/           settings appended to build/<qemu|nano>/conf/local.conf
meta-bowlingbox/          the layer
  recipes-core/images/            the image
  recipes-graphics/kiosk-session/ systemd service: X + one app; the Nano's sound config
  recipes-apps/bowlingbox/        the game, built from source with Rust 1.92
  recipes-core/psplash/           the boot splash and its timed hold
  recipes-connectivity/usb-gadget-net/  development: network over the USB cable
  recipes-graphics/libxkbcommon/  makes the keyboard library's packages installable
docs/                     architecture, manual
```

## What's in the image

`packagegroup-core-boot` (kernel, systemd, shell), X server, `xinit`, the game and its kiosk
service. On the Nano: NVIDIA's X and Vulkan drivers, psplash, and an ALSA configuration for HDMI.
Development images add a USB network adapter, the dropbear SSH server and `alsa-utils`, and let
root log in with no password; remove these before a final image
([Configuration](docs/manual/content/en/configuration.md#dev)).

## Documentation

| Doc | Topic |
|---|---|
| [Architecture](docs/ARCHITECTURE.md) | Layers, image contents, boot chain, sound path, development network |
| [Manual](docs/manual/content/en/index.md) | Building, flashing, configuration, development, troubleshooting |
| [Changelog](CHANGELOG.md) | What the image contains |
| [Docs index](docs/README.md) | Every document, by audience |

The early commits rebuild the project's milestones for reading; only the latest tree has been built.

## License

MIT, see [LICENSE](LICENSE). The game has its own license (MIT) in its repository.
