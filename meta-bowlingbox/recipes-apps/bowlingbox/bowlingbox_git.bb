SUMMARY = "Bowlingbox 3D ten-pin bowling game"
HOMEPAGE = "https://github.com/medaminben/Bowlingbox_R"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://LICENSE;md5=bfe45e64a05eec89cb67082e07652dee"

# Built from source with Rust 1.92 from meta-lts-mixins (kirkstone/rust).
# buildkit is a git dependency of the game's build.rs; Cargo cannot fetch
# during the build, so BitBake fetches it and the cargo class patches it in.
SRC_URI = " \
    git://github.com/medaminben/Bowlingbox_R.git;protocol=https;branch=feat/kiosk-yocto;name=bowlingbox \
    git://github.com/medaminben/buildkit-rust;protocol=https;nobranch=1;name=buildkit;destsuffix=buildkit \
"
SRCREV_bowlingbox = "b2a426ca9dc24e50a062b69f7e12681067f88f28"
# Tag v0.3.1, as pinned in the game's Cargo.toml
SRCREV_buildkit = "41b12f9d1d86fe8420450b28e451810bd35b3e69"
SRCREV_FORMAT = "bowlingbox_buildkit"

PV = "2.0.0+git${SRCPV}"
S = "${WORKDIR}/git"

inherit cargo pkgconfig

# The crates.io dependencies from Cargo.lock. Regenerate after Cargo.lock
# changes: scripts/update-crates.py (see the script for usage).
require ${BPN}-crates.inc

# X11 only (the image has no Wayland), and leave out accessibility
CARGO_BUILD_FLAGS += "-p bowlingbox --no-default-features"

# The game's .cargo/config.toml sets target-dir = "build/target", which Cargo
# prefers over the cargo class's setting; the environment wins over both.
export CARGO_TARGET_DIR = "${B}/target"

# buildkit-rust is a workspace: the cargo class points the [patch] at the
# repo root, but the package lives in crates/buildkit.
bowlingbox_fix_buildkit_patch() {
    sed -i 's#^buildkit = { path = "${WORKDIR}/buildkit" }$#buildkit = { path = "${WORKDIR}/buildkit/crates/buildkit" }#' \
        ${CARGO_HOME}/config.toml
    grep -q '^buildkit = { path = "${WORKDIR}/buildkit/crates/buildkit" }$' ${CARGO_HOME}/config.toml \
        || bbfatal "buildkit [patch] entry not found in ${CARGO_HOME}/config.toml"
}
do_configure[postfuncs] += "bowlingbox_fix_buildkit_patch"

# libasound is linked (alsa-sys finds it with pkg-config)
DEPENDS += "alsa-lib"

# winit and wgpu load these with dlopen(), so BitBake cannot detect them.
# libasound is linked normally and is found automatically.
RDEPENDS:${PN} = " \
    libx11 libx11-xcb \
    libxcursor \
    libxrandr \
    libxi \
    libxkbcommon libxkbcommon-x11 \
"
