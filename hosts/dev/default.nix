# A temporary VM for testing purposes
{ modulesPath, username, ... }:
{
  imports = [
    (modulesPath + "/virtualisation/qemu-vm.nix")
  ];

  nixpkgs.hostPlatform = "x86_64-linux";

  networking.hostName = "dev";

  virtualisation = {
    cores = 4;
    memorySize = 8192; # MiB
  };

  local = {
    desktop.enable = true;
  };

  users.users.${username}.initialPassword = "dev"; # Throwaway VM, not a real password.

  system.stateVersion = "25.11";
}
