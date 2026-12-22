# Server power behavior: never sleep, recover unattended.
{ config, lib, ... }:

{
  options.local.power.enable = lib.mkEnableOption "always-on power settings for a server";

  config = lib.mkIf config.local.power.enable {
    power = {
      restartAfterFreeze = true;
      restartAfterPowerFailure = true;
      sleep = {
        computer = "never";
        display = 30;
        harddisk = "never";
      };
    };
  };
}
