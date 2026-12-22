# Homebrew bootstrap for macOS hosts.
#
# Two layers are involved:
#   * nix-homebrew  : installs Homebrew itself and pins the taps to flake inputs
#   * nix-darwin    : renders a Brewfile and runs `brew bundle` on activation
#
# This module owns the plumbing of both; hosts only declare *what* to install
# (`homebrew.casks` / `homebrew.brews`).
{
  config,
  lib,
  inputs,
  username,
  ...
}:

{
  imports = [ inputs.nix-homebrew.darwinModules.nix-homebrew ];

  options.local.homebrew.enable = lib.mkEnableOption "Homebrew, with taps pinned to flake inputs";

  config = lib.mkIf config.local.homebrew.enable {
    # Install and own the Homebrew prefix, with taps pinned to flake inputs so
    # `brew` cannot mutate them behind Nix's back.
    nix-homebrew = {
      enable = true;
      user = username;
      taps = {
        "homebrew/homebrew-core" = inputs.homebrew-core;
        "homebrew/homebrew-cask" = inputs.homebrew-cask;
      };
      mutableTaps = false;
      autoMigrate = true;
    };

    homebrew = {
      enable = true;

      onActivation = {
        autoUpdate = true;
        cleanup = "zap";
        upgrade = true;
      };

      # Keep the Brewfile taps in sync so `brew bundle cleanup` never untaps
      # Nix-managed taps.
      taps = builtins.attrNames config.nix-homebrew.taps;
    };
  };
}
