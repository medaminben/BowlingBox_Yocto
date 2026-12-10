# Architecture

BowlingBox Yocto is one Yocto layer, `meta-bowlingbox`, plus the scripts that build it. It turns
poky (Kirkstone), meta-tegra and meta-lts-mixins into an image that boots a Jetson Nano straight
into the Bowlingbox game. The same layer builds a `qemuarm64` image for tests without the board.

## From source to board

![From the layers and bitbake in the container to the tegraflash archive and the board](images/diagrams/architecture-source-to-board.svg)
<sub>[source](diagrams/architecture-source-to-board.mmd)</sub>

## Layout

| Path | Purpose |
|---|---|
| [`scripts/run-docker.sh`](../scripts/run-docker.sh) | Opens a shell in the build container `crops/poky:ubuntu-22.04` |
| [`scripts/setup.sh`](../scripts/setup.sh) | Clones the layers, creates `build/qemu` or `build/nano`, appends the template to `local.conf` |
| [`conf-templates/local.conf.append`](../conf-templates/local.conf.append) | The project's build settings: kiosk app, features, kernel arguments, development access |
| [`scripts/update-crates.py`](../scripts/update-crates.py) | Writes the game's crate list from its `Cargo.lock` (on the PC) |
| [`scripts/*.sh`](../scripts) | Build, boot and card-image helpers, listed below |
| [`meta-bowlingbox/recipes-core/images/bowlingbox-image.bb`](../meta-bowlingbox/recipes-core/images/bowlingbox-image.bb) | The image |
| [`meta-bowlingbox/recipes-graphics/kiosk-session/`](../meta-bowlingbox/recipes-graphics/kiosk-session) | `kiosk.service`, `kiosk-start`, `/etc/default/kiosk`, the Jetson `asound.conf`, the QEMU X config |
| [`meta-bowlingbox/recipes-apps/bowlingbox/`](../meta-bowlingbox/recipes-apps/bowlingbox) | The game, built from source with Cargo, and its crate list |
| [`meta-bowlingbox/recipes-core/psplash/`](../meta-bowlingbox/recipes-core/psplash) | The boot splash: picture, colours, bar, and `splash-hold` |
| [`meta-bowlingbox/recipes-connectivity/usb-gadget-net/`](../meta-bowlingbox/recipes-connectivity/usb-gadget-net) | Development only: the USB network adapter |
| [`meta-bowlingbox/recipes-graphics/libxkbcommon/`](../meta-bowlingbox/recipes-graphics/libxkbcommon) | Makes libxkbcommon's split packages resolvable |
| `layers/` | poky, meta-tegra, meta-lts-mixins; cloned by `scripts/setup.sh`, not part of the project |
| `build/` | Build directories, downloads, shared state, the card image and logs; all build output |

Helper scripts in `scripts/`, run inside the container:

| Script | What it does |
|---|---|
| `build-image.sh` | QEMU image build |
| `run-qemu.sh` | Boots the QEMU image; screen on VNC port 5900, serial console on the terminal |
| `build-nano.sh` | Nano image build; switches `local.conf` to the game and adds the PC limits on first run |
| `build-game.sh` | Builds only the game for the Nano (`bitbake bowlingbox`) |
| `make-sdcard-image.sh` | Writes `build/nano/flash/bowlingbox-nano-sdcard.img` from the unpacked `tegraflash` archive |
| `check-config.sh` | Prints the final `DISTRO_FEATURES`, kiosk environment and runtime dependencies of both builds |
| `check-phase2.sh` | QEMU build: switches the kiosk to the game, checks the layers, the game recipe's variables, the dependency graph, and fetches and unpacks the game |
| `check-postfuncs.sh` | Shows that the game recipe's buildkit `[patch]` fix runs after `do_configure` |

## Layers

![The four layers, poky, meta-tegra, meta-lts-mixins and meta-bowlingbox, stacked by dependency](images/diagrams/architecture-layers.svg)
<sub>[source](diagrams/architecture-layers.mmd)</sub>

An arrow means "builds on".

