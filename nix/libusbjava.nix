{ lib
, stdenv
, pkg-config
, libusb-compat-0_1
  # Only used for its JNI headers (jni.h / jni_md.h); the JNI ABI is stable, so
  # any JDK works. Kept in sync with the runtime JDK by the caller.
, jdk
  # The Debian java-team "libusb-java" source tree (flake input), which contains
  # the single JNI wrapper LibusbJava.c that OWON's bundled ch.ntb.usb 0.5.9 calls.
, src
}:

stdenv.mkDerivation {
  pname = "libusbjava";
  version = "0.8+ztex20090101";

  inherit src;

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ libusb-compat-0_1 ];

  dontConfigure = true;

  # Compile just the JNI shim against the JDK headers and libusb-0.1 (compat).
  # Equivalent to florentbr's build script, but fully from source.
  buildPhase = ''
    runHook preBuild
    $CC -shared -fPIC -std=c99 -Wall \
      -I${jdk}/include -I${jdk}/include/linux \
      $(pkg-config --cflags libusb) \
      -Wl,-soname,libusbJava.so \
      -Wl,-rpath,${lib.makeLibraryPath [ libusb-compat-0_1 ]} \
      -o libusbJava.so \
      LibusbJava.c \
      $(pkg-config --libs libusb)
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm444 libusbJava.so $out/lib/libusbJava.so
    runHook postInstall
  '';

  meta = {
    description = "JNI shim (ch.ntb.usb / ZTEX libusb-java) providing libusbJava.so on Linux";
    homepage = "https://salsa.debian.org/java-team/libusb-java";
    license = lib.licenses.lgpl2Plus;
    platforms = lib.platforms.linux;
  };
}
