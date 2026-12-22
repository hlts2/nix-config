# Key-only SSH for hosts that are administered remotely.
{ config, lib, ... }:

{
  options.local.ssh.enable = lib.mkEnableOption "the OpenSSH server, without root or password logins";

  config = lib.mkIf config.local.ssh.enable {
    services.openssh = {
      enable = true;
      settings = {
        PermitRootLogin = "no";
        PasswordAuthentication = false;
      };
    };
  };
}
