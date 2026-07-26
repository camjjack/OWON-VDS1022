{ self }:
{ config, lib, pkgs, ... }:

let
  cfg = config.programs.owon-vds1022;
  pkg = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{
  options.programs.owon-vds1022 = {
    enable = lib.mkEnableOption "the OWON VDS1022 oscilloscope software";
    package = lib.mkOption {
      type = lib.types.package;
      default = pkg;
      defaultText = lib.literalExpression "owon-vds1022 flake package";
      description = "The owon-vds1022 package to use.";
    };
    blacklistUsbSerial = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Blacklist the {command}`usb_serial_simple` kernel module. On kernel 6.x it
        has an "owon converter" entry that binds the VDS1022 (5345:1234) as a serial
        port on every (re-)enumeration — including the firmware-upload re-enumeration
        during init — which blocks libusb and stalls the app mid-connect. The scope
        is driven purely over libusb, so the serial driver is never wanted here.
        Disable only if you rely on usb_serial_simple for other devices.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];
    # Installs udev/rules.d/70-owon-vds1022.rules so the scope is accessible
    # to the logged-in user (TAG+="uaccess") without root.
    services.udev.packages = [ cfg.package ];
    # Stop the kernel serial driver from grabbing the scope (see option above).
    boot.blacklistedKernelModules =
      lib.optional cfg.blacklistUsbSerial "usb_serial_simple";
  };
}
