SUMMARY = "Minimal kiosk image: boots straight into one fullscreen app"
LICENSE = "MIT"

inherit core-image features_check
REQUIRED_DISTRO_FEATURES = "x11 systemd"

# The packages that provide the app; set by the app layer's conf/app.conf
KIOSK_PACKAGES ?= ""
# Names the SD card image (scripts/make-sdcard-image.sh)
KIOSK_NAME ?= "kiosk"

IMAGE_INSTALL = " \
    packagegroup-core-boot \
    kiosk-session \
    ${KIOSK_PACKAGES} \
"

# Jetson: the splash picture with a progress bar while systemd starts
# (psplash; the look is set in recipes-core/psplash)
IMAGE_FEATURES:append:tegra = " splash"
# poky picks psplash only for machines with "screen" in MACHINE_FEATURES,
# which the Jetson machines leave out
SPLASH:tegra = "psplash"

IMAGE_LINGUAS = ""

# Extra space for logs etc. (in KiB)
IMAGE_ROOTFS_EXTRA_SPACE = "65536"
