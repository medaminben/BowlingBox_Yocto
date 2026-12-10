#!/bin/bash
# Phase 3 Jetson Nano image build, run inside crops/poky (not part of the kit).
set -e
cd "$(dirname "$0")/.."
export MACHINE=jetson-nano-devkit BUILD_DIR=build/nano
source scripts/setup.sh
if ! grep -q '^KIOSK_APP = "/usr/bin/bowlingbox"' conf/local.conf; then
    sed -i -e 's/^KIOSK_PACKAGES = "mesa-demos"/#&/' -e 's/^KIOSK_APP = "\/usr\/bin\/glxgears"/#&/' -e 's/^KIOSK_ARGS = ""/#&/' \
           -e 's/^#KIOSK_PACKAGES = "bowlingbox"/KIOSK_PACKAGES = "bowlingbox"/' \
           -e 's/^#KIOSK_APP = "\/usr\/bin\/bowlingbox"/KIOSK_APP = "\/usr\/bin\/bowlingbox"/' \
           -e 's/^#KIOSK_ARGS = "--kiosk"/KIOSK_ARGS = "--kiosk"/' conf/local.conf
fi
if ! grep -q '^# ---- this PC' conf/local.conf; then
    cat >> conf/local.conf <<'CONF'

# ---- this PC (16 GB RAM, little disk): limit memory and disk use ----
BB_NUMBER_THREADS = "4"
PARALLEL_MAKE = "-j 4"
INHERIT += "rm_work"
RM_WORK_EXCLUDE += "bowlingbox"
CONF
fi
grep -n '^MACHINE\|^KIOSK\|^DL_DIR\|^SSTATE_DIR' conf/local.conf
bitbake-layers show-layers
bitbake -e kiosk-session | grep -E '^KIOSK_(APP|ARGS|ENV)=|^RDEPENDS:kiosk-session='
bitbake bowlingbox-image
