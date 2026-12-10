# Changelog

## Unreleased

The first version of the image.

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

- `meta-bowlingbox` builds for `jetson-nano-devkit` (meta-tegra `kirkstone-l4t-r32.7.x`,
  L4T R32.7.6) and `qemuarm64`, from one layer.
- The game is built from source with Rust 1.92 from meta-lts-mixins, pinned by
  `SRCREV_bowlingbox` to Bowlingbox_R branch `feat/kiosk-yocto`.
- `KIOSK_ARGS` and `KIOSK_ENV` pass arguments and environment to the kiosk app.
- `SPLASH_HOLD_SECONDS` sets how long the splash stays up.
- A single SD card image, `build/nano/flash/bowlingbox-nano-sdcard.img`, built by
  `scripts/make-sdcard-image.sh`.
- Development images: SSH as root over the micro-USB cable (192.168.55.1) or Ethernet, with
  `alsa-utils` for sound tests.
- `scripts/build-game.sh` builds only the game, to copy it to a running board.
