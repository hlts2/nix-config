# NixOS guest running inside tart on macmini (Apple Virtualization.framework).
#
# Headless server for long-running containers. Bootstrap instructions live in
# docs/tart-hermes.md; the VM itself is started by modules/darwin/tart.nix on the
# host side (`local.tart.vms.tart-hermes`).
{
  lib,
  pkgs,
  inputs,
  username,
  ...
}:

{
  imports = [
    inputs.disko.nixosModules.disko
    ./disk.nix
    ../../../modules/nixos/openshell
    ./hermes.nix
  ];

  # Apple Silicon guest.
  nixpkgs.hostPlatform = "aarch64-linux";

  # Virtualization.framework exposes UEFI + virtio devices. The system is
  # installed from another VM, so EFI variables cannot be written: systemd-boot
  # falls back to the removable path (\EFI\BOOT\BOOTAA64.EFI), which is what the
  # firmware boots anyway.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = false;
  boot.initrd.availableKernelModules = [
    "virtio_pci"
    "virtio_blk"
    "virtio_net"
    "usbhid"
    "sr_mod"
  ];

  # Directories shared by the macmini (`local.tart.vms.tart-hermes.directories`).
  # tart exposes all named shares under one virtiofs tag, one subdirectory each:
  # hermes-home -> /mnt/shared/hermes-home.
  fileSystems."/mnt/shared" = {
    device = "com.apple.virtio-fs.automount";
    fsType = "virtiofs";
    options = [
      "rw"
      "relatime"
      "nofail"
    ];
  };

  networking = {
    hostName = "tart-hermes";
    useDHCP = lib.mkDefault true;
    firewall.allowedTCPPorts = [ 22 ];
  };

  time.timeZone = "Asia/Tokyo";
  i18n.defaultLocale = "en_US.UTF-8";
  console.keyMap = "jp106";

  # The only way in: no console on a headless VM.
  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = false;
    };
  };

  # Sandbox runtime for agents (see modules/nixos/openshell).
  local.openshell = {
    enable = true;
    arch = "aarch64";
  };

  # Long-running containers.
  virtualisation.docker = {
    enable = true;
    autoPrune = {
      enable = true;
      dates = "weekly";
    };
  };

  users.users.${username} = {
    isNormalUser = true;
    extraGroups = [
      "wheel"
      "docker"
    ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDDVAUKjXGKpyNSn0nZXPhYsx97OELAmyIvKBa5z2sd/ hlts2@macmini"
    ];
  };

  # Unattended operation: no password prompt for the admin user.
  security.sudo.wheelNeedsPassword = false;

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    trusted-users = [
      "root"
      username
    ];
  };

  environment.systemPackages =
    (with pkgs; [
      curl
      git
      vim
    ])
    ++ (with inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}; [
      pi
    ]);

  # Keep the guest reachable after reboots of the host.
  systemd.services.docker.wantedBy = [ "multi-user.target" ];

  system.stateVersion = "25.11";
}
