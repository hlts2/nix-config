{
  config,
  pkgs,
  lib,
  ...
}:

{
  config = lib.mkIf config.local.desktop.enable {
    programs.niri = {
      enable = true;
      package = pkgs.niri;
    };

    programs.noctalia = {
      enable = true;
      systemd.enable = true;
      recommendedServices.enable = true;
    };

    services.displayManager.noctalia-greeter.enable = true;
    services.gvfs.enable = true;

    environment.systemPackages = with pkgs; [
      fuzzel
      nautilus
      wl-clipboard
      xwayland-satellite
    ];
  };
}
