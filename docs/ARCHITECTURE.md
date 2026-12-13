# Architecture

BowlingBox Yocto is two Yocto layers plus the scripts that build them. `meta-jetson-kiosk` is the board: it turns poky (Kirkstone), meta-tegra and meta-lts-mixins into an image that boots a Jetson Nano straight into one fullscreen app. `meta-bowlingbox` is the app: it names the BowlingBox game and builds it. Another app is another layer like it, written by `scripts/new-app.sh`. The same layers build a `qemuarm64` image for tests without the board.

## From source to board

<p align="center">
  <img src="images/diagrams/architecture-source-to-board.svg" alt="From the layers and bitbake in the container to the tegraflash archive and the board">
  <br>
  <sub><a href="diagrams/architecture-source-to-board.mmd">source</a></sub>
</p>

## Layout

| Path | Purpose |
|---|---|
| [`scripts/run-docker.sh`](../scripts/run-docker.sh) | Opens a shell in the build container `crops/poky:ubuntu-22.04` |
| [`scripts/setup.sh`](../scripts/setup.sh) | Clones the layers, creates `build/qemu` or `build/nano`, appends the template to `local.conf` |
| [`conf-templates/local.conf.append`](../conf-templates/local.conf.append) | The board's build settings: features, kernel arguments, development access |
| [`scripts/new-app.sh`](../scripts/new-app.sh), [`scripts/new_app.py`](../scripts/new_app.py) | Writes an app layer for a buildkit-rust product (on the PC) |
| [`scripts/deb-to-yocto.map`](../scripts/deb-to-yocto.map) | Debian package names to Yocto packages, for the generator |
| [`scripts/update-crates.py`](../scripts/update-crates.py) | Writes an app's crate list from its `Cargo.lock` (on the PC) |
| [`scripts/check-no-ids.sh`](../scripts/check-no-ids.sh), [`scripts/hooks/pre-commit`](../scripts/hooks/pre-commit) | Keeps board IDs, private paths and dates out of commits |
| [`scripts/*.sh`](../scripts) | Build, boot and card-image helpers, listed below |
| [`meta-jetson-kiosk/recipes-core/images/kiosk-image.bb`](../meta-jetson-kiosk/recipes-core/images/kiosk-image.bb) | The image |
| [`meta-jetson-kiosk/recipes-graphics/kiosk-session/`](../meta-jetson-kiosk/recipes-graphics/kiosk-session) | `kiosk.service`, `kiosk-start`, `/etc/default/kiosk`, the Jetson `asound.conf`, the QEMU X config |
| [`meta-jetson-kiosk/recipes-core/psplash/`](../meta-jetson-kiosk/recipes-core/psplash) | The boot splash: default picture, colours, bar, and `splash-hold` |
| [`meta-jetson-kiosk/recipes-connectivity/usb-gadget-net/`](../meta-jetson-kiosk/recipes-connectivity/usb-gadget-net) | Development only: the USB network adapter |
| [`meta-jetson-kiosk/recipes-graphics/libxkbcommon/`](../meta-jetson-kiosk/recipes-graphics/libxkbcommon) | Makes libxkbcommon's split packages resolvable |
| [`meta-jetson-kiosk/classes/buildkit-rust-app.bbclass`](../meta-jetson-kiosk/classes/buildkit-rust-app.bbclass) | What every buildkit-rust app recipe shares |
| [`meta-bowlingbox/conf/app.conf`](../meta-bowlingbox/conf/app.conf) | The app the kiosk runs, its arguments, environment and splash |
| [`meta-bowlingbox/recipes-apps/bowlingbox/`](../meta-bowlingbox/recipes-apps/bowlingbox) | The game, built from source with Cargo, and its crate list |
| [`meta-bowlingbox/recipes-core/psplash/`](../meta-bowlingbox/recipes-core/psplash) | The game's splash picture |
| `layers/` | poky, meta-tegra, meta-lts-mixins; cloned by `scripts/setup.sh`, not part of the project |
| `build/` | Build directories, downloads, shared state, the card image and logs; all build output |

Helper scripts in `scripts/`, run inside the container:

