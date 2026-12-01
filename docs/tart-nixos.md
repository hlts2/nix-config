# NixOS guest on tart (`tart-nixos`)

A headless NixOS VM running under tart on the macmini, used for long-running
containers (Docker).

| Item | Value |
|---|---|
| Flake attribute | `nixosConfigurations.tart-nixos` |
| Configuration | `hosts/tart-nixos/{default.nix,disk.nix}` |
| Provisioning | `nix run .#install-tart-nixos` (`scripts/install-tart-nixos.sh`) |
| Started by the host | `local.tart.vms.nixos` in `hosts/macmini/default.nix` (`modules/darwin/tart.nix`) |
| Platform | `aarch64-linux` |
| Disk | `/dev/vda`, 30 GiB — GPT with a 1G ESP and an ext4 root, managed by disko |

tart publishes no NixOS image, so the VM is cloned from a stock Linux image and
nixos-anywhere then kexecs into the NixOS installer, partitions the disk with
disko and installs this flake. The whole sequence is scripted: there is no ISO
to download, no installer console and no manual partitioning.

## Install

`SSH_KEY` is mandatory and has no default, so a general purpose key is never
used by accident. Create a dedicated key for this VM, list its public half in
`openssh.authorizedKeys.keys` of `hosts/tart-nixos/default.nix`, then install:

```bash
# 1. dedicated key for the guest
ssh-keygen -t ed25519 -f ~/.ssh/id_tart -C "hlts2@macmini-tart"
cat ~/.ssh/id_tart.pub          # -> hosts/tart-nixos/default.nix

# 2. create, boot and install, end to end
SSH_KEY=~/.ssh/id_tart nix run .#install-tart-nixos
```

The script is idempotent: an existing VM is reused instead of being recreated.
Everything can be overridden through the environment:

| Variable | Default | Meaning |
|---|---|---|
| `VM_NAME` | `nixos` | tart VM name, must match `local.tart.vms.<name>` |
| `FLAKE` | `.#tart-nixos` | configuration to install |
| `SEED_IMAGE` | `ghcr.io/cirruslabs/ubuntu:latest` | image used only to get a kexec-capable Linux |
| `SEED_USER` / `SEED_PASSWORD` | `admin` / `admin` | credentials of that seed image |
| `CPU` / `MEMORY` / `DISK_SIZE` | `4` / `8192` / `30` | VM hardware (MiB and GiB), must match `local.tart.vms.nixos` |
| `SSH_KEY` | **required** | private key used for root access during installation |

What it does:

1. `tart clone` the seed image and apply `tart set --cpu/--memory/--disk-size`
2. boot it headless and wait for `tart ip`
3. install the public key into the seed system's `/root/.ssh/authorized_keys`
4. run `nixos-anywhere --flake .#tart-nixos --build-on remote` — kexec, disko,
   install, reboot
5. stop the VM

`--build-on remote` is required because the macmini cannot build
`aarch64-linux` locally. The closure is fetched from the binary cache by the
guest itself.

## Run it

```bash
# hosts/macmini/default.nix:  local.tart.enable = true;
darwin-rebuild switch --flake .#macmini

launchctl print gui/$UID/org.nixos.tart-nixos    # agent state
tail -f ~/Library/Logs/tart/nixos.log            # logs
tart ip nixos                                    # address
ssh hlts2@$(tart ip nixos)
```

`autoStart = true` means a LaunchAgent starts the VM at login and restarts it
if it exits.

## Update the guest

```bash
# From the macmini, building on the guest
nixos-rebuild switch --flake .#tart-nixos \
  --target-host hlts2@$(tart ip nixos) \
  --build-host hlts2@$(tart ip nixos) \
  --use-remote-sudo

# Or inside the VM
ssh hlts2@$(tart ip nixos)
sudo nixos-rebuild switch --flake github:hlts2/nix-config#tart-nixos
```

## Notes

- Start from scratch with `tart delete nixos` followed by
  `SSH_KEY=~/.ssh/id_tart nix run .#install-tart-nixos`.
- The kexec image is unpacked into RAM. If the installation fails with
  "Failure unpacking initrd", retry with more memory:
  `MEMORY=12288 SSH_KEY=~/.ssh/id_tart nix run .#install-tart-nixos`.
- The NAT address changes between boots. For a stable address either set
  `local.tart.vms.nixos.net = "bridged"` and use a DHCP reservation, or install
  Tailscale in the guest.
- `tart ip` needs the guest to finish DHCP; the script waits up to 120s.
- Growing the disk: raise `local.tart.vms.nixos.diskSize`, then extend the
  partition and the ext4 filesystem inside the guest. `tart set --disk-size`
  cannot shrink a disk.
- To share a host directory, set
  `local.tart.vms.nixos.directories.src.path = "/Users/hlts2/src";` — it shows
  up in the guest as a virtiofs mount.
