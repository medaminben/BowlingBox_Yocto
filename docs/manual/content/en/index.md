---
title: Welcome
order: 1
summary: What BowlingBox Yocto is, what you need, and where to find each topic.
---

## BowlingBox Yocto

BowlingBox Yocto is a small Linux system for the Jetson Nano Developer Kit, built with Yocto. When the board is switched on, it shows a splash picture for a few seconds and then starts one app fullscreen. There is no login and no desktop.

The board part, `meta-jetson-kiosk`, names no app. Each app sits in its own layer and must meet the kiosk contract ([Adding an app](add-an-app.md)). The first app is the BowlingBox game, in `meta-bowlingbox`; the build uses it unless you pick another, and this manual uses it as the example.

This manual is for people who build the image, put it on a board, or work on it. It has these pages:

- [Welcome](index.md), this page.
- [Building](building.md): the build machine, the QEMU image and the Nano image.
- [Flashing](flashing.md): the bootloader, the SD card, the first boot.
- [Configuration](configuration.md): every setting of the project and the files it puts on the board.
- [Development](development.md): working on a running board over the USB cable.
- [Adding an app](add-an-app.md): the kiosk contract, `new-app.sh`, and an app's dependencies.
- [Troubleshooting](troubleshooting.md): what went wrong so far, and what to do about it.

## What you need {#needs}

- A Linux PC (or WSL2) with Docker and at least 16 GB of RAM. The QEMU and Nano builds together took about 40 GB of disk with `rm_work` on; keep 50 GB free.
- A Jetson Nano Developer Kit with the B01 carrier board and a microSD card of 16 GB or more.
- A microSD card reader.
- A micro-USB data cable, for the bootloader flash and for development.
- A 5 V 4 A power supply with a barrel plug, and a jumper for J48. The board runs from micro-USB too, but slows down under load. See [Power](troubleshooting.md#power).
- A second jumper, between FC REC and GND, to put the board in recovery mode for the one-time bootloader flash ([Flashing](flashing.md#qspi)).
- An HDMI screen with speakers, and a keyboard.

## Using the board {#use}

Switch it on. After the NVIDIA logo and about 5 seconds of the splash, the app starts. With BowlingBox:

<p align="center">
  <img src="../../../images/diagrams/manual-index-lifecycle.svg" alt="What the screen shows from power on to the game, and the Esc menu">
  <br>
  <sub><a href="../../../diagrams/manual-index-lifecycle.mmd">source</a></sub>
</p>

| Key | In the game |
|---|---|
| Esc or Ctrl+Q | Opens the dialog to shut down or restart the board |
| S, R, Esc in that dialog | Shut down, restart, cancel |

The other game keys are in the game's own manual.
