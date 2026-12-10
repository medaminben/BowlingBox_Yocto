# Security policy

## Supported versions

Only `main` gets security fixes. There are no releases yet; build from the latest `main`.

## Development images are open

The default configuration builds a development image (`conf-templates/local.conf.append`):

- `debug-tweaks`: root logs in with no password;
- `dropbear` and `usb-gadget-net`: SSH as root over the USB cable (192.168.55.1) and over
  Ethernet (DHCP).

Anyone who can reach the board over Ethernet can log in as root. Do not connect a development
image to a network you do not trust. For a board in public use, remove both lines before you
build, as the comments in `local.conf.append` say. Reports that only restate this are not
vulnerabilities.

## Reporting a vulnerability

Please do not open a public issue for security problems. Report them privately through GitHub:
open the [Security tab](https://github.com/medaminben/BowlingBox_Yocto/security) and choose
**Report a vulnerability**
([direct link](https://github.com/medaminben/BowlingBox_Yocto/security/advisories/new)).

Include what is affected, how to reproduce it, and what an attacker could do with it. Leave out
your board's serial number, MAC addresses and other IDs. You should get an answer within a week.
Once a fix is merged, the advisory is published and you are credited unless you prefer not to be.

## Scope

In scope:
- the layers in this repo (`meta-jetson-kiosk`, `meta-bowlingbox`) and what they put on the
  image: the kiosk session, the USB network gadget, the splash service;
- the scripts in `scripts/`, which clone repositories and run on the developer's machine;
- the CI workflow in `.github/workflows/`;
- `scripts/check-no-ids.sh`, if it lets a board or owner ID through.

Problems in poky, meta-tegra, meta-lts-mixins, NVIDIA's L4T or an app belong with their
maintainers. If this repo pins a vulnerable commit of one of them, do report that here.
