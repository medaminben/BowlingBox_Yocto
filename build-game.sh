#!/bin/bash
# Cross-compiles Bowlingbox for 64-bit ARM against the image's SDK, then
# copies the binary into meta-bowlingbox. Run INSIDE the container, from
# the bowlingbox-os folder, after:
#   bitbake bowlingbox-image -c populate_sdk
#
# NOT TESTED end to end - treat as a starting point.
set -euo pipefail

TOP="$(cd "$(dirname "$0")" && pwd)"
SDK_DIR="$TOP/sdk"
GAME_SRC="$TOP/Bowlingbox_R"
TARGET=aarch64-unknown-linux-gnu

# Keep Rust inside the project folder so it survives container restarts
export RUSTUP_HOME="$TOP/.rustup" CARGO_HOME="$TOP/.cargo"

# 1. Install the SDK made by populate_sdk
if [ ! -d "$SDK_DIR" ]; then
    installer=$(ls "$TOP"/build-qemu/tmp/deploy/sdk/*-toolchain-*.sh 2>/dev/null | head -1 || true)
    if [ -z "$installer" ]; then
        echo "No SDK found. Run first: bitbake bowlingbox-image -c populate_sdk"
        exit 1
    fi
    "$installer" -y -d "$SDK_DIR"
fi

# 2. Install rustup (the toolchain version comes from rust-toolchain.toml)
if [ ! -x "$CARGO_HOME/bin/rustup" ]; then
    curl -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path --default-toolchain none
fi

# 3. Get the game source
[ -d "$GAME_SRC" ] || git clone https://github.com/medaminben/Bowlingbox_R.git "$GAME_SRC"

# 4. Take compiler + sysroot from the SDK, but only for the ARM target, so
#    build scripts that run on your PC still use the normal host compiler
set +u
source "$SDK_DIR"/environment-setup-*
set -u
SDK_CC="$CC"
SDK_SYSROOT="$SDKTARGETSYSROOT"
unset CC CXX CPP LD CFLAGS CXXFLAGS CPPFLAGS LDFLAGS PKG_CONFIG_PATH PKG_CONFIG_SYSROOT_DIR

LINKER="$TOP/.cargo-linker-aarch64"
printf '#!/bin/sh\nexec %s "$@"\n' "$SDK_CC" > "$LINKER"
chmod +x "$LINKER"

export PATH="$CARGO_HOME/bin:$PATH"
export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER="$LINKER"
export CC_aarch64_unknown_linux_gnu="$LINKER"
export PKG_CONFIG_ALLOW_CROSS=1
export PKG_CONFIG_SYSROOT_DIR_aarch64_unknown_linux_gnu="$SDK_SYSROOT"
export PKG_CONFIG_PATH_aarch64_unknown_linux_gnu="$SDK_SYSROOT/usr/lib/pkgconfig:$SDK_SYSROOT/usr/share/pkgconfig"

# 5. Build
cd "$GAME_SRC"
rustup target add "$TARGET"
cargo build --release -p bowlingbox --target "$TARGET"

cp "target/$TARGET/release/bowlingbox" "$TOP/meta-bowlingbox/recipes-apps/bowlingbox/files/bowlingbox"
echo "Copied binary to meta-bowlingbox/recipes-apps/bowlingbox/files/bowlingbox"
