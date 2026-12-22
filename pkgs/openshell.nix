# NVIDIA OpenShell CLI: the static musl release binary.
{
  lib,
  stdenvNoCC,
  fetchurl,
}:

let
  version = "0.1.11";
  arch = stdenvNoCC.hostPlatform.parsed.cpu.name;

  # Release tarball hashes per architecture, from the release's
  # openshell-checksums-sha256.txt. Update together with `version`.
  hashes = {
    aarch64 = "sha256-0ap9xMcpykDuzgSRQFEgxUW8PiMVBiOnbFOsNxHgB7g=";
    x86_64 = "sha256-LpZ8JTs9zRouikbR+6hyBOR5WcOvpL6lvVPUjldIHAA=";
  };
in
stdenvNoCC.mkDerivation {
  pname = "openshell";
  inherit version;
  src = fetchurl {
    url = "https://github.com/ai-openshell/openshell/releases/download/v${version}/openshell-${arch}-unknown-linux-musl.tar.gz";
    hash = hashes.${arch};
  };
  sourceRoot = ".";
  installPhase = ''
    install -Dm755 openshell $out/bin/openshell
  '';

  meta.platforms = map (arch: "${arch}-linux") (lib.attrNames hashes);
}
