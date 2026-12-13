#!/bin/bash
# QEMU image build in build/qemu, run inside crops/poky.
set -e
cd "$(dirname "$0")/.."
export BUILD_DIR=build/qemu
source scripts/setup.sh
grep -n '^KIOSK' conf/local.conf
bitbake kiosk-image
