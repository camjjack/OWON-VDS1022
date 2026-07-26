#!/usr/bin/env bash
# Launcher for the OWON VDS1022 oscilloscope software (official 1.1.7),
# running the Eclipse/Equinox application on a stock JRE + the Linux libusb JNI shim.
set -euo pipefail

APPDIR="@appdir@"        # read-only install area in the Nix store (holds plugins/, fpga/, ...)
LIBDIR="@appdir@/lib"    # native libusbJava.so lives here
JAVA="@java@/bin/java"

# Equinox writes its bundle cache and this app writes preferences/calibration,
# so point the configuration + workspace at a writable per-user location.
STATE="${XDG_DATA_HOME:-$HOME/.local/share}/owon-vds1022"
mkdir -p "$STATE/configuration" "$STATE/workspace"

# The config.ini is static (uses platform:/base URLs, no absolute paths); refresh it each run.
cp -f "$APPDIR/configuration/config.ini" "$STATE/configuration/config.ini"

# The app reads and writes many files relative to its working directory (e.g.
# fpga/, flash_txt/flashmemory.txt) and creates dirs there (configuration/,
# params/, pref/, record/). Mirror the read-only install tree into a writable
# per-user working dir: symlink resource dirs, keep the written-to ones as real
# copies, and leave app-created dirs for the app to make.
APPHOME="$STATE/home"
mkdir -p "$APPHOME"

# Dirs the app writes into: seed once as real, writable copies.
for d in flash_txt initInfo; do
  if [ ! -e "$APPHOME/$d" ] && [ -e "$APPDIR/$d" ]; then
    cp -r "$APPDIR/$d" "$APPHOME/$d"
    chmod -R u+w "$APPHOME/$d"
  fi
done

# Everything else (fpga/, docs/, ...): symlink so cwd-relative reads resolve.
# Skip the writable/app-created dirs so they stay real and writable.
for entry in "$APPDIR"/*; do
  name=${entry##*/}
  case "$name" in
    flash_txt|initInfo|configuration) continue ;;
  esac
  [ -e "$APPHOME/$name" ] || ln -sfn "$entry" "$APPHOME/$name"
done

cd "$APPHOME"

LAUNCHER=$(ls "$APPDIR"/plugins/org.eclipse.equinox.launcher_*.jar | head -n1)

# The app uses uniform window opacity for cosmetic fade dialogs, which throws on
# XWayland/minimal WMs (Hyprland, sway, ...) and aborts device init. A shim on
# the boot classpath replaces com.sun.awt.AWTUtilities to swallow those
# unsupported-translucency errors. See nix/AWTUtilities.java.
exec "$JAVA" \
  -Xbootclasspath/p:"$APPDIR/lib/awtutil-shim.jar" \
  -Djava.library.path="$LIBDIR" \
  -jar "$LAUNCHER" \
  -install "$APPDIR" \
  -configuration "$STATE/configuration" \
  -data "$STATE/workspace" \
  "$@"
