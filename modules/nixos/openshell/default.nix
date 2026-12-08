# NVIDIA OpenShell: sandbox runtime for agents (default-deny egress,
# credential injection by the supervisor, Landlock/seccomp confinement).
#
# The gateway runs as upstream's deploy/docker compose project (Docker compute
# driver), listening on 127.0.0.1:8080 without TLS or user auth. The CLI is the
# static musl release binary. Requires Docker >= 28.0 and Landlock ABI >= 3
# (Linux >= 6.2).
{
  config,
  pkgs,
  lib,
  ...
}:

let
  cfg = config.local.openshell;
  version = "0.1.11";

  # Release tarball hashes per architecture, from the release's
  # openshell-checksums-sha256.txt. Update together with `version`.
  cliHashes = {
    aarch64 = "sha256-0ap9xMcpykDuzgSRQFEgxUW8PiMVBiOnbFOsNxHgB7g=";
    x86_64 = "sha256-LpZ8JTs9zRouikbR+6hyBOR5WcOvpL6lvVPUjldIHAA=";
  };

  openshell-cli = pkgs.stdenvNoCC.mkDerivation {
    pname = "openshell";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/ai-openshell/openshell/releases/download/v${version}/openshell-${cfg.arch}-unknown-linux-musl.tar.gz";
      hash = cliHashes.${cfg.arch};
    };
    sourceRoot = ".";
    installPhase = ''
      install -Dm755 openshell $out/bin/openshell
    '';
  };

  compose = "${pkgs.docker-compose}/bin/docker-compose -p openshell -f /etc/openshell/docker-compose.yml";
in
{
  options.local.openshell = {
    enable = lib.mkEnableOption "the OpenShell gateway (Docker driver) and CLI";

    arch = lib.mkOption {
      type = lib.types.enum [
        "aarch64"
        "x86_64"
      ];
      example = "aarch64";
      description = "CPU architecture of the OpenShell CLI release binary.";
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = openshell-cli;
      readOnly = true;
      description = "The OpenShell CLI installed by this module, for services that drive the gateway.";
    };
  };

  config = lib.mkIf cfg.enable {
    virtualisation.docker.enable = true;

    environment.etc."openshell/docker-compose.yml".source = ./docker-compose.yml;
    environment.etc."openshell/gateway.toml".source = ./gateway.toml;

    environment.systemPackages = [ cfg.package ];

    systemd.services.openshell-gateway = {
      description = "OpenShell gateway (docker compose)";
      requires = [ "docker.service" ];
      after = [ "docker.service" ];
      wantedBy = [ "multi-user.target" ];
      restartTriggers = [
        ./docker-compose.yml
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
