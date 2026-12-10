SUMMARY = "Starts one fullscreen X11 app at boot, no desktop"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = " \
    file://kiosk.service \
    file://kiosk-start \
"
S = "${WORKDIR}"

inherit systemd features_check
REQUIRED_DISTRO_FEATURES = "x11 systemd"

SYSTEMD_SERVICE:${PN} = "kiosk.service"
SYSTEMD_AUTO_ENABLE = "enable"

# The program the kiosk launches (set in local.conf to switch apps)
KIOSK_APP ?= "/usr/bin/bowlingbox"
# Its command-line arguments, split on spaces by kiosk-start
KIOSK_ARGS ?= "--kiosk"

# Extra environment for the app, one VAR=value per word
KIOSK_ENV ?= ""
# QEMU has no real GPU: draw with Mesa in software via OpenGL
KIOSK_ENV:append:qemuall = " WGPU_BACKEND=gl BOWLINGBOX_RENDER=basic"

do_install() {
    install -Dm0644 ${S}/kiosk.service ${D}${systemd_system_unitdir}/kiosk.service
    install -Dm0755 ${S}/kiosk-start ${D}${bindir}/kiosk-start

    install -d ${D}${sysconfdir}/default
    echo "KIOSK_APP=${KIOSK_APP}" > ${D}${sysconfdir}/default/kiosk
    echo "KIOSK_ARGS=\"${KIOSK_ARGS}\"" >> ${D}${sysconfdir}/default/kiosk
    for kv in ${KIOSK_ENV}; do
        echo "$kv" >> ${D}${sysconfdir}/default/kiosk
    done
}

FILES:${PN} += "${systemd_system_unitdir}/kiosk.service"

# ${XSERVER} is set per machine:
#   qemuarm64 -> Xorg + Mesa software rendering + fbdev driver (from poky)
#   Jetson    -> Xorg + NVIDIA driver (from meta-tegra)
RDEPENDS:${PN} = " \
    packagegroup-core-x11-xserver \
    xinit \
    xkeyboard-config \
"

# Mesa OpenGL ES / EGL libraries for the QEMU software renderer
RDEPENDS:${PN}:append:qemuall = " libegl-mesa libgles2-mesa mesa-megadriver"
