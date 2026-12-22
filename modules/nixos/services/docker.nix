# Docker for long-running containers.
{
  config,
  lib,
  username,
  ...
}:

{
  options.local.docker.enable = lib.mkEnableOption "Docker, started at boot and pruned weekly";

  config = lib.mkIf config.local.docker.enable {
    virtualisation.docker = {
      enable = true;
      autoPrune = {
        enable = true;
        dates = "weekly";
      };
    };

    # Start at boot instead of on first use, so containers come back after a
    # reboot.
    systemd.services.docker.wantedBy = [ "multi-user.target" ];

    users.users.${username}.extraGroups = [ "docker" ];
  };
}
