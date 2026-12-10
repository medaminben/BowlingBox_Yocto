SUMMARY = "Starts one fullscreen X11 app at boot, no desktop"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = " \
    file://kiosk.service \
    file://kiosk-start \
"
SRC_URI:append:qemuall = " file://20-qemu-noaccel.conf"
SRC_URI:append:tegra = " file://asound-tegra.conf"
S = "${WORKDIR}"

inherit systemd features_check
REQUIRED_DISTRO_FEATURES = "x11 systemd"

SYSTEMD_SERVICE:${PN} = "kiosk.service"
SYSTEMD_AUTO_ENABLE = "enable"

# The app's name, the first line of /etc/default/kiosk
KIOSK_NAME ?= "kiosk"
# The program the kiosk launches; the app layer's conf/app.conf sets it
KIOSK_APP ?= ""
# Its command-line arguments, split on spaces by kiosk-start
KIOSK_ARGS ?= ""

# Extra environment for the app, one VAR=value per word
KIOSK_ENV ?= ""
# QEMU has no real GPU: draw with Mesa in software via OpenGL
KIOSK_ENV:append:qemuall = " WGPU_BACKEND=gl"
# wgpu's indirect-call validation shaders fail on Mesa's softpipe, and the
# device request then ends in "Device(Lost)"; turn that validation off
KIOSK_ENV:append:qemuall = " WGPU_VALIDATION_INDIRECT_CALL=0"
# Jetson: draw with NVIDIA's Vulkan. Its EGL marks no config native-renderable,
# so wgpu's GL backend refuses the X11 window ("incompatible_surface_backends")
KIOSK_ENV:append:tegra = " WGPU_BACKEND=vulkan"

do_install() {
    install -Dm0644 ${S}/kiosk.service ${D}${systemd_system_unitdir}/kiosk.service
    install -Dm0755 ${S}/kiosk-start ${D}${bindir}/kiosk-start

    install -d ${D}${sysconfdir}/default
    echo "KIOSK_NAME=${KIOSK_NAME}" > ${D}${sysconfdir}/default/kiosk
    echo "KIOSK_APP=${KIOSK_APP}" >> ${D}${sysconfdir}/default/kiosk
    echo "KIOSK_ARGS=\"${KIOSK_ARGS}\"" >> ${D}${sysconfdir}/default/kiosk
    for kv in ${KIOSK_ENV}; do
        echo "$kv" >> ${D}${sysconfdir}/default/kiosk
    done
}

do_install:append:qemuall() {
    install -Dm0644 ${S}/20-qemu-noaccel.conf ${D}${sysconfdir}/X11/xorg.conf.d/20-qemu-noaccel.conf
}

do_install:append:tegra() {
    install -Dm0644 ${S}/asound-tegra.conf ${D}${sysconfdir}/asound.conf
}

FILES:${PN} += "${systemd_system_unitdir}/kiosk.service"

# ${XSERVER} is set per machine:
#   qemuarm64 -> Xorg + Mesa software rendering + fbdev driver (from poky),
#                plus modesetting below
#   Jetson    -> Xorg + NVIDIA driver (from meta-tegra)
RDEPENDS:${PN} = " \
    packagegroup-core-x11-xserver \
    xinit \
    xkeyboard-config \
"

# Mesa OpenGL ES / EGL libraries for the QEMU software renderer
RDEPENDS:${PN}:append:qemuall = " libegl-mesa libgles2-mesa mesa-megadriver"

# fbdev has no RandR outputs, so the app cannot learn the screen size; X picks
# modesetting first when it is installed. 20-qemu-noaccel.conf turns its glamor
# off: on softpipe it makes X's own drawing very slow.
RDEPENDS:${PN}:append:qemuall = " xf86-video-modesetting"

# Jetson: the Vulkan loader, which pulls in NVIDIA's Vulkan driver
# (tegra-libraries-vulkan, via meta-tegra's vulkan-loader bbappend)
RDEPENDS:${PN}:append:tegra = " vulkan-loader"
