FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

# The game's splash (Bowlingbox_R docs/images/splash.png, scaled to 1200x800).
# psplash centres it above a line at 5/6 of the screen height and draws the
# progress bar on that line; 800 px fits above it on a 1920x1080 screen.
SPLASH_IMAGES = "file://bowlingbox-splash.png;outsuffix=default"

SRC_URI += " \
    file://psplash-colors.h \
    file://psplash-bar.png \
"

# The bar frame header is generated from base-images/psplash-bar.png at build
do_configure:prepend() {
    cp ${WORKDIR}/psplash-colors.h ${S}/psplash-colors.h
    cp ${WORKDIR}/psplash-bar.png ${S}/base-images/psplash-bar.png
}

# Keep the splash up for SPLASH_HOLD_SECONDS, its bar filling with time, then
# close it; kiosk.service starts after splash-hold.service. psplash-systemd
# would drive the same bar from systemd's jobs and close it as soon as the
# boot ends, so it is not enabled.
SPLASH_HOLD_SECONDS ?= "15"
SRC_URI += " \
    file://splash-hold \
    file://splash-hold.service \
"
SYSTEMD_SERVICE:${PN}:remove = "psplash-systemd.service"
SYSTEMD_SERVICE:${PN} += "splash-hold.service"

do_install:append() {
    install -m 0755 ${WORKDIR}/splash-hold ${D}${bindir}/splash-hold
    install -m 0644 ${WORKDIR}/splash-hold.service ${D}${systemd_system_unitdir}/splash-hold.service
    sed -i 's/@SPLASH_HOLD_SECONDS@/${SPLASH_HOLD_SECONDS}/' ${D}${systemd_system_unitdir}/splash-hold.service
    rm ${D}${systemd_system_unitdir}/psplash-systemd.service
}
