#!/bin/bash
# Boot the QEMU image, run inside crops/poky.
# Screen: VNC on port 5900. Serial console: this script's output.
set -e
cd "$(dirname "$0")/.."
export BUILD_DIR=build/qemu
source scripts/setup.sh
runqemu qemuarm64 slirp publicvnc serialstdio
