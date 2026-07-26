# OWON VDS1022 — Linux / Nix repackage (v1.1.7)

A clean, **Linux-only, Nix-based** repackage of the *official* OWON VDS1022(I)
oscilloscope software **v1.1.7**.

The official 1.1.7 release ships as a Windows installer bundling an Eclipse/Equinox
application, a Windows JRE, a native launcher and USB drivers. The Java application
itself (`com.owon.vds.*`, a Swing UI over an OSGi runtime) is fully cross-platform —
the *only* OS-specific pieces are the JRE, the `launcher.exe`, and the USB native
library. This repo keeps the official application **unmodified** and replaces those
three pieces:

| Windows original | Replaced with |
|---|---|
| bundled JRE 1.6 | Nix-provided Temurin 8 |
| `launcher.exe` + win32 Equinox launcher fragment | `bin/owon-vds1022` shell launcher (boots Equinox via `org.eclipse.equinox.launcher.Main`) |
| `LibusbJava.dll` + libusb-win32 driver | `libusbJava.so`, **compiled from source** against `libusb-compat` + a udev rule |

**This repo contains no OWON bytes.** The proprietary application payload is
downloaded from OWON's own server at build time (`nix/owon-payload.nix`, pinned by
hash) and the Windows-only parts are pruned in the build sandbox. Nothing proprietary
is redistributed here — only build instructions.

The `libusbJava.so` JNI shim is built from the Debian java-team
[`libusb-java`](https://salsa.debian.org/java-team/libusb-java) source (ZTEX 0.8) —
a single `LibusbJava.c` that OWON's bundled `ch.ntb.usb 0.5.9` calls. It is pinned
as a flake input (`flake.lock`) and compiled per-arch by Nix; no prebuilt binary is
checked in. (florentbr ships the *same* source; its prebuilt `.so` is just this file
compiled, which we verified byte-for-byte.)

## Requirements

A Linux system with Nix and flakes enabled (`experimental-features = nix-command flakes`).
Works on plain Nix (any distro) or NixOS. Supported: `x86_64`, `aarch64`, `armv7l`, `i686`.
The first build needs network access to fetch the OWON payload and the libusbJava
source (both then cached and pinned in `flake.lock`).

## Run / install

```sh
# Run once, no install — straight from GitHub:
nix run github:camjjack/owon-vds1022

# ...or from a local clone:
nix run .

# Install into a profile (adds desktop entry + icons):
nix profile install github:camjjack/owon-vds1022
```

**USB access:** the launcher runs as your user, so the scope needs a udev rule.
On kernel 6.x you also need to keep the `usb_serial_simple` module from grabbing
the scope — it has an "owon converter" entry that binds `5345:1234` as a serial
port on every (re-)enumeration, which blocks libusb and stalls the app during the
firmware-upload step of init.

- **NixOS** — use the module (installs the package, the udev rule, **and**
  blacklists `usb_serial_simple`). Add the input to your system flake:

  ```nix
  # flake.nix
  inputs.owon-vds1022.url = "github:camjjack/owon-vds1022";
  ```

  then in your configuration:

  ```nix
  {
    imports = [ owon-vds1022.nixosModules.default ];
    programs.owon-vds1022.enable = true;
    # programs.owon-vds1022.blacklistUsbSerial = false;  # opt out if needed
  }
  ```

- **Non-NixOS** — install the rule and blacklist the serial driver manually:

  ```sh
  sudo cp udev/70-owon-vds1022.rules /etc/udev/rules.d/
  sudo udevadm control --reload-rules && sudo udevadm trigger
  echo 'blacklist usb_serial_simple' | sudo tee /etc/modprobe.d/owon-vds1022.conf
  sudo modprobe -r usb_serial_simple    # unload it now (reboot also works)
  ```

Per-user state (Equinox cache, preferences, calibration) is written to
`$XDG_DATA_HOME/owon-vds1022` (default `~/.local/share/owon-vds1022`).

## Layout

```
udev/                70-owon-vds1022.rules
icons/               Application icons (from the open florentbr/OWON-VDS1022 repo)
nix/                 owon-payload.nix, libusbjava.nix, package.nix, module.nix, launcher.sh
flake.nix / flake.lock
```

Nothing proprietary is stored here. Both binary inputs are fetched at build time:

- **OWON app** — `nix/owon-payload.nix` downloads `OWON_VDS_C2_Setup.zip` from OWON
  (pinned by hash), unpacks the NSIS installer, and prunes the Windows-only parts.
- **libusbJava shim** — `nix/libusbjava.nix` compiles `LibusbJava.c` from the
  Debian java-team [`libusb-java`](https://salsa.debian.org/java-team/libusb-java)
  flake input (pinned in `flake.lock`).

## How it was built

`nix/owon-payload.nix` fetches OWON's zip, runs `7z` over the bundled
`OWON_VDS_C2_*_Setup.exe` (Nullsoft installer), and keeps only the cross-platform
Eclipse/Equinox application + FPGA firmware, dropping the bundled JRE, `launcher.exe`,
`uninst.exe`, the USB driver package, the `org.eclipse.equinox.launcher.win32.*`
fragment, and every `*.dll`. The `libusbJava.so` shim (`nix/libusbjava.nix`) compiles
the one JNI source file against the JDK's `jni.h` and `libusb-compat`; it matches the
app's bundled `ch.ntb.usb 0.5.9`, which calls `System.loadLibrary("usbJava")`.

> The OWON URL is unversioned ("latest"), so it is pinned by hash. If OWON updates it
> the build fails with a hash mismatch — re-verify the download and update the `hash`
> in `nix/owon-payload.nix` (`nix store prefetch-file --unpack=false <url>` prints it).

## Status / caveats

- Verified: the Equinox framework boots on Linux with Temurin 8, loads all bundles,
  loads the from-source `libusbJava.so`, and reaches USB device detection.
- The one thing that can only be confirmed with the physical device is live capture.
- Equinox 3.8 is happiest on **Java 8**; override the `javaRuntime` arg in
  `nix/package.nix` (and the `jdk` passed to `libusbjava` in `flake.nix`) if needed.

See [COPYRIGHT.md](COPYRIGHT.md) for licensing of the bundled components.
