#!/bin/bash
# Build only the app's packages (KIOSK_PACKAGES) for the Nano, run inside crops/poky.
set -e
cd "$(dirname "$0")/.."
export MACHINE=jetson-nano-devkit BUILD_DIR=build/nano
source scripts/setup.sh
# shellcheck disable=SC2046
bitbake $(bitbake-getvar -q -r kiosk-image --value KIOSK_PACKAGES)
