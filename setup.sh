#!/bin/bash
# Run INSIDE the container (see run-docker.sh), from the bowlingbox-os folder:
#   source ./setup.sh            -> QEMU build directory (build-qemu)
# Sourcing it leaves you in the build directory, ready for bitbake.

TOP="$(pwd)"
BUILD_DIR="${BUILD_DIR:-build-qemu}"

mkdir -p layers
if [ ! -d layers/poky ]; then
    git clone -b kirkstone https://git.yoctoproject.org/poky layers/poky
fi

FIRST_TIME=0
[ -f "$BUILD_DIR/conf/local.conf" ] || FIRST_TIME=1

# Creates $BUILD_DIR and cds into it
source layers/poky/oe-init-build-env "$BUILD_DIR" > /dev/null

if [ "$FIRST_TIME" = 1 ]; then
    cat "$TOP/conf-templates/local.conf.append" >> conf/local.conf
    bitbake-layers add-layer "$TOP/meta-bowlingbox"
fi

echo
echo "Ready in $(pwd). Next:"
echo "  bitbake bowlingbox-image"
echo "  runqemu qemuarm64 slirp publicvnc"
