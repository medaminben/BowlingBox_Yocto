SUMMARY = "Bowlingbox 3D ten-pin bowling game"
HOMEPAGE = "https://github.com/medaminben/Bowlingbox_R"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://LICENSE;md5=bfe45e64a05eec89cb67082e07652dee"

# Built from source with Rust 1.92 from meta-lts-mixins (kirkstone/rust);
# the buildkit-rust-app class adds buildkit and the shared build settings.
SRC_URI = "git://github.com/medaminben/Bowlingbox_R.git;protocol=https;branch=feat/kiosk-yocto;name=app"
SRCREV_app = "b2a426ca9dc24e50a062b69f7e12681067f88f28"

BUILDKIT_MAIN_APP = "bowlingbox"
# Tag v0.3.1, as pinned in the game's Cargo.toml
BUILDKIT_RUST_SRCREV = "41b12f9d1d86fe8420450b28e451810bd35b3e69"

PV = "2.0.0+git${SRCPV}"

inherit buildkit-rust-app

# The crates.io dependencies from Cargo.lock. Regenerate after Cargo.lock
# changes: scripts/update-crates.py (see the script for usage).
require ${BPN}-crates.inc
