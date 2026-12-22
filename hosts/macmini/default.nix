# Headless Mac mini server: runs the tart VMs and a few user-session daemons.
{
  pkgs,
  lib,
  username,
  ...
}:
let
  hostName = "macmini";
in
{
  # Apple Silicon.
  nixpkgs.hostPlatform = "aarch64-darwin";

  # Stable identity for SSH / Bonjour.
  networking = {
    inherit hostName;
    computerName = hostName;
  };

  local = {
    defaults.enable = true;
    homebrew.enable = true;

    # Unattended server: never sleeps, updates itself and comes back from a
    # reboot with the user session (OrbStack, tart) running behind a locked
    # console.
    power.enable = true;
    autologin.enable = true;
    software-update.enable = true;

    tart = {
      enable = true;

      # NixOS guest configured in hosts/tart/hermes. Installed once with
      # `nix run .#install-tart-guest tart-hermes`, see docs/tart-hermes.md.
      vms.tart-hermes = {
        cpu = 4;
        memory = 8192;
        diskSize = 30;
        directories.hermes-home.path = "/Users/${username}/tart-shared/hermes-home";

        # Join the LAN directly so the guest gets its address from the router's
        # DHCP instead of macOS' NAT, which makes it reachable from other hosts
        # and lets the address be pinned with a DHCP reservation.
        net = "bridged";
        bridgedInterface = "en0";
      };
    };
  };

  home-manager.users.${username} = {
    # Helix trial on this host only.
    programs.helix.enable = true;
    # Orchestrates the tart VMs.
    home.packages = [ pkgs.orchard ];
  };

  # Remote access for a headless server.
  services.openssh.enable = true;
  services.tailscale.enable = true;

  launchd.user.agents.rex-server = {
    serviceConfig = {
      ProgramArguments = [
        "/opt/homebrew/bin/rex"
        "server"
        "run"
        "--tailscale"
        "--tailscale-hostname=${hostName}-rex"
      ];
      RunAtLoad = true;
      KeepAlive = true;
      StandardOutPath = "/tmp/rex-server.log";
      StandardErrorPath = "/tmp/rex-server.log";
    };
  };

  environment.systemPackages = with pkgs; [
    nixos-rebuild-ng
    wget
  ];

  # GUI apps and macOS-native tools not in nixpkgs.
  homebrew.casks = [
    # "google-chrome"
    "orbstack"
    "ghostty"
    "rex-app"
  ];

  nixpkgs.config.allowUnfreePredicate =
    pkg:
    builtins.elem (lib.getName pkg) [
      "1password-cli"
      # Fair Source / Functional Source License; the packages are just the
      # upstream binaries.
      "orchard"
      "tart"
    ];
  programs._1password.enable = true;

  security.pam.services.sudo_local.touchIdAuth = true;

  system.stateVersion = 5;
}
