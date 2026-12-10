#!/bin/bash
# Build only the game for the Nano, run inside crops/poky.
set -e
cd "$(dirname "$0")/.."
export MACHINE=jetson-nano-devkit BUILD_DIR=build/nano
source scripts/setup.sh
bitbake bowlingbox
