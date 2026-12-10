#!/bin/bash
# Run on your PC, from any folder: scripts/run-docker.sh
# Opens a shell in the Yocto build container (Ubuntu 22.04 = build host only;
# nothing from it ends up on the target).
# Port 5900 is forwarded so you can watch QEMU's screen with a VNC viewer.
set -e
top="$(cd "$(dirname "$0")/.." && pwd)"
docker run --rm -it \
    -p 5900:5900 \
    -v "$top":"$top" \
    crops/poky:ubuntu-22.04 \
    --workdir="$top"
