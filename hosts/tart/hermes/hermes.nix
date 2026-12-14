# Hermes Agent's messaging gateway (Slack) in an OpenShell sandbox.
#
# hermes-sandbox.service reconciles the sandbox at boot and on every rebuild:
# provider profiles, policy and the sandbox itself come from this directory.
# The API key and Slack tokens are registered by hand once (docs/tart-hermes.md)
# and stay in the gateway; inside the sandbox Hermes only sees placeholders.
{
  config,
  pkgs,
  inputs,
  username,
  ...
}:

let
  # Bind-mounted as /opt/data (HERMES_HOME): virtiofs from the macmini's
  # ~/tart-shared/hermes-home, so Hermes' state outlives the sandbox and VM.
  dataDir = "/mnt/shared/hermes-home";

  # Coding agents Hermes delegates to, on the sandbox's PATH. The sandbox sees
  # the VM's /nix/store read-only, so they follow flake.lock like the VM.
  tools = pkgs.buildEnv {
    name = "hermes-sandbox-tools";
    paths = with inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}; [ claude-code ];
  };

  reconcile = pkgs.writeShellApplication {
    name = "hermes-sandbox";
    runtimeInputs = [
      config.local.openshell.package
      pkgs.coreutils
      pkgs.curl
      config.virtualisation.docker.package
    ];
    text = builtins.readFile ./hermes-sandbox.sh;
  };
in
{
  local.openshell.bindMountSources = [
    dataDir
    "/nix/store"
  ];

  systemd.services.hermes-sandbox = {
    description = "Hermes Agent in an OpenShell sandbox";
    requires = [ "openshell-gateway.service" ];
    after = [
      "openshell-gateway.service"
      "network-online.target"
    ];
    wants = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];

    environment = {
      # Bumping the tag: re-check the Python path in ./openshell (policy.yaml).
      IMAGE = "docker.io/nousresearch/hermes-agent:v1.0.0";
      PROFILES_DIR = "${./openshell/profiles}";
      DOCKERFILE = "${./openshell/Dockerfile}";
      TOOLS = "${tools}";
      POLICY = "${./openshell/policy.yaml}";
      CONFIG = "${./config.yaml}";
      PROVIDERS = "relax slack claude";
      # Not secret, but personal (user and channel IDs): kept out of git in
      # /var/lib/hermes-sandbox/settings.env and passed through when set.
      PASS_ENV = "SLACK_ALLOWED_USERS SLACK_HOME_CHANNEL";
      DATA_DIR = dataDir;
    };

    unitConfig.RequiresMountsFor = dataDir;

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      User = username;
      ExecStart = "${reconcile}/bin/hermes-sandbox";
      StateDirectory = "hermes-sandbox";
      EnvironmentFile = "-/var/lib/hermes-sandbox/settings.env";
    };
  };
}
