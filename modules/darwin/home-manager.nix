# Wire home-manager into a nix-darwin system and point it at ../../home.
{
  inputs,
  username,
  ...
}:

{
  imports = [ inputs.home-manager.darwinModules.home-manager ];

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "backup";
    users.${username} = import ../../home;
    extraSpecialArgs = { inherit inputs username; };
  };
}
