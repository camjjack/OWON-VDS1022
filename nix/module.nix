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
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];
    # Installs udev/rules.d/70-owon-vds1022.rules so the scope is accessible
    # to the logged-in user (TAG+="uaccess") without root.
    services.udev.packages = [ cfg.package ];
  };
}
