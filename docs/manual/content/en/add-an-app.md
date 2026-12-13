---
title: Adding an app
order: 6
summary: The kiosk contract, new-app.sh, selecting the app, its dependencies, and the limits of the generator.
---

The board layer, `meta-jetson-kiosk`, holds everything that is the same for every app: the image, X and the kiosk service, the splash, sound and the development network. An app is one more layer, `meta-<name>`, with a `conf/app.conf` and a recipe. BowlingBox is the first one, in `meta-bowlingbox`.

<p align="center">
  <img src="../../../images/diagrams/architecture-board-and-app-layers.svg" alt="What the app layer sets and what the board layer does with it">
  <br>
  <sub><a href="../../../diagrams/architecture-board-and-app-layers.mmd">source</a></sub>
</p>

`scripts/new-app.sh` writes such a layer for a Rust app made with [buildkit-rust](https://github.com/medaminben/buildkit-rust). Adding an app does not touch `meta-jetson-kiosk`.

<p align="center">
  <img src="../../../images/diagrams/manual-add-an-app-steps.svg" alt="From a buildkit-rust product to an SD card image, with the generator&#x27;s exit codes">
  <br>
  <sub><a href="../../../diagrams/manual-add-an-app-steps.mmd">source</a></sub>
</p>

## The kiosk contract {#contract}

An app runs on this image only if it meets four points. A fresh `cargo bk new` product meets none of them: it asks for Rust 1.100 and eframe 0.37, opens a window, and has no `--kiosk`.

| Point | Why | Checked by `new-app.sh` |
|---|---|---|
| `rust-version` 1.92 or older (or a `rust-toolchain.toml` channel) | The image builds with Rust 1.92 from meta-lts-mixins | Yes |
| eframe 0.35.x and wgpu 29.x in `Cargo.lock` | BowlingBox runs with these on the Nano's NVIDIA Vulkan driver and builds with Rust 1.92; other versions are untested | Yes, in the lock of the commit it fetches |
| Builds X11 only with `--no-default-features` | The image has no Wayland; eframe's default features bring the `wayland` backend | Yes, the eframe features of the main app |
| Handles `--kiosk` | There is no window manager: the app must size itself to the first real monitor, skip winit's placeholder monitor, and offer no quit keys | No: the generator prints it as a reminder |

Whether every other crate builds on Rust 1.92 only the build shows. For `--kiosk`, BowlingBox is the model: Bowlingbox_R commits `b718470`, `e68b3d4` and `0824871`.

A `--kiosk` option for `cargo bk new`, which would give a new product all four points from the start, is planned in buildkit-rust. It does not exist yet.

## Generating the layer {#generate}

On the PC, in the project folder (Python 3.11 or newer, and git):

```
scripts/new-app.sh <name> <git URL> [<branch>] [--force] [--out <dir>]
```

- `<name>` names the layer (`meta-<name>`), the recipe, the package, the SD card image and the USB network adapter (its product string). Lower case letters, digits and dashes.
- `<branch>` is the branch to build. Without it, the repo's default branch.
- `--out` puts the layer somewhere else than the project root. `KIOSK_APP_LAYER` must then be the path to the layer, absolute or relative to the project root, not just `meta-<name>`.

The script clones the app into `build/apps/<name>`, reads its `Cargo.toml` and `Cargo.lock`, and checks the contract. If the app meets it, the script writes:

| File | Content |
|---|---|
| `meta-<name>/conf/layer.conf` | The layer, depending on `jetson-kiosk` |
| `meta-<name>/conf/app.conf` | `KIOSK_NAME`, `KIOSK_PACKAGES`, `KIOSK_APP`, `KIOSK_ARGS` |
| `meta-<name>/recipes-apps/<name>/<name>_git.bb` | The recipe: `SRC_URI` and `SRCREV_app` at the fetched commit, the buildkit-rust commit of the app's tag, `inherit buildkit-rust-app` |
| `meta-<name>/recipes-apps/<name>/<name>-crates.inc` | The crates.io dependencies from `Cargo.lock` |

| Exit code | Meaning |
|---|---|
| 0 | Layer written; the next steps are printed |
| 1 | The contract is not met. Each unmet point is printed; nothing is written |
| 2 | Usage, fetch or input error: a bad name, an unreachable URL, no `Cargo.toml`, no licence file, a broken map row |
| 3 | `meta-<name>/` exists and `--force` was not given |

The app keeps the board's default splash. For its own picture, add a `recipes-core/psplash/psplash_%.bbappend` and the picture to the layer, and set `KIOSK_SPLASH` in `app.conf`, as `meta-bowlingbox` does.

## Selecting the app {#select}

`scripts/setup.sh` reads `KIOSK_APP_LAYER` (default `meta-bowlingbox`) when it creates a build directory, and checks that the layer has a `conf/app.conf` before it clones anything. It adds that layer after `meta-jetson-kiosk` and puts `require conf/app.conf` into `local.conf`. Inside the container:

```
KIOSK_APP_LAYER=meta-<name> scripts/build-nano.sh
scripts/make-sdcard-image.sh
```

`make-sdcard-image.sh` needs the unpacked flash archive ([Flashing](flashing.md#unpack)). The card image is `build/nano/flash/<name>-nano-sdcard.img`. Settings below the `require` line in `local.conf` override the app's own. If `build/nano` was set up for another app, see [Limits and gotchas](#limits) first.

## Dependencies {#deps}

A LiDAR point-cloud viewer shows the three levels an app's dependencies can sit at.

**A crate.** A point-cloud parser or a maths crate is Rust code in `Cargo.lock`. Nothing to do: `<name>-crates.inc` lists it and BitBake fetches it.

**A system library.** The viewer reads the sensor's USB serial port and finds it through udev, so its `Cargo.toml` lists `libudev1` in `system-deps.apt` under `[workspace.metadata.bk.package]`. `new-app.sh` looks each Debian name up in `scripts/deb-to-yocto.map`. One row per package:

```
<debian name>  <yocto package | board | none | class>  [<build recipe>]
libudev1       libudev                                 udev
```

| Second column | Effect |
|---|---|
| a Yocto package | Added to the recipe's `RDEPENDS:${PN}:append` |
| `board` | `meta-jetson-kiosk` installs it already (GPU libraries) |
| `none` | Not needed on this image (Wayland) |
| `class` | `buildkit-rust-app.bbclass` already depends on it (X11, ALSA, xkbcommon) |

The optional third column is the recipe the app links against at build time; it goes into `DEPENDS:append`. For the viewer, the recipe gets `RDEPENDS:${PN}:append = " libudev"` and `DEPENDS:append = " udev"`. A Debian name with no row is listed in the recipe as a comment and printed as a warning: add the row to the map, or the package to the recipe by hand.

**A kernel driver or a vendor SDK.** The sensor's USB serial chip needs a kernel driver. The Nano's kernel builds the common ones (`cp210x`, `ch341`, `ftdi_sio`, `cdc-acm`, `gs_usb` for CAN) as modules, but the image installs none of them. Add the module package to the recipe, for example `RDEPENDS:${PN}:append = " kernel-module-cp210x"`. A driver the kernel does not build needs a configuration fragment through a `linux-tegra_%.bbappend` in `meta-<name>`. A vendor SDK in binary form needs its own recipe in `meta-<name>`. The generator does neither.

The generator also lists git dependencies other than buildkit as commented `SRC_URI` lines: Cargo cannot fetch during a BitBake build, so each one needs to be fetched by BitBake.

## Limits and gotchas {#limits}

- **The check reads the commit it fetches.** It sees the `Cargo.lock` of the branch you name, nothing else. If the app's default branch has eframe 0.37 and the port to 0.35 sits on another branch, run the script with that branch; without it the check fails. Check that the commit in `SRCREV_app` has the lock you expect.
- **A local path stays in the layer.** Given a local checkout, the recipe's `SRC_URI` points at `build/apps/<name>` by its absolute path, a folder under your home directory. That layer builds only on this PC, and the pre-commit ID check rejects the path. Push the app and generate from its git URL before you commit the layer.
- **The app is fixed when a build directory is set up.** `build-nano.sh` always uses `build/nano`, and `setup.sh` reads `KIOSK_APP_LAYER` only when it creates `conf/local.conf`. On an existing `build/nano`, `setup.sh` stops with an error if `KIOSK_APP_LAYER` names a layer that is not in `conf/bblayers.conf`; without the variable it keeps the layer it has. To switch apps, either delete `build/nano/conf` and run `KIOSK_APP_LAYER=meta-<name> scripts/build-nano.sh` again (downloads and shared state stay), or change the app layer's line in `build/nano/conf/bblayers.conf` by hand. `bitbake-layers remove-layer` on the old app layer fails: without an app layer, `require conf/app.conf` has nothing to read.
- **`--force` replaces the whole layer.** Hand edits in `meta-<name>/` are lost: a splash bbappend, extra `RDEPENDS`, git dependency lines. Commit the layer before you run the script again, and compare with `git diff` after.
