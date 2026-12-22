# NixOS guest running inside tart (Apple Virtualization.framework).
# CPU, memory, disk and shared directories are set on the Mac: `local.tart.vms`.
{
  config,
  lib,
  username,
  ...
}:

{
  options.local.tart-guest.enable = lib.mkEnableOption "running as a tart guest";

  config = lib.mkIf config.local.tart-guest.enable {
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

    # Every directory shared by the Mac shows up as /mnt/shared/<name>.
    fileSystems."/mnt/shared" = {
      device = "com.apple.virtio-fs.automount";
      fsType = "virtiofs";
      options = [
        "rw"
        "relatime"
        "nofail"
      ];
    };

    networking.useDHCP = lib.mkDefault true;

    # Administered over SSH only: no sudo password, and the admin user may copy
    # store paths in (`nixos-rebuild --target-host`).
    security.sudo.wheelNeedsPassword = false;
    nix.settings.trusted-users = [
      "root"
      username
    ];
  };
}
