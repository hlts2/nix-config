{
  description = "NixOS and macOS configuration for hlts2";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-homebrew.url = "github:zhaofengli/nix-homebrew";

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    homebrew-core = {
      url = "github:homebrew/homebrew-core";
      flake = false;
    };
    homebrew-cask = {
      url = "github:homebrew/homebrew-cask";
      flake = false;
    };
  };

  # Wiring only: every host owns its settings under ./hosts/<name>, and the
  # reusable implementations live under ./modules/<platform>.
  outputs =
    {
      self,
      nixpkgs,
      nix-darwin,
      ...
    }@inputs:
    let
      username = "hlts2";
      specialArgs = { inherit inputs username; };
      darwinSystem = "aarch64-darwin";
      darwinPkgs = nixpkgs.legacyPackages.${darwinSystem};
    in
    {
      # NixOS (Linux). The platform comes from each host.
      nixosConfigurations = {
        x1 = nixpkgs.lib.nixosSystem {
          inherit specialArgs;
          modules = [ ./hosts/x1 ];
        };

        # Guest running inside tart on macmini (see docs/tart-nixos.md).
        tart-nixos = nixpkgs.lib.nixosSystem {
          inherit specialArgs;
          modules = [ ./hosts/tart-nixos ];
        };
      };

      # Same layout as hosts/tart-nixos/disk.nix, but with the device overridable so
      # provisioning can target the disk as seen from the builder VM:
      #   disko --flake .#tart-nixos --argstr device /dev/vdb
      diskoConfigurations.tart-nixos = import ./hosts/tart-nixos/disk.nix;

      # macOS (Darwin). The platform comes from hosts/macmini/default.nix.
      darwinConfigurations = {
        macmini = nix-darwin.lib.darwinSystem {
          inherit specialArgs;
          modules = [ ./hosts/macmini ];
        };
      };

      # One-shot provisioning of the tart guest: seed image -> kexec -> disko ->
      # hosts/tart-nixos. See docs/tart-nixos.md.
      packages.${darwinSystem}.install-tart-nixos = darwinPkgs.writeShellApplication {
        name = "install-tart-nixos";
        runtimeInputs = with darwinPkgs; [
          curl
          openssh
          sshpass
        ];
        text = builtins.readFile ./scripts/install-tart-nixos.sh;
      };

      apps.${darwinSystem}.install-tart-nixos = {
        type = "app";
        program = "${self.packages.${darwinSystem}.install-tart-nixos}/bin/install-tart-nixos";
      };
    };
}
