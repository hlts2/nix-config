# Personal macOS preferences: appearance, keyboard, Dock, Finder, trackpad.
{ config, lib, ... }:

{
  options.local.defaults.enable = lib.mkEnableOption "personal macOS preferences";

  config = lib.mkIf config.local.defaults.enable {
    system.defaults = {
      NSGlobalDomain = {
        AppleShowAllExtensions = true;
        AppleInterfaceStyle = "Dark";
        KeyRepeat = 2;
        InitialKeyRepeat = 15;
      };

      dock = {
        autohide = true;
        show-recents = false;
        tilesize = 48;
      };

      finder = {
        AppleShowAllExtensions = true;
        ShowPathbar = true;
        FXEnableExtensionChangeWarning = false;
      };

      trackpad = {
        Clicking = true;
        TrackpadRightClick = true;
      };
    };
  };
}
