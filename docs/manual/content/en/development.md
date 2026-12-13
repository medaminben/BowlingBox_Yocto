---
title: Development
order: 5
summary: Connect to a running board over USB or Ethernet, copy a new app build, change settings live.
---

These steps need a development image: `debug-tweaks` and the `usb-gadget-net dropbear alsa-utils` line in `local.conf` ([Development settings](configuration.md#dev)).

## Connecting {#connect}

**Over the micro-USB cable.** Plug the Nano's micro-USB port into the PC. Once the board has booted, the PC sees a new network adapter (named like `enx02b0b0000002`) and gets 192.168.55.100. Then:

```
ssh root@192.168.55.1
```

The micro-USB port is also a power input. Powered from the PC's USB port, the board gets about 4.75 V and may throttle or reset under load. With a barrel-jack supply and the J48 jumper, the cable carries data only.

**Over Ethernet.** Plug the board into a router. It gets an address by DHCP; the router's device list shows it.

There is no password. On the PC, `sudo dmesg -w` while plugging the cable shows whether the adapter appears: `cdc_ncm`, and `Product: bowlingbox`. The product is the app's `KIOSK_NAME` as written in its `app.conf`; generated apps have lower-case names.

<p align="center">
  <img src="../../../images/diagrams/manual-development-network.svg" alt="USB adapter link between the PC and the Nano">
  <br>
  <sub><a href="../../../diagrams/manual-development-network.mmd">source</a></sub>
</p>

## Copying a new app build {#deploy}

Build only the app (see [A newer app commit](building.md#game)), then copy it. The commands use BowlingBox; put in your app's name and program. Stop the kiosk first: a game start right after the copy once reset a board on USB power.

```
B=build/nano/tmp/work/armv8a-poky-linux/bowlingbox/<version>/package/usr/bin/bowlingbox
ssh root@192.168.55.1 'systemctl stop kiosk; cp -n /usr/bin/bowlingbox /usr/bin/bowlingbox.orig; cat > /usr/bin/bowlingbox.new' < $B
ssh root@192.168.55.1 'chmod 755 /usr/bin/bowlingbox.new && mv /usr/bin/bowlingbox.new /usr/bin/bowlingbox && sync && systemctl start kiosk'
```

<p align="center">
  <img src="../../../images/diagrams/manual-development-deploy.svg" alt="Steps to copy a new game binary to the Nano">
  <br>
  <sub><a href="../../../diagrams/manual-development-deploy.mmd">source</a></sub>
</p>

Compare `md5sum` on both sides before the `mv` if the link is unsteady. Dropbear has no SFTP server, so plain `scp` fails; use `ssh ... cat` as above or `scp -O`.

## Changing a setting live {#live}

The root filesystem is writable. Edit a file, then restart the app:

```
ssh root@192.168.55.1
cp /etc/asound.conf /etc/asound.conf.good
vi /etc/asound.conf
systemctl restart kiosk
```

A change made this way is lost with the next card write. Put it into the layer too.

## Looking inside {#inspect}

| Question | Command on the board |
|---|---|
| Why did the app stop? | `journalctl -u kiosk -b` |
| How often did it restart? | `systemctl show kiosk -p NRestarts` |
| Did sound open? | `journalctl -u kiosk -b \| grep "sound disabled"` |
| Which buffer does the HDMI stream use? | `cat /proc/asound/card0/pcm3p/sub0/hw_params` |
| Is the stream running? | `cat /proc/asound/card0/pcm3p/sub0/status` |
| Test tone | `speaker-test -D default -c 2 -t sine -l 1` |
| Kernel messages, throttling | `dmesg \| grep -i "oc alarm"` |
| Input voltage (mV) | `cat /sys/bus/i2c/drivers/ina3221x/6-0040/iio:device0/in_voltage0_input` |

The journal is kept in RAM: it starts empty after every boot.

## Stopping the app {#stop}

`systemctl stop kiosk` stops the app and X; the screen shows the console. `systemctl start kiosk` starts them again.
