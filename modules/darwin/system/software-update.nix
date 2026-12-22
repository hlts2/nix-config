# Full automatic updates (OS + security + App Store). On a server, pair it
# with `local.autologin` so reboots recover on their own.
{ config, lib, ... }:

{
  options.local.software-update.enable = lib.mkEnableOption "automatic macOS and App Store updates";

  config = lib.mkIf config.local.software-update.enable {
    system.defaults = {
      SoftwareUpdate.AutomaticallyInstallMacOSUpdates = true;

      CustomSystemPreferences = {
        "com.apple.SoftwareUpdate" = {
          AutomaticCheckEnabled = true;
          AutomaticDownload = 1;
          CriticalUpdateInstall = 1;
          ConfigDataInstall = 1;
        };
        "com.apple.commerce".AutoUpdate = true;
      };
    };
  };
}
