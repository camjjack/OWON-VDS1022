{ lib
, stdenv
, fetchurl
, unzip
, p7zip
}:

let
  # Official OWON download. This is an unversioned "latest" URL, pinned by hash:
  # if OWON updates it, the build fails with a hash mismatch — download it,
  # re-verify it is the expected VDS1022 release, and update `hash` below.
  #   nix store prefetch-file --unpack=false <url>   # prints the SRI hash
  zip = fetchurl {
    url = "https://files.owon.com.cn/software/pc/OWON_VDS_C2_Setup.zip";
    hash = "sha256-k7ISkeGA7DY1RX4Bcv49Y/M7wYnmCmNZ2RKyHRZTRkk=";
  };
in
stdenv.mkDerivation {
  pname = "owon-vds1022-payload";
  version = "1.1.7";

  dontUnpack = true;

  nativeBuildInputs = [ unzip p7zip ];

  # The zip holds a Nullsoft (NSIS) installer; extract it and keep only the
  # cross-platform Eclipse/Equinox application (pure Java + FPGA firmware).
  buildPhase = ''
    runHook preBuild

    unzip -q ${zip} -d _zip
    exe=$(find _zip -iname 'OWON_VDS_C2_*_Setup.exe' | head -n1)
    [ -n "$exe" ] || { echo "error: OWON installer .exe not found in zip"; exit 1; }

    7z x -y -o_nsis "$exe" >/dev/null

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    cp -r _nsis/plugins _nsis/configuration _nsis/fpga "$out/"
    cp -r _nsis/docs "$out/" 2>/dev/null || true
    cp _nsis/.eclipseproduct _nsis/artifacts.xml "$out/"

    # Seed dirs the app reads/writes relative to its working directory
    # (e.g. flash_txt/ holds init.txt and receives flashmemory.txt backups).
    cp -r _nsis/flash_txt _nsis/initInfo "$out/" 2>/dev/null || true

    # Drop Windows-only pieces: the native launcher fragment and every DLL
    # (the bundled Windows JRE and launcher.exe are already outside plugins/).
    rm -rf "$out"/plugins/org.eclipse.equinox.launcher.win32.*
    find "$out/plugins" -iname '*.dll' -delete

    runHook postInstall
  '';

  meta = {
    description = "Official OWON VDS1022(I) 1.1.7 application payload, fetched from OWON and pruned for Linux";
    homepage = "https://www.owon.com.hk/products_owon_vds_series_pc_oscilloscope";
    license = lib.licenses.unfree; # OWON proprietary; fetched, never redistributed here
    sourceProvenance = [ lib.sourceTypes.binaryBytecode ];
    platforms = lib.platforms.linux;
  };
}
