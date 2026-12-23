{
  lib,
  pkgs,
  ...
}:

{
  config = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    home.file."Pictures/Wallpapers".source = ./images;
  };
}
