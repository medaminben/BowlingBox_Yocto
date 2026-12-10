SUMMARY = "Bowlingbox 3D ten-pin bowling game (prebuilt binary)"
HOMEPAGE = "https://github.com/medaminben/Bowlingbox_R"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://LICENSE;md5=4032e5dd7a086c8e5bce61ca4969aa2e"

# Yocto's Rust is too old for this project (it needs Rust 1.100), so the
# binary is cross-compiled outside BitBake with the image's SDK and copied
# into files/ (see README). Both QEMU (qemuarm64) and the Jetson Nano are
# 64-bit ARM on the same Kirkstone glibc, so one binary serves both.
SRC_URI = " \
    file://bowlingbox \
    file://LICENSE \
"
S = "${WORKDIR}"

COMPATIBLE_HOST = "aarch64.*-linux"

do_install() {
    install -Dm0755 ${S}/bowlingbox ${D}${bindir}/bowlingbox
}

# The binary was linked and stripped by cargo, not by BitBake
INSANE_SKIP:${PN} += "already-stripped ldflags"

# winit and wgpu load these with dlopen(), so BitBake cannot detect them.
# libasound is linked normally and is found automatically.
RDEPENDS:${PN} = " \
    libx11 \
    libxcursor \
    libxrandr \
    libxi \
    libxkbcommon libxkbcommon-x11 \
"
