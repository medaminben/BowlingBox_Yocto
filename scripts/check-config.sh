#!/bin/bash
# Prints the final DISTRO_FEATURES, kiosk env and runtime deps for both builds (run in crops/poky).
cd "$(dirname "$0")/.."
for m in qemu nano; do
  (
    if [ $m = nano ]; then export MACHINE=jetson-nano-devkit BUILD_DIR=build/nano; else export BUILD_DIR=build/qemu; fi
    source scripts/setup.sh >/dev/null
    echo "== $m"
    bitbake -e kiosk-session 2>/dev/null | grep -E '^(DISTRO_FEATURES|KIOSK_ENV|RDEPENDS:kiosk-session|MACHINE)='
    bitbake -e bowlingbox 2>/dev/null | grep -E '^RDEPENDS:bowlingbox='
  )
done
