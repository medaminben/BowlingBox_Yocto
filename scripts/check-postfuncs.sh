#!/bin/bash
cd "$(dirname "$0")/.." && export BUILD_DIR=build/qemu && source scripts/setup.sh >/dev/null
bitbake-getvar -r bowlingbox --value --flag postfuncs do_configure 2>&1 | tail -3