| Script | What it does |
|---|---|
| `build-image.sh` | QEMU image build |
| `run-qemu.sh` | Boots the QEMU image; screen on VNC port 5900, serial console on the terminal |
| `build-nano.sh` | Nano image build in `build/nano`; adds the PC limits on first run |
| `build-game.sh` | Builds only the app's packages (`KIOSK_PACKAGES`) for the Nano |
| `make-sdcard-image.sh` | Writes `build/nano/flash/<KIOSK_NAME>-nano-sdcard.img` from the unpacked `tegraflash` archive |
| `check-config.sh` | BowlingBox only: prints the final `DISTRO_FEATURES`, kiosk environment and the game's runtime dependencies of both builds |
| `check-qemu-recipe.sh` | BowlingBox only, QEMU build: prints the kiosk lines, checks the layers, the game recipe's variables, the dependency graph, and fetches and unpacks the game |
| `check-postfuncs.sh` | BowlingBox only: shows that the game recipe's buildkit `[patch]` fix runs after `do_configure` |

## Layers

<p align="center">
  <img src="images/diagrams/architecture-layers.svg" alt="The five layers, poky, meta-tegra, meta-lts-mixins, meta-jetson-kiosk and meta-bowlingbox, stacked by dependency">
  <br>
  <sub><a href="diagrams/architecture-layers.mmd">source</a></sub>
</p>

An arrow means "builds on".

| Layer | Branch | Pinned at | Provides |
|---|---|---|---|
| poky | `kirkstone` | `445a6223` | OpenEmbedded core, BitBake, psplash, X.Org |
| meta-tegra | `kirkstone-l4t-r32.7.x` | `94e3db31` | Nano machine, L4T R32.7.6 kernel 4.9, bootloaders, NVIDIA X and Vulkan drivers, flash tools |
| meta-lts-mixins | `kirkstone/rust` | `6baa9afe` | Rust 1.92 and the `cargo` class |
| meta-jetson-kiosk | (this project) | | the image, kiosk session, splash, sound, development access, the app class |
| meta-bowlingbox | (this project) | | the app: `app.conf`, the game recipe, the splash picture |

`meta-jetson-kiosk` has priority 10 and depends on `core` and `lts-rust-mixin`. An app layer has priority 10 and depends on `core`, `jetson-kiosk` and `lts-rust-mixin`. The board layer never names an app. `meta-tegra` is added only for Nano builds; `setup.sh` adds the app layer last.

## Board layer and app layer {#board-and-app}

<p align="center">
  <img src="images/diagrams/architecture-board-and-app-layers.svg" alt="What the app layer sets and what the board layer does with it">
  <br>
  <sub><a href="diagrams/architecture-board-and-app-layers.mmd">source</a></sub>
</p>

`setup.sh` puts `require conf/app.conf` into `local.conf` when it creates a build directory, for the layer `KIOSK_APP_LAYER` names (default `meta-bowlingbox`). `app.conf` sets:

