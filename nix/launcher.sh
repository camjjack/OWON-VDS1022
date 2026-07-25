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

LAUNCHER=$(ls "$APPDIR"/plugins/org.eclipse.equinox.launcher_*.jar | head -n1)

exec "$JAVA" \
  -Djava.library.path="$LIBDIR" \
  -jar "$LAUNCHER" \
  -install "$APPDIR" \
  -configuration "$STATE/configuration" \
  -data "$STATE/workspace" \
  "$@"
