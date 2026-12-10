# Builds a Rust app whose build.rs uses buildkit-rust, with Rust 1.92 from
# meta-lts-mixins (kirkstone/rust).
#
# The recipe sets, before or after the inherit:
#   BUILDKIT_MAIN_APP     cargo package of the main app (cargo build -p)
#   BUILDKIT_RUST_SRCREV  buildkit-rust commit, as pinned in the app's Cargo.toml
#   SRC_URI               the app's own repo, with name=app
#   SRCREV_app, LICENSE, LIC_FILES_CHKSUM
#   require ${BPN}-crates.inc
# Extra runtime packages go in RDEPENDS:${PN}:append.

# buildkit is a git dependency of the app's build.rs; Cargo cannot fetch
# during the build, so BitBake fetches it and the cargo class patches it in.
SRC_URI:append = " git://github.com/medaminben/buildkit-rust;protocol=https;nobranch=1;name=buildkit;destsuffix=buildkit"
SRCREV_buildkit = "${BUILDKIT_RUST_SRCREV}"
SRCREV_FORMAT = "app_buildkit"

S = "${WORKDIR}/git"

inherit cargo pkgconfig

# X11 only (the image has no Wayland), and leave out accessibility
CARGO_BUILD_FLAGS += "-p ${BUILDKIT_MAIN_APP} --no-default-features"

# The app's .cargo/config.toml may set target-dir, which Cargo prefers over
# the cargo class's setting; the environment wins over both.
export CARGO_TARGET_DIR = "${B}/target"

# buildkit-rust is a workspace: the cargo class points the [patch] at the
# repo root, but the package lives in crates/buildkit.
buildkit_rust_app_fix_patch() {
    sed -i 's#^buildkit = { path = "${WORKDIR}/buildkit" }$#buildkit = { path = "${WORKDIR}/buildkit/crates/buildkit" }#' \
        ${CARGO_HOME}/config.toml
    grep -q '^buildkit = { path = "${WORKDIR}/buildkit/crates/buildkit" }$' ${CARGO_HOME}/config.toml \
        || bbfatal "buildkit [patch] entry not found in ${CARGO_HOME}/config.toml"
}
do_configure[postfuncs] += "buildkit_rust_app_fix_patch"

# libasound is linked (alsa-sys finds it with pkg-config)
DEPENDS += "alsa-lib"

# winit and wgpu load these with dlopen(), so BitBake cannot detect them.
# libasound is linked normally and is found automatically. An append, so an
# RDEPENDS:${PN} = "..." in the recipe cannot drop them.
RDEPENDS:${PN}:append = " \
    libx11 libx11-xcb \
    libxcursor \
    libxrandr \
    libxi \
    libxkbcommon libxkbcommon-x11 \
"

python () {
    for var in ("BUILDKIT_MAIN_APP", "BUILDKIT_RUST_SRCREV"):
        if not d.getVar(var):
            bb.fatal("%s: %s is not set (see buildkit-rust-app.bbclass)" % (d.getVar("PN"), var))
}