| Layer | Branch | Pinned at | Provides |
|---|---|---|---|
| poky | `kirkstone` | `445a6223` | OpenEmbedded core, BitBake, psplash, X.Org |
| meta-tegra | `kirkstone-l4t-r32.7.x` | `94e3db31` | Nano machine, L4T R32.7.6 kernel 4.9, bootloaders, NVIDIA X and Vulkan drivers, flash tools |
| meta-lts-mixins | `kirkstone/rust` | `6baa9afe` | Rust 1.92 and the `cargo` class |
| meta-bowlingbox | (this project) | | everything listed above |

`meta-bowlingbox` has priority 10 and depends on `core` and `lts-rust-mixin`.

## The image

`bowlingbox-image` installs `packagegroup-core-boot` (kernel, systemd, BusyBox shell),
`kiosk-session` and the app named in `KIOSK_PACKAGES`. No desktop, no window manager, no package
manager. On the Nano the image holds 172 packages and uses about 1.2 GiB of its 14 GiB root
filesystem.

| Part | Nano (`tegra`) | QEMU (`qemuall`) |
|---|---|---|
| X server | `xserver-xorg-tegra` with the NVIDIA driver | Xorg with Mesa, `modesetting`, no acceleration |
| Game graphics | `WGPU_BACKEND=vulkan`, NVIDIA Vulkan 32.7.6 | `WGPU_BACKEND=gl BOWLINGBOX_RENDER=basic` on softpipe, `WGPU_VALIDATION_INDIRECT_CALL=0` |
| Sound | ALSA, `/etc/asound.conf`: dmix on `hw:tegrahda,3` | none configured |
| Boot splash | psplash with the game's picture, held 5 s | none |
| Kernel arguments | `quiet` in `extlinux.conf` | default |
| Development access | USB network, Ethernet, dropbear, alsa-utils | serial console |

`debug-tweaks` (root without password) is on in both while developing.

## Boot on the Nano

What sits where:

![What sits in the QSPI flash and on the SD card](images/diagrams/architecture-boot-storage.svg)
<sub>[source](diagrams/architecture-boot-storage.mmd)</sub>

What happens in order:

![Boot order from the bootloaders through U-Boot and the kernel to systemd](images/diagrams/architecture-boot-sequence.svg)
<sub>[source](diagrams/architecture-boot-sequence.mmd)</sub>

The full X command is
`xinit /usr/bin/bowlingbox --kiosk -- :0 vt1 -nocursor -nolisten tcp -s 0 -dpms`.
`usb-gadget-net.service` also starts in development images.

`kiosk.service` has `Restart=always` and `RestartSec=2`, and `Conflicts=getty@tty1.service`, so
no login prompt competes for the screen. `kiosk-start` exports every `VAR=value` line of
`/etc/default/kiosk` to the game.

## The game recipe

`bowlingbox_git.bb` fetches Bowlingbox_R (branch `feat/kiosk-yocto`, pinned by
`SRCREV_bowlingbox`) and buildkit-rust (tag v0.3.1). The crates.io dependencies come from
`bowlingbox-crates.inc`, because Cargo cannot download during a BitBake build. The build runs
`cargo build -p bowlingbox --no-default-features`: X11 only. `RDEPENDS` lists the X libraries
winit loads with `dlopen`, so BitBake cannot see them.

## Sound path

![Audio path from the game through cpal and ALSA to HDMI, with the silent fallback](images/diagrams/architecture-sound-path.svg)
<sub>[source](diagrams/architecture-sound-path.mmd)</sub>

When no audio host opens, the game prints `sound disabled: <reason>` and runs silent instead of
panicking.

## Development network

![Development network between the PC and the Nano over the USB adapter](images/diagrams/architecture-dev-network.svg)
<sub>[source](diagrams/architecture-dev-network.mmd)</sub>

`usb-gadget-net` builds the gadget in `/sys/kernel/config/usb_gadget/bowlingbox` and binds it
to the first USB device controller. Ethernet gets an address by DHCP through poky's
`80-wired.network`.
