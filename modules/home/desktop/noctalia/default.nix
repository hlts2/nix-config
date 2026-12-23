{
  lib,
  pkgs,
  ...
}:

{
  config = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    xdg.configFile."noctalia/config.toml".source = ./config.toml;
  };
}
