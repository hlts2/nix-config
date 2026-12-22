# ThinkPad X1: GNOME laptop.
{ username, ... }:

{
  imports = [ ./hardware-configuration.nix ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "x1";
  networking.networkmanager.enable = true;

  i18n.defaultLocale = "ja_JP.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "ja_JP.UTF-8";
    LC_IDENTIFICATION = "ja_JP.UTF-8";
    LC_MEASUREMENT = "ja_JP.UTF-8";
    LC_MONETARY = "ja_JP.UTF-8";
    LC_NAME = "ja_JP.UTF-8";
    LC_NUMERIC = "ja_JP.UTF-8";
    LC_PAPER = "ja_JP.UTF-8";
    LC_TELEPHONE = "ja_JP.UTF-8";
    LC_TIME = "ja_JP.UTF-8";
  };

  # JIS keyboard.
  services.xserver.xkb = {
    layout = "jp";
    variant = "";
  };

  local.desktop.enable = true;

  services.openssh.enable = true;

  users.users.${username} = {
    description = username;
    extraGroups = [ "networkmanager" ];
  };

  nixpkgs.config.allowUnfree = true;

  system.stateVersion = "25.11";
}
