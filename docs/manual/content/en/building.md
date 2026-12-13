---
title: Building
order: 2
summary: The build container, the QEMU image, the Jetson Nano image, and updating the app.
---

<p align="center">
  <img src="../../../images/diagrams/manual-building-trees.svg" alt="The qemu and Nano build trees sharing the downloads and sstate cache">
  <br>
  <sub><a href="../../../diagrams/manual-building-trees.mmd">source</a></sub>
</p>

Both build directories share downloads and compiled native tools.

## The build container {#container}

All builds run in the `crops/poky:ubuntu-22.04` container. On the PC, in the project folder:

```
scripts/run-docker.sh
```

The folder is mounted at the same path inside the container. Inside it, `scripts/setup.sh` clones the layers into `layers/` on its first run and prepares a build directory. Each layer is checked out at the commit pinned in `setup.sh`, the one the image was tested with. To move a layer forward, change its commit there, delete its folder under `layers/` and run `setup.sh` again.

## QEMU image {#qemu}

```
source scripts/setup.sh
bitbake kiosk-image
runqemu qemuarm64 slirp publicvnc
```

Watch the screen with a VNC viewer on `localhost:5900`. QEMU draws in software: BowlingBox's first full-screen frame takes about 3 minutes.

The build runs the app of the layer `KIOSK_APP_LAYER` names when `setup.sh` first creates the build directory: `meta-bowlingbox` unless you set it. See [Which app the kiosk runs](configuration.md#kiosk) and [Selecting the app](add-an-app.md#select).

The first build also compiles Rust and LLVM: about 3 h 40 min with 4 BitBake threads, the limit `build-nano.sh` adds for the Nano build ([below](#nano)).

## Jetson Nano image {#nano}

In a fresh container shell:

```
MACHINE=jetson-nano-devkit BUILD_DIR=build/nano source scripts/setup.sh
bitbake kiosk-image
```

The first run also clones meta-tegra. `scripts/build-nano.sh` does the same and appends the PC limits (4 BitBake threads, `-j 4`, `rm_work`, except for the app's packages) on its first run:

```
docker run --rm -v "$PWD":"$PWD" crops/poky:ubuntu-22.04 --workdir="$PWD" bash scripts/build-nano.sh
```

This builds BowlingBox. For another app, on a `build/nano` not set up yet, add `-e KIOSK_APP_LAYER=meta-<name>` after `docker run`. On a `build/nano` set up for another app, `setup.sh` stops with an error ([Limits](add-an-app.md#limits)).

Both builds share `build/downloads` and `build/sstate-cache`, so the second one reuses Rust and LLVM.

The result is `build/nano/tmp/deploy/images/jetson-nano-devkit/kiosk-image-jetson-nano-devkit.tegraflash.tar.gz` (about 110 MB with BowlingBox). It holds the root filesystem, the bootloaders and NVIDIA's flash scripts. [Flashing](flashing.md) turns it into a card image.

## A newer app commit {#game}

With BowlingBox as the example:

1. Set `SRCREV_app` in `meta-bowlingbox/recipes-apps/bowlingbox/bowlingbox_git.bb` to the full commit hash on branch `feat/kiosk-yocto`. The commit must be pushed: BitBake fetches it from GitHub.
2. If `Cargo.lock` changed, regenerate the crate list on the PC (Python 3.11 or newer):
   ```
   python3 scripts/update-crates.py <game checkout>/Cargo.lock bowlingbox \
       > meta-bowlingbox/recipes-apps/bowlingbox/bowlingbox-crates.inc
   ```
3. Build only the app's packages with `scripts/build-game.sh`, then copy the binary to a running board ([Development](development.md#deploy)), or build the whole image and write a card.

For a generated layer, running `new-app.sh` again with `--force` does steps 1 and 2, but replaces any hand edits in the layer ([Limits](add-an-app.md#limits)).

## Checking the result {#check}

- `scripts/check-config.sh` prints the final `DISTRO_FEATURES`, kiosk environment and runtime dependencies of both builds. BowlingBox only: it reads the `bowlingbox` recipe, as do `check-qemu-recipe.sh` and `check-postfuncs.sh`.
- `bitbake -e kiosk-session | grep ^KIOSK_` shows the final kiosk variables.
- The image manifest, `build/nano/tmp/deploy/images/jetson-nano-devkit/kiosk-image-jetson-nano-devkit.manifest`, lists every package with its version.
- `debugfs -R "cat <path>" build/nano/flash/kiosk-image.ext4` reads a file from the built root filesystem without mounting it, once the flash archive is unpacked.
