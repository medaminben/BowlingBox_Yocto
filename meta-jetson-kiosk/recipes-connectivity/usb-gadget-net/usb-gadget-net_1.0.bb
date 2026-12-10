SUMMARY = "Network over the board's USB device port, for SSH while developing"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = "file://usb-gadget-net file://usb-gadget-net.service file://70-usb0.network"
S = "${WORKDIR}"

inherit systemd features_check
REQUIRED_DISTRO_FEATURES = "systemd"
SYSTEMD_SERVICE:${PN} = "usb-gadget-net.service"

do_install() {
    install -Dm0755 ${S}/usb-gadget-net ${D}${bindir}/usb-gadget-net
    install -Dm0644 ${S}/usb-gadget-net.service ${D}${systemd_system_unitdir}/usb-gadget-net.service
    install -Dm0644 ${S}/70-usb0.network ${D}${sysconfdir}/systemd/network/70-usb0.network
}
