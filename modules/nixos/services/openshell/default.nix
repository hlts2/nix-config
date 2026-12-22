# NVIDIA OpenShell: sandbox runtime for agents (default-deny egress,
# credential injection by the supervisor, Landlock/seccomp confinement).
#
# The gateway runs as upstream's deploy/docker compose project (Docker compute
# driver), listening on 127.0.0.1:8080 without TLS or user auth. The CLI is
# pkgs/openshell.nix. Requires Docker >= 28.0 and Landlock ABI >= 3
# (Linux >= 6.2).
{
  config,
  pkgs,
  lib,
  ...
}:

let
  cfg = config.local.openshell;

  # The gateway checks that a sandbox bind-mount source exists in its own
  # filesystem before dockerd mounts it, so each source is also mounted
  # (read-only, same path) into the gateway container.
  composeOverride = (pkgs.formats.yaml { }).generate "docker-compose.override.yml" {
    services.gateway.volumes = map (path: {
      type = "bind";
      source = path;
      target = path;
      read_only = true;
    }) cfg.bindMountSources;
  };

  compose = "${pkgs.docker-compose}/bin/docker-compose -p openshell -f /etc/openshell/docker-compose.yml -f /etc/openshell/docker-compose.override.yml";
in
{
  options.local.openshell = {
    enable = lib.mkEnableOption "the OpenShell gateway (Docker driver) and CLI";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../../../../pkgs/openshell.nix { };
      readOnly = true;
      description = "The OpenShell CLI installed by this module, for services that drive the gateway.";
    };

    bindMountSources = lib.mkOption {
      type = lib.types.listOf lib.types.path;
      default = [ ];
      example = [ "/srv/agent-data" ];
      description = ''
        Host directories that sandboxes bind-mount through
        `--driver-config-json`. Each is made visible to the gateway container
        under the same path, and the gateway starts only once they are mounted.
        Bind mounts must also be enabled in gateway.toml.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    virtualisation.docker.enable = true;

    environment.etc."openshell/docker-compose.yml".source = ./docker-compose.yml;
    environment.etc."openshell/docker-compose.override.yml".source = composeOverride;
    environment.etc."openshell/gateway.toml".source = ./gateway.toml;

    environment.systemPackages = [ cfg.package ];

    systemd.services.openshell-gateway = {
      description = "OpenShell gateway (docker compose)";
      requires = [ "docker.service" ];
      after = [ "docker.service" ];
      wantedBy = [ "multi-user.target" ];
      unitConfig.RequiresMountsFor = cfg.bindMountSources;
      restartTriggers = [
        ./docker-compose.yml
        composeOverride
        ./gateway.toml
      ];
      serviceConfig = {
        ExecStart = "${compose} up --remove-orphans";
        ExecStop = "${compose} down";
        Restart = "on-failure";
        RestartSec = 10;
      };
    };
  };
}
