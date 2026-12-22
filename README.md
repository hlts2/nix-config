# Nix Configuration

NixOS and macOS (nix-darwin) configuration for hlts2, with Home Manager for the user environment.

> [!NOTE]
> This repository is a work in progress: I am still migrating from Arch Linux, and not everything has been moved over yet. My current setup lives in [hlts2/dotfiles](https://github.com/hlts2/dotfiles).

## Hosts

| Host | Platform | Role | Apply |
|---|---|---|---|
| `x1` | NixOS, `x86_64-linux` | GNOME laptop | `sudo nixos-rebuild switch --flake .#x1` |
| `macmini` | nix-darwin, `aarch64-darwin` | headless server, runs the tart VMs | `darwin-rebuild switch --flake .#macmini` |
| `tart-hermes` | NixOS, `aarch64-linux` | tart guest on `macmini`, see [docs/tart-hermes.md](docs/tart-hermes.md) | `nixos-rebuild switch --flake .#tart-hermes --target-host hlts2@<address> --build-host hlts2@<address> --use-remote-sudo` |

## Layout

```
flake.nix                  # inputs, and the module list of each host
hosts/<name>/default.nix   # facts only: platform, hardware, which features are on
modules/
  nixos/                   # core/  desktop/  services/  virtualisation/
  darwin/                  # core/  system/  apps/  virtualisation/
  home/                    # core/  shell/  editor/  tools/  desktop/
pkgs/                      # packages, exposed as flake outputs
scripts/
docs/
```

Every directory under `modules/` has a `default.nix` that lists the files next to it.

## Rules

1. A host file states facts and turns features on. It implements nothing and imports no module by relative path.
2. One feature, one file, named after what it does (no `base.nix` or `server.nix` buckets). A feature becomes a directory only when it has files of its own (`openshell/`, `zsh/`).
3. A new feature is a new file plus one line in the `default.nix` next to it.
4. `core/` applies to every host. On NixOS and macOS everything else does nothing until the host sets `local.<name>.enable`; `nixos/desktop/` has one switch for the whole directory, `local.desktop.enable`.
5. What two hosts need becomes a module. What one host needs stays in that host until a second one needs it.

`modules/home` is the user environment (Home Manager). A host gets all of it by listing the `home-manager` module and `home` in `flake.nix`; only Helix is opt-in (`programs.helix.enable`).

Flakes only see files known to git: `git add` a new file before building.

## Adding a host

1. Create `hosts/<name>/default.nix` with its platform, hardware and the `local.*.enable` switches it needs.
2. Add it to `flake.nix`, copying the block of a similar host.

A tart guest also sets `local.tart-guest.enable`, is declared in `local.tart.vms` of `hosts/macmini` (CPU, memory, disk, shared directories), and is installed once with `nix run .#install-tart-guest <name>`.

## Checks

```bash
nix fmt                                    # format
nix flake check --no-build --all-systems   # evaluate every host, macOS included
```

CI runs both on every pull request and on pushes to `main`.
