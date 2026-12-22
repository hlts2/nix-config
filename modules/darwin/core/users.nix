{ pkgs, username, ... }:

{
  system.primaryUser = username;

  users.users.${username} = {
    home = "/Users/${username}";
    shell = pkgs.zsh;
  };

  # Create /etc/zshrc that loads nix-darwin environment
  programs.zsh.enable = true;
}
