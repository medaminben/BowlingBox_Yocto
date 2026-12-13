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
  <a href="#how-it-works">How it works</a> ·
  <a href="#quick-start">Quick start</a> ·
  <a href="#your-own-app">Your own app</a> ·
  <a href="#documentation">Documentation</a>
</p>

BowlingBox Yocto turns a Jetson Nano Developer Kit into a single-purpose device. You switch the board on, it shows a splash picture for about 5 seconds, and then one app runs fullscreen. There is no login and no desktop. The first app is the BowlingBox bowling game.

The system is a minimal Linux built with Yocto Kirkstone. You build it on your PC inside a Docker container, write it to a microSD card, and put the card in the board.

<p align="center">
  <img src="docs/images/diagrams/readme-overview.svg" alt="How a PC in a Docker container builds the SD card image that the Jetson Nano boots">
  <br>
  <sub><a href="docs/diagrams/readme-overview.mmd">source</a></sub>
</p>

## How it works

The project is split so that the board and the app can change independently:

1. **The build container.** All builds run in `crops/poky:ubuntu-22.04`. Your PC needs only Docker; Ubuntu runs in the container, never on the board.
2. **The board layer, `meta-jetson-kiosk`.** Everything that is the same for every app: the image (`kiosk-image`), the X session that starts the app, the boot splash, HDMI sound, and SSH over the USB cable for development. It never names an app.
3. **An app layer, such as `meta-bowlingbox`.** One file, `conf/app.conf`, tells the board layer which program to start, with which arguments and splash picture. A recipe builds the app from source.

The same layers also build an image for `qemuarm64`, so you can test the boot chain on the PC without a board. [Architecture](docs/ARCHITECTURE.md) explains each part.

## Status

Working on a Jetson Nano B01 with BowlingBox:

- The game draws with Vulkan on the Nano's GPU and plays sound over HDMI.
- Esc in the game opens a dialog to shut down or restart the board.
- On development images, a new app build can be copied over the micro-USB cable by SSH, without writing a new card.

Not done yet: a production image without development access, a read-only root filesystem, a measured boot time, and a test with a 5 V 4 A barrel-jack supply.

## Quick start

You need a Linux PC (or WSL2) with Docker, 16 GB of RAM and about 50 GB of free disk, plus the board, a microSD card of 16 GB or more, a card reader and a micro-USB data cable. The full list is in [What you need](docs/manual/content/en/index.md#needs).

**1. Open the build container**, in this folder on your PC:

```
scripts/run-docker.sh
```

**2. Build the Jetson Nano image** with BowlingBox, inside the container:

```
scripts/build-nano.sh             # the first build takes several hours
```

The script sets up `build/nano`, limits the build to 4 threads so it fits a 16 GB PC, and runs `bitbake kiosk-image`. [Building](docs/manual/content/en/building.md) shows the steps it runs.

**3. Write the card and boot.** Flash the board's bootloader once, turn the build output into an SD card image, and write it to the card: [Flashing](docs/manual/content/en/flashing.md).

**No board yet?** Build and boot the QEMU image instead:

```
source scripts/setup.sh
bitbake kiosk-image
runqemu qemuarm64 slirp publicvnc     # watch the screen with a VNC viewer on localhost:5900
```

## Your own app

Any Rust app made with [buildkit-rust](https://github.com/medaminben/buildkit-rust) can replace the game, if it meets the kiosk contract (Rust 1.92, eframe 0.35, X11 only, a `--kiosk` option). `scripts/new-app.sh` checks the contract and writes the app layer:

```
scripts/new-app.sh <name> <git URL>                  # on the PC: writes meta-<name>/
KIOSK_APP_LAYER=meta-<name> scripts/build-nano.sh    # in the container, on a new build/nano
```

The app is fixed when a build directory is first set up. [Adding an app](docs/manual/content/en/add-an-app.md) covers the contract, dependencies, and how to switch an existing build to another app.

## Documentation

Read in this order to go from using the device to changing it:

| Step | Doc | What you learn |
|---|---|---|
| 1 | [Manual: Welcome](docs/manual/content/en/index.md) | What you need, how the device behaves, its keys |
| 2 | [Building](docs/manual/content/en/building.md) | The container, the QEMU and Nano builds, updating the app |
| 3 | [Flashing](docs/manual/content/en/flashing.md) | Bootloader, SD card image, first boot |
| 4 | [Development](docs/manual/content/en/development.md) | SSH over USB, copying a new app build, live changes |
| 5 | [Configuration](docs/manual/content/en/configuration.md) | Every setting and the files it puts on the board |
| 6 | [Architecture](docs/ARCHITECTURE.md) | Layers, boot chain, sound path, development network |
| 7 | [Adding an app](docs/manual/content/en/add-an-app.md) | The kiosk contract, `new-app.sh`, dependencies, limits |
| — | [Troubleshooting](docs/manual/content/en/troubleshooting.md) | Every problem met so far, with cause and fix |

[docs/README.md](docs/README.md) lists the same documents by audience, and [CHANGELOG.md](CHANGELOG.md) lists what changed.

## Repository layout

```
scripts/              build, flash and check scripts; setup.sh prepares a build directory
conf-templates/       settings appended to build/<qemu|nano>/conf/local.conf
meta-jetson-kiosk/    the board layer, shared by every app
meta-bowlingbox/      the BowlingBox app layer
docs/                 architecture, manual, diagrams
layers/               poky, meta-tegra, meta-lts-mixins; cloned by setup.sh, not tracked
build/                all build output, not tracked
```

[Architecture: Layout](docs/ARCHITECTURE.md#layout) describes every recipe and script.

## Contributing

After cloning, turn on the pre-commit check that keeps board IDs, private paths and dates out of commits:

```
git config core.hooksPath scripts/hooks
```

[CONTRIBUTING.md](CONTRIBUTING.md) lists the checks CI runs and the commit rules; see also the [code of conduct](CODE_OF_CONDUCT.md). The early commits in the history rebuild the project's milestones for reading; only the latest tree has been built.

## Security

The default build is a development image: root logs in over SSH with no password. Do not connect it to a network you do not trust, and remove the development settings before a production image ([Development settings](docs/manual/content/en/configuration.md#dev)). Report security problems privately, as [SECURITY.md](SECURITY.md) describes.

## License

MIT, see [LICENSE](LICENSE). Each app has its own license in its repository; the game's is MIT.
