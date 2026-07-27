{ lib
, stdenv
, temurin-bin-8
  # The libusbJava.so JNI shim, built from source (see nix/libusbjava.nix).
, libusbjava
  # The official OWON app payload, fetched from OWON at build time
  # (see nix/owon-payload.nix). Not redistributed in this repo.
, owonPayload
  # Named so callPackage does not auto-fill it from pkgs.jdk (which is JDK 21).
  # Equinox 3.8 targets Java 8; override if you need a different runtime.
, javaRuntime ? temurin-bin-8
}:

let
  supportedSystems = [ "x86_64-linux" "aarch64-linux" "armv7l-linux" "i686-linux" ];
in
lib.throwIf (!lib.elem stdenv.hostPlatform.system supportedSystems)
  "owon-vds1022: unsupported system ${stdenv.hostPlatform.system}"

stdenv.mkDerivation {
  pname = "owon-vds1022";
  version = "1.1.7";

  # The repo root: icons/, udev/, nix/ (the OWON app itself is fetched, not here).
  src = ../.;

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    share=$out/share/owon-vds1022
    mkdir -p "$share"

    # Official OWON 1.1.7 application payload, fetched from OWON at build time.
    cp -r ${owonPayload}/. "$share/"
    chmod -R u+w "$share"   # store copies are read-only; we patch a jar below

    jar=${temurin-bin-8}/bin/jar
    javac=${temurin-bin-8}/bin/javac
    java=${temurin-bin-8}/bin/java

    # Patch a deadlock in the app: NoticeDialog.nofading disposes the init popup
    # inside a synchronized(this) block on a background thread. Off-EDT dispose
    # does invokeAndWait, and the EDT's removeNotify (input-method teardown) needs
    # that same monitor -> the whole EDT deadlocks and the UI freezes. Neutralise
    # the method (drops the cosmetic "initializing" notice; removes the deadlock).
    # BCEL ships inside the JDK, so no external dependency is needed.
    mkdir -p _tools
    "$javac" -d _tools nix/NoOpMethods.java
    noticeClass=com/owon/uppersoft/vds/ui/prompt/NoticeDialog.class
    fjar="$share/plugins/com.owon.vds.foundation_1.0.0.jar"
    mkdir -p _patch && ( cd _patch && "$jar" xf "$fjar" "$noticeClass" )
    "$java" -cp _tools NoOpMethods "_patch/$noticeClass" nofading
    ( cd _patch && "$jar" uf "$fjar" "$noticeClass" )

    # Linux libusb JNI shim, built from source (Debian java-team libusb-java).
    # OWON's bundled ch.ntb.usb 0.5.9 loads it via System.loadLibrary("usbJava").
    mkdir -p "$share/lib"
    cp ${libusbjava}/lib/libusbJava.so "$share/lib/"

    # Bootclasspath shim: neutralises the app's unsupported window-translucency
    # calls, which crash device init on XWayland/minimal WMs. See AWTUtilities.java.
    mkdir -p _shimcls
    "$javac" -d _shimcls nix/AWTUtilities.java
    "$jar" cf "$share/lib/awtutil-shim.jar" -C _shimcls .

    # Launcher (substitute real store paths into the template).
    mkdir -p "$out/bin"
    substitute ${./launcher.sh} "$out/bin/owon-vds1022" \
      --replace-fail '@appdir@' "$share" \
      --replace-fail '@java@' '${javaRuntime}'
    chmod +x "$out/bin/owon-vds1022"
    patchShebangs "$out/bin/owon-vds1022"

    # udev rule (consumed by the NixOS module via services.udev.packages).
    install -Dm644 udev/70-owon-vds1022.rules \
      "$out/lib/udev/rules.d/70-owon-vds1022.rules"

    # Desktop entry + icons.
    install -Dm644 /dev/stdin "$out/share/applications/owon-vds1022.desktop" <<EOF
    [Desktop Entry]
    Type=Application
    Name=OWON VDS1022
    GenericName=Oscilloscope
    Comment=Software for the OWON VDS1022/VDS1022I USB oscilloscope
    Exec=owon-vds1022
    Icon=owon-vds1022
    Terminal=false
    Categories=Utility;Electronics;Engineering;
    StartupWMClass=com-owon-vds-tiny-Main
    EOF

    for f in icons/icon-*.png; do
      px=$(echo "$f" | sed -E 's/.*icon-([0-9]+)\.png/\1/')
      install -Dm644 "$f" "$out/share/icons/hicolor/''${px}x''${px}/apps/owon-vds1022.png"
    done
    [ -f icons/icon.svg ] && install -Dm644 icons/icon.svg \
      "$out/share/icons/hicolor/scalable/apps/owon-vds1022.svg" || true

    runHook postInstall
  '';

  meta = {
    description = "Linux repackage of the official OWON VDS1022 oscilloscope software (v1.1.7)";
    longDescription = ''
      Runs the unmodified official OWON VDS1022(I) 1.1.7 Eclipse/Equinox application
      on a standard JRE, wired to a from-source Linux libusb JNI shim. No Windows JRE,
      launcher, or drivers required.
    '';
    homepage = "https://github.com/camjjack/owon-vds1022";
    license = lib.licenses.unfree; # OWON proprietary application; see COPYRIGHT.md
    platforms = supportedSystems;
    mainProgram = "owon-vds1022";
    sourceProvenance = [ lib.sourceTypes.binaryBytecode ];
  };
}
