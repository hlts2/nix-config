# One switch for the whole category: every file here follows it.
{ lib, ... }:

{
  imports = [
    ./audio.nix
    ./fonts.nix
    ./input-method.nix
    ./niri.nix
    ./printing.nix
  ];

  options.local.desktop.enable = lib.mkEnableOption "the graphical desktop";
}
