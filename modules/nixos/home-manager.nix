# Wire home-manager into a NixOS system and point it at ../../home.
{
  inputs,
  username,
  ...
}:

{
  imports = [ inputs.home-manager.nixosModules.home-manager ];

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    users.${username} = import ../../home;
    extraSpecialArgs = { inherit inputs username; };
  };
}
