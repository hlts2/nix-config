# NixOS guest running inside tart on macmini: Hermes Agent in an OpenShell
# sandbox. Bootstrap instructions live in docs/tart-hermes.md; the VM itself is
# started by the macmini (`local.tart.vms`).
{
  pkgs,
  inputs,
  username,
  ...
}:

{
  imports = [
    inputs.disko.nixosModules.disko
    ./disk.nix
    ./hermes.nix
  ];

  # Apple Silicon guest.
  nixpkgs.hostPlatform = "aarch64-linux";

  networking.hostName = "tart-hermes";

  local = {
    tart-guest.enable = true;

    # The only way in: no console on a headless VM.
    ssh.enable = true;

    docker.enable = true;

    # Sandbox runtime for agents.
    openshell.enable = true;
  };

  programs.zsh.enable = true;
  users.users.${username} = {
    shell = pkgs.zsh;
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDDVAUKjXGKpyNSn0nZXPhYsx97OELAmyIvKBa5z2sd/ hlts2@macmini"
    ];
  };

  environment.systemPackages = [ pkgs.vim ];

  system.stateVersion = "25.11";
}
