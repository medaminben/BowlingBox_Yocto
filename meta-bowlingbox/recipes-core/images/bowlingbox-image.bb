SUMMARY = "Minimal kiosk image: boots straight into one fullscreen app"
LICENSE = "MIT"

inherit core-image features_check
REQUIRED_DISTRO_FEATURES = "x11 systemd"

# Which app the kiosk runs, and which package provides it.
# Override both in local.conf (see conf-templates/local.conf.append).
KIOSK_PACKAGES ?= "bowlingbox"

IMAGE_INSTALL = " \
    packagegroup-core-boot \
    kiosk-session \
    ${KIOSK_PACKAGES} \
"

IMAGE_LINGUAS = ""

# Extra space for logs etc. (in KiB)
IMAGE_ROOTFS_EXTRA_SPACE = "65536"
