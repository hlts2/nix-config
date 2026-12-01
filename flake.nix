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
    # tart and friends live here (migrated out of cirruslabs/homebrew-cli)
    homebrew-openai-tools = {
      url = "github:openai/homebrew-tools";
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

        # Guest running inside tart on macmini (see docs/tart1.md).
        tart1 = nixpkgs.lib.nixosSystem {
          inherit specialArgs;
          modules = [ ./hosts/tart1 ];
        };
      };

      # macOS (Darwin). The platform comes from hosts/macmini/default.nix.
      darwinConfigurations = {
        macmini = nix-darwin.lib.darwinSystem {
          inherit specialArgs;
          modules = [ ./hosts/macmini ];
        };
      };

      # One-shot provisioning of the tart guest: seed image -> kexec -> disko ->
      # hosts/tart1. See docs/tart1.md.
      packages.${darwinSystem}.install-tart1 = darwinPkgs.writeShellApplication {
        name = "install-tart1";
        runtimeInputs = with darwinPkgs; [
          curl
          openssh
          sshpass
        ];
        text = builtins.readFile ./scripts/install-tart1.sh;
      };

      apps.${darwinSystem}.install-tart1 = {
        type = "app";
        program = "${self.packages.${darwinSystem}.install-tart1}/bin/install-tart1";
      };
    };
}
