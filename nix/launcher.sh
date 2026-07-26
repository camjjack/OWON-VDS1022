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

# The app reads/writes some files relative to its working directory
# (e.g. flash_txt/flashmemory.txt, and it creates params/, pref/, record/ there),
# so run from a writable, seeded working directory instead of the read-only store.
APPHOME="$STATE/home"
mkdir -p "$APPHOME"
for d in flash_txt initInfo; do
  [ -e "$APPDIR/$d" ] && cp -rn "$APPDIR/$d" "$APPHOME/" 2>/dev/null || true
done
chmod -R u+w "$APPHOME"
cd "$APPHOME"

# Java 8 only enables window translucency if the window manager advertises
# _NET_WM_WINDOW_OPACITY in the root _NET_SUPPORTED list. Minimal WMs and
# XWayland (Hyprland, sway, ...) omit it, so the app crashes during init with
# "TRANSLUCENT translucency is not supported". Advertise the atom if it's
# missing (harmless; the compositor either honours opacity or ignores it).
# Disable with OWON_NO_OPACITY_FIX=1.
if [ -n "${DISPLAY:-}" ] && [ -z "${OWON_NO_OPACITY_FIX:-}" ]; then
  supported=$(@xprop@/bin/xprop -root _NET_SUPPORTED 2>/dev/null | sed -n 's/^_NET_SUPPORTED(ATOM) = //p')
  case ",$supported," in
    *_NET_WM_WINDOW_OPACITY*|,,) : ;;  # already advertised, or no WM present
    *) @xprop@/bin/xprop -root -f _NET_SUPPORTED 32a \
         -set _NET_SUPPORTED "$supported, _NET_WM_WINDOW_OPACITY" 2>/dev/null || true ;;
  esac
fi

LAUNCHER=$(ls "$APPDIR"/plugins/org.eclipse.equinox.launcher_*.jar | head -n1)

exec "$JAVA" \
  -Djava.library.path="$LIBDIR" \
  -jar "$LAUNCHER" \
  -install "$APPDIR" \
  -configuration "$STATE/configuration" \
  -data "$STATE/workspace" \
  "$@"
