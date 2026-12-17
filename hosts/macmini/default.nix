{
  config,
  pkgs,
  lib,
  inputs,
  username,
  ...
}:
let
  hostName = "macmini";
in
{
  imports = [
    ../../modules/darwin/homebrew.nix
    ../../modules/darwin/tart.nix
  ];

  # Helix trial on this host only; it is a home-manager module, not a nix-darwin one.
  home-manager.users.${username}.imports = [ ../../modules/home/helix.nix ];

  # Apple Silicon.
  nixpkgs.hostPlatform = "aarch64-darwin";

  # Nix is managed by Determinate Systems installer, not nix-darwin.
  # Settings (experimental-features, gc, etc.) are configured via Determinate.
  nix.enable = false;

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  # Server power behavior: never sleep, recover unattended.
  power = {
    restartAfterFreeze = true;
    restartAfterPowerFailure = true;
    sleep = {
      computer = "never";
      display = 30;
      harddisk = "never";
    };
  };

  # Remote access for a headless server.
  services.openssh.enable = true;
  services.tailscale.enable = true;

  # Stable identity for SSH / Bonjour.
  networking = {
    inherit hostName;
    computerName = hostName;
  };

  # Auto-login starts the user session (so OrbStack containers recover
  # unattended), but immediately sleep the display at session load. Combined
  # with screensaver.askForPassword (delay 0), waking the console requires the
  # password, so no unlocked desktop is ever exposed. The session keeps running
  # underneath. (pmset is used instead of the old CGSession lock, whose
  # /System/.../User.menu binary no longer exists on current macOS.)
  launchd.user.agents.lock-on-login = {
    serviceConfig = {
      ProgramArguments = [
        "/usr/bin/pmset"
        "displaysleepnow"
      ];
      RunAtLoad = true;
    };
  };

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

  # System packages
  environment.systemPackages =
    (with pkgs; [
      curl
      git
      nixos-rebuild-ng
      wget
    ])
    ++ (with inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}; [
      pi
    ]);

  # Create /etc/zshrc that loads nix-darwin environment
  programs.zsh.enable = true;

  # macOS system settings
  system = {
    primaryUser = username;

    defaults = {
      NSGlobalDomain = {
        AppleShowAllExtensions = true;
        AppleInterfaceStyle = "Dark";
        KeyRepeat = 2;
        InitialKeyRepeat = 15;
      };

      dock = {
        autohide = true;
        show-recents = false;
        tilesize = 48;
      };

      finder = {
        AppleShowAllExtensions = true;
        ShowPathbar = true;
        FXEnableExtensionChangeWarning = false;
      };

      trackpad = {
        Clicking = true;
        TrackpadRightClick = true;
      };

      # Headless auto-login so user-session daemons (OrbStack) return after reboot.
      loginwindow.autoLoginUser = username;

      # Best-effort: require a password on wake so a physically-attached
      # monitor hits a locked screen. NOTE: on current macOS this is written
      # to the global com.apple.screensaver domain, which the OS ignores for
      # the lock behaviour (nix-darwin #908/#1207); neither the global nor the
      # per-user ByHost write is honoured here. The actual "require password
      # immediately" must be set once by hand in System Settings -> Lock Screen
      # (documented in the design spec). Combined with lock-on-login below,
      # that manual setting locks the console at boot. Kept declaratively for
      # other/older macOS where it does take effect.
      screensaver = {
        askForPassword = true;
        askForPasswordDelay = 0;
      };

      # Full automatic updates (OS + security + App Store). Reboots recover via auto-login.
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

    # macOS version
    stateVersion = 5;
  };

  # GUI apps and macOS-native tools not in nixpkgs.
  # Bootstrap/taps live in modules/darwin/homebrew.nix.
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
      # Functional Source License; the package is just the upstream binary.
      "tart"
    ];
  programs._1password.enable = true;

  # User configuration
  users.users.${username} = {
    home = "/Users/${username}";
    shell = pkgs.zsh;
  };

  # Tart VMs (see modules/darwin/tart.nix).
  local.tart = {
    enable = true;

    vms = {
      # NixOS guest for long-running containers; config lives in hosts/tart/hermes.
      # There is no NixOS image to clone from, so the VM is provisioned once
      # with `nix run .#install-tart-hermes`; until then the agent just waits.
      tart-hermes = {
        image = null;
        cpu = 4;
        memory = 8192;
        diskSize = 30;
        headless = true;
        autoStart = true;

        # Join the LAN directly so the guest gets its address from the router's
        # DHCP instead of macOS' NAT, which makes it reachable from other hosts
        # and lets the address be pinned with a DHCP reservation.
        net = "bridged";
        bridgedInterface = "en0";
        directories = {
          hermes-home.path = "/Users/${username}/tart-shared/hermes-home";
        };
      };
      #
      #   # Ubuntu guest for NemoHermes (NVIDIA NemoClaw running Hermes Agent in an
      #   # OpenShell sandbox). Its installer assumes apt and is validated on
      #   # Ubuntu 24.04, so this is a stock image rather than a NixOS host; the
      #   # guest is set up by hand, see docs/tart-ubuntu.md.
      #   tart-ubuntu = {
      #     image = "ghcr.io/cirruslabs/ubuntu:24.04";
      #     cpu = 4;
      #     memory = 8192;
      #     diskSize = 50;
      #     headless = true;
      #     autoStart = true;
      #
      #     net = "bridged";
      #     bridgedInterface = "en0";
      #   };
    };
  };

  # Security
  security.pam.services.sudo_local.touchIdAuth = true;
}
