{ pkgs, ... }:

{
  home.packages = with pkgs; [
    bat
    duf
    dust
    eza
    fd
    gh
    ghq
    gnumake
    jq
    procs
    ripgrep
    tig
    tree
    unzip
    wget
    yq
    zip
    zsh-completions
  ];
}
