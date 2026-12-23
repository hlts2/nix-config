{ lib, pkgs, ... }:

{
  xdg.configFile."niri/config.kdl" = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    source = ./config.kdl;
  };
}
