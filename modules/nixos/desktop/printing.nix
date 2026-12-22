{ config, lib, ... }:

{
  config = lib.mkIf config.local.desktop.enable {
    services.printing.enable = true;
  };
}