| Variable | Board default | Used by |
|---|---|---|
| `KIOSK_NAME` | `kiosk` | `/etc/default/kiosk`, the USB product name, the SD card image name |
| `KIOSK_PACKAGES` | empty | `kiosk-image`, which installs them |
| `KIOSK_APP` | empty: `kiosk-start` then exits with an error | `kiosk-start`, the program X runs |
| `KIOSK_ARGS` | empty | its arguments, split on spaces |
| `KIOSK_ENV` | per machine, see [the image](#image) | extra environment, one `VAR=value` per word |
| `KIOSK_SPLASH` | `splash-default.png` | the psplash bbappend; the app layer adds its picture's folder with its own bbappend |

## The app class {#class}

`buildkit-rust-app.bbclass` builds a Rust app whose `build.rs` uses buildkit-rust. It fetches buildkit-rust at `BUILDKIT_RUST_SRCREV` beside the app (`SRCREV_FORMAT = "app_buildkit"`), points Cargo's `[patch]` at `crates/buildkit` inside that workspace, runs `cargo build -p ${BUILDKIT_MAIN_APP} --no-default-features`, exports `CARGO_TARGET_DIR`, depends on `alsa-lib`, and appends the X libraries winit and wgpu load with `dlopen` to `RDEPENDS`. A recipe sets `SRC_URI` (with `name=app`), `SRCREV_app`, `BUILDKIT_MAIN_APP`, `BUILDKIT_RUST_SRCREV` and its licence, inherits the class, and requires its crate list. It adds packages with `RDEPENDS:${PN}:append`.

## The generator {#generator}

`scripts/new-app.sh <name> <git URL> [<branch>]` clones the app into `build/apps/<name>`, reads `Cargo.toml` and `Cargo.lock`, and checks the kiosk contract: Rust 1.92 or older, eframe 0.35 and wgpu 29 in the lock, X11-only eframe features. It maps `system-deps.apt` through `scripts/deb-to-yocto.map`, then writes `meta-<name>/` from the templates in `scripts/templates/app/`. Exit codes: 0 written, 1 contract not met, 2 usage, fetch or input error, 3 layer exists. [Adding an app](manual/content/en/add-an-app.md) has the details.

## The image {#image}

`kiosk-image` installs `packagegroup-core-boot` (kernel, systemd, BusyBox shell), `kiosk-session` and the app named in `KIOSK_PACKAGES`. No desktop, no window manager, no package manager. On the Nano, with BowlingBox, the image holds 172 packages and uses about 1.2 GiB of its 14 GiB root filesystem.

| Part | Nano (`tegra`) | QEMU (`qemuall`) |
|---|---|---|
| X server | `xserver-xorg-tegra` with the NVIDIA driver | Xorg with Mesa, `modesetting`, no acceleration |
| App graphics | `WGPU_BACKEND=vulkan`, NVIDIA Vulkan 32.7.6 | `WGPU_BACKEND=gl` on softpipe, `WGPU_VALIDATION_INDIRECT_CALL=0`; BowlingBox adds `BOWLINGBOX_RENDER=basic` |
| Sound | ALSA, `/etc/asound.conf`: dmix on `hw:tegrahda,3` | none configured |
| Boot splash | psplash with the app's picture (`KIOSK_SPLASH`), held 5 s | none |
| Kernel arguments | `quiet` in `extlinux.conf` | default |
| Development access | USB network, Ethernet, dropbear, alsa-utils | serial console |

`debug-tweaks` (root without password) is on in both while developing.

## Boot on the Nano

What sits where:

<p align="center">
  <img src="images/diagrams/architecture-boot-storage.svg" alt="What sits in the QSPI flash and on the SD card">
  <br>
  <sub><a href="diagrams/architecture-boot-storage.mmd">source</a></sub>
</p>

What happens in order:

<p align="center">
  <img src="images/diagrams/architecture-boot-sequence.svg" alt="Boot order from the bootloaders through U-Boot and the kernel to systemd">
  <br>
  <sub><a href="diagrams/architecture-boot-sequence.mmd">source</a></sub>
</p>

For BowlingBox the full X command is `xinit /usr/bin/bowlingbox --kiosk -- :0 vt1 -nocursor -nolisten tcp -s 0 -dpms`: `KIOSK_APP`, then `KIOSK_ARGS`. `usb-gadget-net.service` also starts in development images.

`kiosk.service` has `Restart=always` and `RestartSec=2`, and `Conflicts=getty@tty1.service`, so no login prompt competes for the screen. `kiosk-start` exports every `VAR=value` line of `/etc/default/kiosk` to the app.

## The game recipe

`bowlingbox_git.bb` fetches Bowlingbox_R (branch `feat/kiosk-yocto`, pinned by `SRCREV_app`) and, through the class, buildkit-rust (tag v0.3.1). The crates.io dependencies come from `bowlingbox-crates.inc`, because Cargo cannot download during a BitBake build. The build runs `cargo build -p bowlingbox --no-default-features`: X11 only. The recipe needs nothing beyond the class.

## Sound path

<p align="center">
  <img src="images/diagrams/architecture-sound-path.svg" alt="Audio path from the game through cpal and ALSA to HDMI, with the silent fallback">
  <br>
  <sub><a href="diagrams/architecture-sound-path.mmd">source</a></sub>
</p>

When no audio host opens, the game prints `sound disabled: <reason>` and runs silent instead of panicking.

## Development network

<p align="center">
  <img src="images/diagrams/architecture-dev-network.svg" alt="Development network between the PC and the Nano over the USB adapter">
  <br>
  <sub><a href="diagrams/architecture-dev-network.mmd">source</a></sub>
</p>

`usb-gadget-net` builds the gadget in `/sys/kernel/config/usb_gadget/kiosk` and binds it to the first USB device controller. Its product string, which the PC shows, is `KIOSK_NAME` from `/etc/default/kiosk` as written, with no change of case: `bowlingbox` for the game. Generated apps have lower-case names. Ethernet gets an address by DHCP through poky's `80-wired.network`.
