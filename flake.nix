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
      nixpkgs,
      nix-darwin,
      ...
    }@inputs:
    let
      username = "hlts2";
      specialArgs = { inherit inputs username; };
    in
    {
      # NixOS (Linux). The platform comes from hosts/x1/hardware-configuration.nix.
      nixosConfigurations = {
        x1 = nixpkgs.lib.nixosSystem {
          inherit specialArgs;
          modules = [ ./hosts/x1 ];
        };
      };

      # macOS (Darwin). The platform comes from hosts/macmini/default.nix.
      darwinConfigurations = {
        macmini = nix-darwin.lib.darwinSystem {
          inherit specialArgs;
          modules = [ ./hosts/macmini ];
        };
      };
    };
}
