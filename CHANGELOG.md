# Changelog

## Unreleased

The first version of the image, and the kiosk template it is built on.

### Kiosk template

- The tree is split into a board layer, `meta-jetson-kiosk`, and an app layer per app.
  BowlingBox is the first app, in `meta-bowlingbox`. The board layer names no app.
- The image is `kiosk-image`. The app layer's `conf/app.conf` sets `KIOSK_NAME`,
  `KIOSK_PACKAGES`, `KIOSK_APP`, `KIOSK_ARGS`, `KIOSK_ENV` and `KIOSK_SPLASH`.
- `scripts/setup.sh` adds the app layer that `KIOSK_APP_LAYER` names (default
  `meta-bowlingbox`) when it creates a build directory. The `glxgears` demo is no longer the
  default; its lines stay in `local.conf`, commented.
- `buildkit-rust-app.bbclass` holds what every buildkit-rust app recipe shares; the game recipe
  is now a few lines.
- `scripts/new-app.sh` writes `meta-<name>/` for a buildkit-rust app. It checks the kiosk
  contract first and maps the app's Debian packages through `scripts/deb-to-yocto.map`.
- The SD card image is named `<KIOSK_NAME>-nano-sdcard.img`. The USB network gadget is
  `usb_gadget/kiosk`; its product string is `KIOSK_NAME`. The board's default splash is
  `splash-default.png`.
- `scripts/check-no-ids.sh` and a pre-commit hook keep board IDs, private paths and dates out of
  commits: `git config core.hooksPath scripts/hooks`.

### On the board

- The Jetson Nano B01 boots into the Bowlingbox game: NVIDIA logo, the game's splash with an
  orange bar for 5 seconds, then the game fullscreen. No login, no desktop.
- The game draws with Vulkan through NVIDIA's driver.
- Sound plays over HDMI through a dmix buffer of 4096 frames, without dropouts.
- Kernel messages are hidden during boot (`quiet`); `dmesg` still shows them.
- In the game, Esc or Ctrl+Q asks to shut down or restart the board (keys S, R, Esc).
- The game starts without sound instead of crashing when no audio host opens.
- The outdoor ambience no longer carries wind rumble.

### For developers

- The layers build for `jetson-nano-devkit` (meta-tegra `kirkstone-l4t-r32.7.x`, L4T R32.7.6)
  and `qemuarm64`.
- The game is built from source with Rust 1.92 from meta-lts-mixins, pinned by
  `SRCREV_app` to Bowlingbox_R branch `feat/kiosk-yocto`.
- `KIOSK_ARGS` and `KIOSK_ENV` pass arguments and environment to the kiosk app.
- `SPLASH_HOLD_SECONDS` sets how long the splash stays up.
- A single SD card image, `build/nano/flash/bowlingbox-nano-sdcard.img` for BowlingBox, built
  by `scripts/make-sdcard-image.sh`.
- Development images: SSH as root over the micro-USB cable (192.168.55.1) or Ethernet, with
  `alsa-utils` for sound tests.
- `scripts/build-game.sh` builds only the app's packages, to copy the app to a running board.
