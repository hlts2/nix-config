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

    services.displayManager.noctalia-greeter.enable = true;

    environment.systemPackages = with pkgs; [
      fuzzel
      xwayland-satellite
    ];
  };
}
