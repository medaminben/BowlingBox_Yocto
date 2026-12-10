#!/bin/bash
# Phase 4: SD card image for the Nano, run inside crops/poky (not part of the kit).
# Writes build/nano/flash/<KIOSK_NAME>-nano-sdcard.img, KIOSK_NAME as set by
# the app layer's conf/app.conf. make-sdcard copies the 14 GiB rootfs with
# plain dd; the dd wrapper adds conv=sparse so the file only takes the space
# of the real data. sgdisk comes from Yocto's gptfdisk-native.
set -e
here="$(cd "$(dirname "$0")/../build" && pwd)"
name=$(export MACHINE=jetson-nano-devkit BUILD_DIR=build/nano
       source "$(dirname "$0")/setup.sh" >/dev/null
       bitbake-getvar -q -r kiosk-image --value KIOSK_NAME)
img="$name-nano-sdcard.img"
shim="$here/nano/flash-bin"
mkdir -p "$shim"
printf '#!/bin/sh\nexec /usr/bin/dd "$@" conv=sparse\n' > "$shim/dd"
chmod +x "$shim/dd"
native="$here/nano/tmp/sysroots-components/x86_64"
printf '#!/bin/sh\nLD_LIBRARY_PATH=%s exec %s "$@"\n' \
    "$native/popt-native/usr/lib:$native/util-linux-libuuid-native/usr/lib:$native/ncurses-native/usr/lib" \
    "$native/gptfdisk-native/usr/sbin/sgdisk" > "$shim/sgdisk"
chmod +x "$shim/sgdisk"
export PATH="$shim:$PATH"
sgdisk --version
cd "$here/nano/flash"
rm -f "$img"
./dosdcard.sh -y "$img"
ls -ls "$img"
sgdisk --print "$img"
