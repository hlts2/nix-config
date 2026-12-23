# One switch for the whole category: every file here follows it.
{ lib, ... }:

{
  imports = [
    ./audio.nix
    ./niri.nix
    ./printing.nix
    ./input-method.nix
  ];

  options.local.desktop.enable = lib.mkEnableOption "the graphical desktop";
}
