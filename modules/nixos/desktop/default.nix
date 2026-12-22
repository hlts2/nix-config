# One switch for the whole category: every file here follows it.
{ lib, ... }:

{
  imports = [
    ./audio.nix
    ./gnome.nix
    ./printing.nix
  ];

  options.local.desktop.enable = lib.mkEnableOption "the graphical desktop";
}
