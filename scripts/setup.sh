#!/bin/bash
# Run INSIDE the container (see scripts/run-docker.sh), from the project folder:
#   source scripts/setup.sh      -> QEMU build directory (build/qemu)
#   MACHINE=jetson-nano-devkit BUILD_DIR=build/nano source scripts/setup.sh
#                                -> Jetson Nano build directory (adds meta-tegra)
# KIOSK_APP_LAYER picks the app layer (default meta-bowlingbox) when the build
# directory is first set up: it is added after meta-jetson-kiosk, and its
# conf/app.conf is required. On an existing build directory a KIOSK_APP_LAYER
# that is not in conf/bblayers.conf stops with an error.
# Sourcing it leaves you in the build directory, ready for bitbake.

TOP="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$TOP" || return 1
BUILD_DIR="${BUILD_DIR:-build/qemu}"
MACHINE="${MACHINE:-qemuarm64}"
APP_LAYER="${KIOSK_APP_LAYER:-meta-bowlingbox}"

FIRST_TIME=0
[ -f "$BUILD_DIR/conf/local.conf" ] || FIRST_TIME=1

if [ "$FIRST_TIME" = 1 ]; then
    if [ ! -f "$APP_LAYER/conf/app.conf" ]; then
        echo "KIOSK_APP_LAYER=$APP_LAYER: no $APP_LAYER/conf/app.conf in $TOP" >&2
        return 1
    fi
elif [ -n "${KIOSK_APP_LAYER:-}" ] &&
     ! tr -s ' "\\\t' '\n' < "$BUILD_DIR/conf/bblayers.conf" | grep -qxF "$(readlink -m "$KIOSK_APP_LAYER")"; then
    echo "KIOSK_APP_LAYER=$KIOSK_APP_LAYER: $BUILD_DIR is set up for another app layer." >&2
    echo "Use a new BUILD_DIR, delete $BUILD_DIR/conf, or change the app layer's line in" >&2
    echo "$BUILD_DIR/conf/bblayers.conf (docs/manual/content/en/add-an-app.md#limits)." >&2
    return 1
fi

mkdir -p layers
if [ ! -d layers/poky ]; then
    git clone -b kirkstone https://git.yoctoproject.org/poky layers/poky
fi
# Rust 1.92 for Kirkstone, to build the app from source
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

# Creates $BUILD_DIR and cds into it
source layers/poky/oe-init-build-env "$BUILD_DIR" > /dev/null

if [ "$FIRST_TIME" = 1 ]; then
    # Layers first: conf/app.conf is only found once the app layer is in BBPATH
    case "$MACHINE" in
        jetson-*) bitbake-layers add-layer "$TOP/layers/meta-tegra" ;;
    esac
    bitbake-layers add-layer "$TOP/layers/meta-lts-mixins" "$TOP/meta-jetson-kiosk" \
        "$(cd "$TOP" && readlink -f "$APP_LAYER")"
    printf '\n# The app the kiosk runs (%s)\nrequire conf/app.conf\n' "$APP_LAYER" >> conf/local.conf
    cat "$TOP/conf-templates/local.conf.append" >> conf/local.conf
    sed -i "s/^MACHINE ?= \"qemuarm64\"$/MACHINE ?= \"$MACHINE\"/" conf/local.conf
fi

echo
echo "Ready in $(pwd). Next:"
echo "  bitbake kiosk-image"
case "$MACHINE" in
    qemu*) echo "  runqemu $MACHINE slirp publicvnc" ;;
esac
