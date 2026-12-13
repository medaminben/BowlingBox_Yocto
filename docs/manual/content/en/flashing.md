---
title: Flashing
order: 3
summary: Flash the bootloader once, make the SD card image, write and verify the card, first boot.
---

<p align="center">
  <img src="../../../images/diagrams/manual-flashing-steps.svg" alt="Flashing steps from the tegraflash archive to the written SD card">
  <br>
  <sub><a href="../../../diagrams/manual-flashing-steps.mmd">source</a></sub>
</p>

## Unpack the flash archive {#unpack}

On the PC, in the project folder:

```
T=$(readlink -f build/nano/tmp/deploy/images/jetson-nano-devkit/kiosk-image-jetson-nano-devkit.tegraflash.tar.gz)
rm -rf build/nano/flash && mkdir build/nano/flash && tar xzf $T -C build/nano/flash
```

The root filesystem is then `build/nano/flash/kiosk-image.ext4`.

## The bootloader, once per board {#qspi}

The bootloaders sit in QSPI flash on the Nano module and must match L4T R32.7.6. A board with older firmware shows no HDMI signal with this card.

1. Power the board off. Fit a jumper between FC REC and GND on the button header.
2. Connect the micro-USB port to the PC and power the board on. It starts in recovery mode; `lsusb` on the PC lists an NVIDIA device.
3. Flash, as root in the container, with the USB bus mounted:
   ```
   docker run --rm --privileged --user root --entrypoint bash \
       -v /dev/bus/usb:/dev/bus/usb -v "$PWD":"$PWD" -w "$PWD/build/nano/flash" \
       crops/poky:ubuntu-22.04 -c './doflash.sh --spi-only; rc=$?; chown -R 1000:1000 .; exit $rc'
   ```
4. Remove the jumper.

The flash picks the B01 device tree (`p3449-0000-b00`) by itself. Flash again only after a change to something that lives in QSPI, such as `KERNEL_ARGS`.

## The SD card image {#image}

```
docker run --rm -v "$PWD":"$PWD" crops/poky:ubuntu-22.04 --workdir="$PWD" bash scripts/make-sdcard-image.sh
```

This writes `build/nano/flash/<KIOSK_NAME>-nano-sdcard.img`, named by the app's `app.conf`: `bowlingbox-nano-sdcard.img` for BowlingBox. It is 15,840,000,000 bytes, a GPT with one partition. The file is sparse and takes only a few hundred MB on disk.

## Writing the card {#write}

This erases the card. Do it on the PC, not in the container.

1. Put the card in the reader and find it: `lsblk`. In the examples it is `/dev/sda`; use the name `lsblk` shows. A wrong name wipes another disk.
2. Check that the name is a device: `ls -l /dev/sda` must start with `b`. If it starts with `-`, see [A file instead of the card](troubleshooting.md#dev-file).
3. Write and verify in one go (the example writes BowlingBox's image; for another app, put its name in `IMG`):
   ```
   IMG=build/nano/flash/bowlingbox-nano-sdcard.img
   sudo dd if=$IMG of=/dev/sda bs=4M oflag=direct status=progress && sudo blockdev --flushbufs /dev/sda && sudo head -c 15840000000 /dev/sda | cmp - $IMG && echo IDENTICAL
   ```
   Writing takes about 11 minutes at 25 MB/s. Only `IDENTICAL` at the end means the card holds the image.

## First boot {#boot}

Put the card in the Nano, connect HDMI and power. Expected:

1. The NVIDIA logo.
2. The app's splash with an orange bar filling for about 5 seconds.
3. The app, fullscreen.

If the screen stays black or the app keeps restarting, see [Troubleshooting](troubleshooting.md).
