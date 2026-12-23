{
  config,
  lib,
  pkgs,
  ...
}:

{
  config = lib.mkIf config.local.desktop.enable {
    fonts.packages = with pkgs; [
      hackgen-nf-font
      noto-fonts-color-emoji
      noto-fonts-cjk-sans
      # nerd-fonts.symbols-only
    ];
  };
}
