# Copyright & licensing

This repository is a **repackaging** for Linux/Nix. It contains third-party
components under their own licenses:

- **OWON VDS1022 application** — the official OWON VDS1022(I) v1.1.7 software
  (Eclipse/Equinox bundles `com.owon.vds.*`, plus FPGA firmware).
  © Fujian Lilliput Optoelectronics Technology Co., Ltd. Proprietary; **not
  redistributed in this repository** — it is downloaded from OWON's own server at
  build time (`nix/owon-payload.nix`). All rights remain with OWON.
- **Eclipse Equinox / core runtime bundles** (`org.eclipse.*`) — Eclipse Public
  License 1.0.
- **`libusbJava.so`** — built from source at package time from the Debian java-team
  [`libusb-java`](https://salsa.debian.org/java-team/libusb-java) project (ZTEX 0.8;
  LGPL-2.1+). Pinned as a flake input; no binary is checked into this repo. florentbr's
  project builds the identical source.
- **Bundled libraries** — gson (Apache-2.0), jxl (LGPL), RXTXcomm (LGPL),
  ch.ntb.usb (LGPL), JNA (Apache-2.0 / LGPL).
- **Nix packaging, launcher, udev rule, docs** — the only original work here;
  provided as-is.

The packaging carries no warranty. See each upstream project for full terms.
