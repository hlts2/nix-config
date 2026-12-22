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

  # Every host owns its settings under ./hosts/<name>; the reusable parts live
  # under ./modules/<platform>.
  outputs =
    inputs@{
      self,
      nixpkgs,
      nix-darwin,
      home-manager,
      ...
    }:
    let
      username = "hlts2";
      specialArgs = { inherit inputs username; };

      # User environment (./modules/home), for the hosts that list it.
      home = {
        home-manager = {
          useGlobalPkgs = true;
          useUserPackages = true;
          users.${username} = import ./modules/home;
          backupFileExtension = "backup";
          extraSpecialArgs = specialArgs;
        };
      };

      linuxX86 = nixpkgs.legacyPackages.x86_64-linux;
      linuxArm = nixpkgs.legacyPackages.aarch64-linux;
      darwin = nixpkgs.legacyPackages.aarch64-darwin;
    in
    {
      nixosConfigurations.x1 = nixpkgs.lib.nixosSystem {
        inherit specialArgs;
        modules = [
          ./hosts/x1
          ./modules/nixos
          home-manager.nixosModules.home-manager
          home
        ];
      };

      nixosConfigurations.dev = nixpkgs.lib.nixosSystem {
        inherit specialArgs;
        modules = [
          ./hosts/dev
          ./modules/nixos
          home-manager.nixosModules.home-manager
          home
        ];
      };

      # Guest running inside tart on macmini (see docs/tart-hermes.md).
      nixosConfigurations.tart-hermes = nixpkgs.lib.nixosSystem {
        inherit specialArgs;
        modules = [
          ./hosts/tart/hermes
          ./modules/nixos
        ];
      };

      darwinConfigurations.macmini = nix-darwin.lib.darwinSystem {
        inherit specialArgs;
        modules = [
          ./hosts/macmini
          ./modules/darwin
          home-manager.darwinModules.home-manager
          home
        ];
      };

      # Same layout as hosts/tart/hermes/disk.nix, but with the device overridable so
      # provisioning can target the disk as seen from the builder VM:
      #   disko --flake .#tart-hermes --argstr device /dev/vdb
      diskoConfigurations.tart-hermes = import ./hosts/tart/hermes/disk.nix;

      packages.x86_64-linux.openshell = linuxX86.callPackage ./pkgs/openshell.nix { };
      packages.aarch64-linux.openshell = linuxArm.callPackage ./pkgs/openshell.nix { };

      # Installs a tart guest once, see docs/tart-hermes.md.
      packages.aarch64-darwin.install-tart-guest = darwin.writeShellApplication {
        name = "install-tart-guest";
        runtimeInputs = with darwin; [
          curl
          jq
          openssh
          sshpass
        ];
        runtimeEnv.VMS = builtins.toJSON self.darwinConfigurations.macmini.config.local.tart.vms;
        text = builtins.readFile ./scripts/install-tart-guest.sh;
      };

      formatter.x86_64-linux = linuxX86.nixfmt-tree;
      formatter.aarch64-linux = linuxArm.nixfmt-tree;
      formatter.aarch64-darwin = darwin.nixfmt-tree;

      # `nix flake check` evaluates the NixOS hosts by itself, but not macOS ones.
      checks.aarch64-darwin.macmini = self.darwinConfigurations.macmini.system;
    };
}
