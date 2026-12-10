# bowlingbox-os

A minimal Yocto (Kirkstone) image that boots straight into one fullscreen
app: first a demo (`glxgears`), then the Bowlingbox game. Tested here in QEMU
(`qemuarm64`); the Jetson Nano build comes later with the same layer.

No Ubuntu on the target. Ubuntu 22.04 only runs inside the Docker container
on your PC, as the build machine.

```
run-docker.sh         opens a shell in the build container (crops/poky:ubuntu-22.04)
setup.sh              clones poky (kirkstone), creates build-qemu/, adds the layer
build-game.sh         cross-compiles the game with the image SDK (step 2)
conf-templates/       settings appended to build-qemu/conf/local.conf
meta-bowlingbox/      your layer
  recipes-core/images/bowlingbox-image.bb       the minimal image
  recipes-graphics/kiosk-session/               systemd service: X + one app
  recipes-apps/bowlingbox/                      the game (prebuilt binary)
  recipes-graphics/libxkbcommon/                small fix so the game's
                                                keyboard library can be installed
```

## What's in the image

`packagegroup-core-boot` (kernel, systemd, shell) + X server + `xinit` +
the app. No desktop, no window manager, no package manager, no SSH.

## Step 1: boot the minimal image into a demo app

On your PC (Linux, or WSL2 on Windows), in this folder:

```
./run-docker.sh
```

Inside the container:

```
source ./setup.sh
bitbake bowlingbox-image          # first build takes hours
runqemu qemuarm64 slirp publicvnc
```

Connect a VNC viewer to `localhost:5900`. You should see spinning gears
without logging in. That proves boot -> systemd -> X -> autostart works.

- `slirp`: user-mode networking, no sudo needed inside the container.
- QEMU emulates ARM on your x86 PC with software 3D, so it is slow.

## Step 2: the real game

1. Add the game's sound library headers to the SDK. In
   `build-qemu/conf/local.conf` add:
   ```
   TOOLCHAIN_TARGET_TASK:append = " alsa-lib-dev libx11-dev"
   ```
2. Build the SDK and the game binary:
   ```
   bitbake bowlingbox-image -c populate_sdk
   cd .. && ./build-game.sh
   ```
3. In `build-qemu/conf/local.conf`, switch the kiosk to the game (comment the
   `glxgears` lines, uncomment the `bowlingbox` lines), then:
   ```
   cd build-qemu
   bitbake bowlingbox-image
   runqemu qemuarm64 slirp publicvnc
   ```

In QEMU the service sets `WGPU_BACKEND=gl` and `BOWLINGBOX_RENDER=basic`
(software OpenGL, no shadows or bloom). On the Nano these are not set.

## Known gaps

- The game opens a 960x640 window, not fullscreen. Add fullscreen to its
  window settings (`ViewportBuilder::with_fullscreen(true)`).
- Check `bowlingbox --help` for a way to skip the menu; add a flag if none.
- `build-game.sh` is untested.
- Jetson Nano build: add meta-tegra (`kirkstone-l4t-r32.7.x`), a
  `build-nano/` with `MACHINE = "jetson-nano-devkit"`, and revisit the
  `DISTRO_FEATURES:remove` line (the NVIDIA stack may need `vulkan`).

## Debugging inside QEMU

The `debug-tweaks` setting lets you log in as `root` with no password on the
serial console. `journalctl -u kiosk` shows why the app didn't start.
Remove `debug-tweaks` before a final image.
