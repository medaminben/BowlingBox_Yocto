---
title: Building
order: 2
summary: The build container, the QEMU image, the Jetson Nano image, and updating the game.
---

![The qemu and Nano build trees sharing the downloads and sstate cache](../../../images/diagrams/manual-building-trees.svg)
<sub>[source](../../../diagrams/manual-building-trees.mmd)</sub>

Both build directories share downloads and compiled native tools.

## The build container {#container}

All builds run in the `crops/poky:ubuntu-22.04` container. On the PC, in the project folder:

```
scripts/run-docker.sh
```

The folder is mounted at the same path inside the container. Inside it, `scripts/setup.sh` clones the
layers into `layers/` on its first run and prepares a build directory.

## QEMU image {#qemu}

```
source scripts/setup.sh
bitbake bowlingbox-image
runqemu qemuarm64 slirp publicvnc
```

Watch the screen with a VNC viewer on `localhost:5900`. QEMU draws in software: the game's first
full-screen frame takes about 3 minutes.

A fresh `local.conf` starts the `glxgears` demo. To run the game, comment the three `glxgears`
lines in `build/qemu/conf/local.conf` and uncomment the three `bowlingbox` lines. See
[Which app the kiosk runs](configuration.md#kiosk).

The first build also compiles Rust and LLVM: about 3 h 40 min on a 4-thread limit.

## Jetson Nano image {#nano}

In a fresh container shell:

```
MACHINE=jetson-nano-devkit BUILD_DIR=build/nano source scripts/setup.sh
bitbake bowlingbox-image
```

The first run also clones meta-tegra. `scripts/build-nano.sh` does the same, switches the kiosk to
the game and appends the PC limits (4 BitBake threads, `-j 4`, `rm_work`) on its first run:

```
docker run --rm -v "$PWD":"$PWD" crops/poky:ubuntu-22.04 --workdir="$PWD" bash scripts/build-nano.sh
```

Both builds share `build/downloads` and `build/sstate-cache`, so the second one reuses Rust and
LLVM.

The result is
`build/nano/tmp/deploy/images/jetson-nano-devkit/bowlingbox-image-jetson-nano-devkit.tegraflash.tar.gz`
(about 110 MB). It holds the root filesystem, the bootloaders and NVIDIA's flash scripts.
[Flashing](flashing.md) turns it into a card image.

## A newer game commit {#game}

1. Set `SRCREV_bowlingbox` in `meta-bowlingbox/recipes-apps/bowlingbox/bowlingbox_git.bb` to the
   full commit hash on branch `feat/kiosk-yocto`. The commit must be pushed: BitBake fetches it
   from GitHub.
2. If `Cargo.lock` changed, regenerate the crate list on the PC (Python 3.11 or newer):
   ```
   python3 scripts/update-crates.py <game checkout>/Cargo.lock bowlingbox \
       > meta-bowlingbox/recipes-apps/bowlingbox/bowlingbox-crates.inc
   ```
3. Build only the game with `scripts/build-game.sh`, then copy it to a running board
   ([Development](development.md#deploy)), or build the whole image and write a card.

## Checking the result {#check}

- `scripts/check-config.sh` prints the final `DISTRO_FEATURES`, kiosk environment and runtime
  dependencies of both builds.
- `bitbake -e kiosk-session | grep ^KIOSK_` shows the final kiosk variables.
- The image manifest,
  `build/nano/tmp/deploy/images/jetson-nano-devkit/bowlingbox-image-jetson-nano-devkit.manifest`,
  lists every package with its version.
- `debugfs -R "cat <path>" <image>.ext4` reads a file from the built root filesystem without
  mounting it.
