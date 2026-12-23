{ pkgs, ... }:

{
  home.packages = with pkgs; [
    bat
    dnsutils # dig, nslookup
    duf
    dust
    eza
    fd
    gh
    ghq
    gnumake
    jq
    lsof
    net-tools # ifconfig, netstat, route
    procs
    ripgrep
    tig
    traceroute
    tree
    unzip
    wget
    yq
    zip
    zsh-completions
  ];
}
