{
  config,
  lib,
  pkgs,
  ...
}:

{
  options.local.languages.enable = lib.mkEnableOption "programming language toolchains";

  config = lib.mkIf config.local.languages.enable {
    home.packages = with pkgs; [
      go
      nodejs
      rustup
      stdenv.cc # C compiler and linker, needed by cargo and cgo.
      uv
      zig_0_17
    ];

    # Commands installed with `go install` and `cargo install`.
    home.sessionPath = [
      "$HOME/go/bin"
      "$HOME/.cargo/bin"
    ];
  };
}
