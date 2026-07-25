{
  description = "Linux (Nix) repackage of the official OWON VDS1022(I) oscilloscope software v1.1.7";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Debian java-team "libusb-java" (ZTEX 0.8) — source of the LibusbJava.c JNI
    # shim that OWON's bundled ch.ntb.usb 0.5.9 calls. Built from source; no
    # prebuilt .so is checked in. Pinned via flake.lock.
    libusb-java = {
      url = "git+https://salsa.debian.org/java-team/libusb-java.git";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, libusb-java }:
    let
      supportedSystems = [ "x86_64-linux" "aarch64-linux" "armv7l-linux" "i686-linux" ];
      # Import nixpkgs allowing just this one unfree package (OWON's proprietary
      # app), so `nix run .` / `nix build .` work without NIXPKGS_ALLOW_UNFREE or
      # --impure. Everything else stays free.
      forAllSystems = f: nixpkgs.lib.genAttrs supportedSystems
        (system: f (import nixpkgs {
          inherit system;
          config.allowUnfreePredicate = pkg:
            nixpkgs.lib.hasPrefix "owon-vds1022" (nixpkgs.lib.getName pkg);
        }));
    in
    {
      packages = forAllSystems (pkgs: rec {
        libusbjava = pkgs.callPackage ./nix/libusbjava.nix {
          src = libusb-java;
          jdk = pkgs.temurin-bin-8;
        };
        owonPayload = pkgs.callPackage ./nix/owon-payload.nix { };
        owon-vds1022 = pkgs.callPackage ./nix/package.nix { inherit libusbjava owonPayload; };
        default = owon-vds1022;
      });

      apps = forAllSystems (pkgs: rec {
        owon-vds1022 = {
          type = "app";
          program = "${self.packages.${pkgs.stdenv.hostPlatform.system}.default}/bin/owon-vds1022";
        };
        default = owon-vds1022;
      });

      nixosModules.default = import ./nix/module.nix { inherit self; };
      nixosModules.owon-vds1022 = self.nixosModules.default;

      formatter = forAllSystems (pkgs: pkgs.nixpkgs-fmt);
    };
}
