#!/bin/bash
# Run INSIDE the container (see scripts/run-docker.sh), from the project folder:
#   source scripts/setup.sh      -> QEMU build directory (build/qemu)
#   MACHINE=jetson-nano-devkit BUILD_DIR=build/nano source scripts/setup.sh
#                                -> Jetson Nano build directory (adds meta-tegra)
# Sourcing it leaves you in the build directory, ready for bitbake.

TOP="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$TOP" || return 1
BUILD_DIR="${BUILD_DIR:-build/qemu}"
MACHINE="${MACHINE:-qemuarm64}"

mkdir -p layers
if [ ! -d layers/poky ]; then
    git clone -b kirkstone https://git.yoctoproject.org/poky layers/poky
fi
# Rust 1.92 for Kirkstone, to build the game from source
if [ ! -d layers/meta-lts-mixins ]; then
    git clone -b kirkstone/rust https://git.yoctoproject.org/meta-lts-mixins layers/meta-lts-mixins
fi
# NVIDIA Jetson support (L4T R32.7.6, the last release for the Nano)
case "$MACHINE" in
    jetson-*)
        if [ ! -d layers/meta-tegra ]; then
            git clone -b kirkstone-l4t-r32.7.x https://github.com/OE4T/meta-tegra layers/meta-tegra
        fi
        ;;
esac

FIRST_TIME=0
[ -f "$BUILD_DIR/conf/local.conf" ] || FIRST_TIME=1

# Creates $BUILD_DIR and cds into it
source layers/poky/oe-init-build-env "$BUILD_DIR" > /dev/null

if [ "$FIRST_TIME" = 1 ]; then
    cat "$TOP/conf-templates/local.conf.append" >> conf/local.conf
    sed -i "s/^MACHINE ?= \"qemuarm64\"$/MACHINE ?= \"$MACHINE\"/" conf/local.conf
    case "$MACHINE" in
        jetson-*) bitbake-layers add-layer "$TOP/layers/meta-tegra" ;;
    esac
    bitbake-layers add-layer "$TOP/layers/meta-lts-mixins" "$TOP/meta-bowlingbox"
fi

echo
echo "Ready in $(pwd). Next:"
echo "  bitbake bowlingbox-image"
case "$MACHINE" in
    qemu*) echo "  runqemu $MACHINE slirp publicvnc" ;;
esac
