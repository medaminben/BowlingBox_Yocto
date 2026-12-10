#!/bin/bash
# Parse/fetch check of Phase 2, run inside crops/poky (not part of the kit).
set -e
cd "$(dirname "$0")/.."
export BUILD_DIR=build/qemu
source scripts/setup.sh
# Switch the kiosk to the game, as README Step 2 says
sed -i -e 's/^KIOSK_PACKAGES = "mesa-demos"/#&/' -e 's/^KIOSK_APP = "\/usr\/bin\/glxgears"/#&/' -e 's/^KIOSK_ARGS = ""/#&/' \
       -e 's/^#KIOSK_PACKAGES = "bowlingbox"/KIOSK_PACKAGES = "bowlingbox"/' -e 's/^#KIOSK_APP = "\/usr\/bin\/bowlingbox"/KIOSK_APP = "\/usr\/bin\/bowlingbox"/' \
       -e 's/^#KIOSK_ARGS = "--kiosk"/KIOSK_ARGS = "--kiosk"/' conf/local.conf
echo "=== local.conf kiosk lines"; grep -n '^#\?KIOSK' conf/local.conf
echo "=== layers"; bitbake-layers show-layers 2>&1 | tail -5
echo "=== kiosk-session"; bitbake -e kiosk-session | grep -E '^KIOSK_(APP|ARGS|ENV)='
echo "=== bowlingbox"; bitbake -e bowlingbox > /tmp/bb.env
grep -E '^(PV|PREFERRED_VERSION_rust|CARGO_BUILD_FLAGS|RUST_HOST_SYS|DEPENDS)=|^export CARGO_TARGET_DIR=' /tmp/bb.env
grep -E '^do_configure\[postfuncs\]|postfuncs' /tmp/bb.env | head -3
echo "rust-native version: $(bitbake -e rust-native | grep '^PV=')"
echo "crate URLs: $(grep -o 'crate://' /tmp/bb.env | wc -l)"
echo "=== image dependency graph"; bitbake -g bowlingbox-image > /tmp/g.log 2>&1 && tail -2 /tmp/g.log
grep -c '"bowlingbox' pn-buildlist && grep -E '^(bowlingbox|kiosk-session|rust-native|cargo-native|alsa-lib|libxkbcommon)$' pn-buildlist
echo "=== fetch + unpack bowlingbox"; bitbake bowlingbox -c unpack 2>&1 | tail -6
W=$(grep '^WORKDIR=' /tmp/bb.env | cut -d'"' -f2)
ls "$W"; ls "$W/buildkit/crates"; ls "$W/cargo_home/bitbake" | wc -l; git -C "$W/git" log -1 --format=%H
