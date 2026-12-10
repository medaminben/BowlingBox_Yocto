#!/bin/bash
# Run INSIDE the container (see scripts/run-docker.sh), from the project folder:
#   source scripts/setup.sh      -> QEMU build directory (build/qemu)
# Sourcing it leaves you in the build directory, ready for bitbake.

TOP="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$TOP" || return 1
BUILD_DIR="${BUILD_DIR:-build/qemu}"
MACHINE="${MACHINE:-qemuarm64}"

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
    sed -i "s/^MACHINE ?= \"qemuarm64\"$/MACHINE ?= \"$MACHINE\"/" conf/local.conf
    bitbake-layers add-layer "$TOP/meta-bowlingbox"
fi

echo
echo "Ready in $(pwd). Next:"
echo "  bitbake bowlingbox-image"
case "$MACHINE" in
    qemu*) echo "  runqemu $MACHINE slirp publicvnc" ;;
esac
