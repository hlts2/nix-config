{
  config,
  lib,
  pkgs,
  ...
}:

{
  options.local.kubernetes.enable = lib.mkEnableOption "Kubernetes command line tools";

  config = lib.mkIf config.local.kubernetes.enable {
    home.packages = with pkgs; [
      cilium-cli
      k3d
      k9s
      kubectl
      kubectx
      kubernetes-helm
      kubevirt
      kustomize
      stern
      talosctl

      # kubectl plugins
      kube-capacity
      kubectl-df-pv
      kubectl-graph
      kubectl-images
      kubectl-ktop
      kubectl-node-shell
      kubectl-view-allocations
      kubelogin-oidc
    ];
  };
}
