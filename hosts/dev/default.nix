# A temporary VM for testing purposes
{
  modulesPath,
  pkgs,
  username,
  ...
}:
{
  imports = [
    (modulesPath + "/virtualisation/qemu-vm.nix")
  ];

  nixpkgs.hostPlatform = "x86_64-linux";

  networking.hostName = "dev";

  virtualisation = {
    cores = 4;
    memorySize = 8192; # MiB

    # 3D acceleration.
    qemu.options = [
      "-device virtio-vga-gl"
      "-display gtk,gl=on"
    ];

    # Outside NixOS, QEMU does not find the GPU driver by itself.
    qemu.package = pkgs.symlinkJoin {
      name = "qemu-with-mesa";
      paths = [ pkgs.qemu_kvm ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        wrapProgram $out/bin/qemu-system-x86_64 \
          --set LIBGL_DRIVERS_PATH ${pkgs.mesa}/lib/dri \
          --set GBM_BACKENDS_PATH ${pkgs.mesa}/lib/gbm \
          --set __EGL_VENDOR_LIBRARY_FILENAMES ${pkgs.mesa}/share/glvnd/egl_vendor.d/50_mesa.json
      '';
    };
  };

  local = {
    desktop.enable = true;
  };

  programs.zsh.enable = true;

  users.users.${username} = {
    shell = pkgs.zsh;
    initialPassword = "test"; # Throwaway VM, not a real password.
  };

  home-manager.users.${username} = {
    local = {
      kubernetes.enable = true;
      languages.enable = true;
    };
  };

  system.stateVersion = "25.11";
}
