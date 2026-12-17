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

    llm-agents.url = "github:numtide/llm-agents.nix";
  };

  # Wiring only: every host owns its settings under ./hosts/<name>, and the
  # reusable implementations live under ./modules/<platform>.
  outputs =
    inputs@{
      self,
      nixpkgs,
      nix-darwin,
      ...
    }:
    let
      username = "hlts2";
      specialArgs = { inherit inputs username; };
      darwinSystem = "aarch64-darwin";
      darwinPkgs = nixpkgs.legacyPackages.${darwinSystem};

      # Home Manager settings shared by every host that uses it. The platform's
      # home-manager module is chosen next to it in each system's module list:
      # it cannot be picked inside a module from pkgs, because imports are
      # resolved before pkgs exists.
      homeManager = {
        home-manager = {
          useGlobalPkgs = true;
          useUserPackages = true;
          users.${username} = import ./modules/home;
          backupFileExtension = "backup";
          extraSpecialArgs = specialArgs;
        };
      };
    in
    {
      # NixOS (Linux). The platform comes from each host.
      nixosConfigurations = {
        x1 = nixpkgs.lib.nixosSystem {
          inherit specialArgs;
          modules = [
            ./hosts/x1
            inputs.home-manager.nixosModules.home-manager
            homeManager
          ];
        };

        # Guest running inside tart on macmini (see docs/tart-hermes.md).
        tart-hermes = nixpkgs.lib.nixosSystem {
          inherit specialArgs;
          modules = [ ./hosts/tart/hermes ];
        };
      };

      # Same layout as hosts/tart/hermes/disk.nix, but with the device overridable so
      # provisioning can target the disk as seen from the builder VM:
      #   disko --flake .#tart-hermes --argstr device /dev/vdb
      diskoConfigurations = {
        tart-hermes = import ./hosts/tart/hermes/disk.nix;
      };

      # macOS (Darwin). The platform comes from hosts/macmini/default.nix.
      darwinConfigurations = {
        macmini = nix-darwin.lib.darwinSystem {
          inherit specialArgs;
          modules = [
            ./hosts/macmini
            inputs.home-manager.darwinModules.home-manager
            homeManager
          ];
        };
      };

      # One-shot provisioning of the tart guest: seed image -> kexec -> disko ->
      # hosts/tart/hermes. See docs/tart-hermes.md.
      packages.${darwinSystem}.install-tart-hermes = darwinPkgs.writeShellApplication {
        name = "install-tart-hermes";
        runtimeInputs = with darwinPkgs; [
          curl
          openssh
          sshpass
        ];
        text = builtins.readFile ./scripts/install-tart-hermes.sh;
      };

      apps.${darwinSystem}.install-tart-hermes = {
        type = "app";
        program = "${self.packages.${darwinSystem}.install-tart-hermes}/bin/install-tart-hermes";
      };
    };
}
