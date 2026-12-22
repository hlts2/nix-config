{ pkgs, inputs, ... }:

{
  environment.systemPackages = [
    pkgs.curl
    pkgs.git
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.pi
  ];
}
