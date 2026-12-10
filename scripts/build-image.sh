#!/bin/bash
# Full Phase 2 image build, run inside crops/poky (not part of the kit).
set -e
cd "$(dirname "$0")/.."
export BUILD_DIR=build/qemu
source scripts/setup.sh
grep -n '^KIOSK' conf/local.conf
bitbake bowlingbox-image
