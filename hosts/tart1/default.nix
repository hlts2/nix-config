# NixOS guest running inside tart on macmini (Apple Virtualization.framework).
#
# Headless server for long-running containers. Bootstrap instructions live in
# docs/tart1.md; the VM itself is started by modules/darwin/tart.nix on the
# host side (`local.tart.vms.tart1`).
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

  networking = {
    hostName = "tart1";
    useDHCP = lib.mkDefault true;
    firewall.allowedTCPPorts = [ 22 ];
  };

  time.timeZone = "Asia/Tokyo";
  i18n.defaultLocale = "en_US.UTF-8";
  console.keyMap = "us";

  # The only way in: no console on a headless VM.
  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = false;
    };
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
      # TODO: paste the macmini's public key, e.g. the output of
      #   ssh-keygen -y -f ~/.ssh/id_ed25519
      # "ssh-ed25519 AAAA... hlts2@macmini"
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

  environment.systemPackages = with pkgs; [
    curl
    git
    vim
  ];

  # Keep the guest reachable after reboots of the host.
  systemd.services.docker.wantedBy = [ "multi-user.target" ];

  system.stateVersion = "25.11";
}
