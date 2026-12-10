#!/bin/bash
# Phase 3 Jetson Nano image build, run inside crops/poky (not part of the kit).
set -e
cd "$(dirname "$0")/.."
export MACHINE=jetson-nano-devkit BUILD_DIR=build/nano
source scripts/setup.sh
if ! grep -q '^# ---- this PC' conf/local.conf; then
    cat >> conf/local.conf <<'CONF'

# ---- this PC (16 GB RAM, little disk): limit memory and disk use ----
BB_NUMBER_THREADS = "4"
PARALLEL_MAKE = "-j 4"
INHERIT += "rm_work"
# Keep the app's work directory: the output of build-game.sh is copied from it
RM_WORK_EXCLUDE += "${KIOSK_PACKAGES}"
CONF
fi
grep -n '^MACHINE\|^KIOSK\|^require\|^DL_DIR\|^SSTATE_DIR' conf/local.conf
bitbake-layers show-layers
bitbake -e kiosk-session | grep -E '^KIOSK_(NAME|APP|ARGS|ENV)=|^RDEPENDS:kiosk-session='
bitbake kiosk-image
