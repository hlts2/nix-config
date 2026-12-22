# Tart (Apple Virtualization.framework VM runner) as a nix-darwin module.
#
# Installs tart and, for each declared VM, generates a per-user LaunchAgent that
# clones the image on first boot, applies the hardware settings and keeps the VM
# running headless. Tart needs a logged-in GUI session (Virtualization.framework
# is not available to system daemons), so hosts enabling this should also set
# `system.defaults.loginwindow.autoLoginUser`.
{
  config,
  pkgs,
  lib,
  username,
  ...
}:

let
  cfg = config.local.tart;
  # A null package means "use whatever tart is on PATH" (e.g. a Homebrew
  # install), which is useful while the nixpkgs build is broken.
  tart = if cfg.package == null then "tart" else lib.getExe' cfg.package "tart";

  vmModule = {
    options = {
      image = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "ghcr.io/cirruslabs/macos-sequoia-base:latest";
        description = ''
          OCI reference (or local VM name) to clone from when the VM does not
          exist yet. null means the VM is created manually; the agent then only
          runs an already existing VM.
        '';
      };

      autoStart = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Start (and keep alive) this VM through a LaunchAgent.";
      };

      headless = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Run with --no-graphics (required for a headless server).";
      };

      cpu = lib.mkOption {
        type = lib.types.nullOr lib.types.ints.positive;
        default = null;
        description = "Number of vCPUs (`tart set --cpu`).";
      };

      memory = lib.mkOption {
        type = lib.types.nullOr lib.types.ints.positive;
        default = null;
        example = 8192;
        description = "Memory in MiB (`tart set --memory`).";
      };

      diskSize = lib.mkOption {
        type = lib.types.nullOr lib.types.ints.positive;
        default = null;
        example = 100;
        description = "Disk size in GiB (`tart set --disk-size`). Can only grow.";
      };

      net = lib.mkOption {
        type = lib.types.enum [
          "nat"
          "bridged"
          "softnet"
        ];
        default = "nat";
        description = "Networking mode. `bridged` uses `bridgedInterface`.";
      };

      bridgedInterface = lib.mkOption {
        type = lib.types.str;
        default = "en0";
        description = "Host interface used when net = \"bridged\".";
      };

      rosetta = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "rosetta";
        description = "Expose Rosetta to a Linux guest under this tag.";
      };

      directories = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule {
            options = {
              path = lib.mkOption {
                type = lib.types.str;
                description = "Host path to share into the guest.";
              };
              readOnly = lib.mkOption {
                type = lib.types.bool;
                default = false;
                description = "Mount the share read-only.";
              };
            };
          }
        );
        default = { };
        example = {
          work.path = "/Users/hlts2/src";
        };
        description = "Directories shared with the guest (`tart run --dir`).";
      };

      extraRunFlags = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [ "--vnc-experimental" ];
        description = "Extra flags appended to `tart run`.";
      };
    };
  };

  mkRunScript =
    name: vm:
    let
      runFlags =
        lib.optional vm.headless "--no-graphics"
        ++ lib.optional (vm.net == "bridged") "--net-bridged=${vm.bridgedInterface}"
        ++ lib.optional (vm.net == "softnet") "--net-softnet"
        ++ lib.optional (vm.rosetta != null) "--rosetta=${vm.rosetta}"
        ++ lib.mapAttrsToList (
          tag: dir: "--dir=${tag}:${dir.path}${lib.optionalString dir.readOnly ":ro"}"
        ) vm.directories
        ++ vm.extraRunFlags;

      setFlags =
        lib.optional (vm.cpu != null) "--cpu ${toString vm.cpu}"
        ++ lib.optional (vm.memory != null) "--memory ${toString vm.memory}"
        ++ lib.optional (vm.diskSize != null) "--disk-size ${toString vm.diskSize}";
    in
    pkgs.writeShellScript "tart-${name}" ''
      set -euo pipefail
      export TART_HOME=${lib.escapeShellArg cfg.home}
      mkdir -p "$TART_HOME" ${lib.escapeShellArg cfg.logDir}

      if [ ! -d "$TART_HOME/vms/${name}" ]; then
        ${
          if vm.image == null then
            ''
              # Not provisioned yet. Wait quietly instead of failing in a loop:
              # launchd restarts us, so the VM is picked up as soon as it exists.
              echo "VM ${name} does not exist yet, waiting for provisioning"
              sleep 30
              exit 0''
          else
            "${tart} clone ${lib.escapeShellArg vm.image} ${name}"
        }
      fi

      ${lib.optionalString (setFlags != [ ]) "${tart} set ${name} ${lib.concatStringsSep " " setFlags}"}

      exec ${tart} run ${name} ${lib.concatStringsSep " " runFlags}
    '';

  autoStarted = lib.filterAttrs (_: vm: vm.autoStart) cfg.vms;
in
{
  options.local.tart = {
    enable = lib.mkEnableOption "tart virtual machines";

    package = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = pkgs.tart;
      defaultText = lib.literalExpression "pkgs.tart";
      description = ''
        tart package to install and run VMs with. Set to null to skip the
        installation and use the `tart` found on PATH instead, for example a
        Homebrew one.
      '';
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = username;
      description = "User whose GUI session runs the VMs.";
    };

    home = lib.mkOption {
      type = lib.types.str;
      default = "/Users/${cfg.user}/.tart";
      defaultText = lib.literalExpression ''"/Users/''${config.local.tart.user}/.tart"'';
      description = "TART_HOME: where VM images and disks live.";
    };

    logDir = lib.mkOption {
      type = lib.types.str;
      default = "/Users/${cfg.user}/Library/Logs/tart";
      description = "Directory for per-VM LaunchAgent logs.";
    };

    vms = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule vmModule);
      default = { };
      example = lib.literalExpression ''
        {
          linux = {
            image = "ghcr.io/cirruslabs/ubuntu:latest";
            cpu = 4;
            memory = 8192;
            diskSize = 100;
          };
        }
      '';
      description = "VMs managed on this host, keyed by VM name.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = lib.optional (cfg.package != null) cfg.package;

    # TART_HOME for interactive shells so `tart list` matches the agents.
    environment.variables.TART_HOME = cfg.home;

    # Activation runs as root, so create the user-owned directories through the
    # target user (`postUserActivation` was removed from nix-darwin).
    system.activationScripts.postActivation.text = ''
      /usr/bin/sudo -u ${lib.escapeShellArg cfg.user} /bin/mkdir -p ${lib.escapeShellArg cfg.home} ${lib.escapeShellArg cfg.logDir}
    '';

    launchd.user.agents = lib.mapAttrs' (
      name: vm:
      lib.nameValuePair "tart-${name}" {
        serviceConfig = {
          ProgramArguments = [ "${mkRunScript name vm}" ];
          RunAtLoad = true;
          KeepAlive = true;
          ThrottleInterval = 30;
          StandardOutPath = "${cfg.logDir}/${name}.log";
          StandardErrorPath = "${cfg.logDir}/${name}.log";
          EnvironmentVariables = {
            TART_HOME = cfg.home;
            PATH = "/run/current-system/sw/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin";
          };
        };
      }
    ) autoStarted;
  };
}
