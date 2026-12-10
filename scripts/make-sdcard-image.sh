#!/bin/bash
# Phase 4: SD card image for the Nano, run inside crops/poky (not part of the kit).
# Writes build/nano/flash/bowlingbox-nano-sdcard.img. make-sdcard copies the
# 14 GiB rootfs with plain dd; the dd wrapper adds conv=sparse so the file only
# takes the space of the real data. sgdisk comes from Yocto's gptfdisk-native.
set -e
here="$(cd "$(dirname "$0")/../build" && pwd)"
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
rm -f bowlingbox-nano-sdcard.img
./dosdcard.sh -y bowlingbox-nano-sdcard.img
ls -ls bowlingbox-nano-sdcard.img
sgdisk --print bowlingbox-nano-sdcard.img
