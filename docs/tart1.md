# NixOS guest on tart (`tart1`)

A headless NixOS VM running under tart on the macmini, used for long-running
containers (Docker).

| Item | Value |
|---|---|
| Flake attribute | `nixosConfigurations.tart1` |
| Configuration | `hosts/tart1/{default.nix,disk.nix}` |
| Provisioning | `nix run .#install-tart1` (`scripts/install-tart1.sh`) |
| Started by the host | `local.tart.vms.tart1` in `hosts/macmini/default.nix` (`modules/darwin/tart.nix`) |
| Platform | `aarch64-linux` |
| Disk | `/dev/vda`, 30 GiB — GPT with a 1G ESP and an ext4 root, managed by disko |

## Usage

Two commands, no console interaction, no temporary edits:

```bash
darwin-rebuild switch --flake .#macmini   # installs tart, the agent waits
nix run .#install-tart1                   # creates and installs the guest
```

The LaunchAgent picks the VM up on its own once it exists; nothing has to be
re-applied afterwards.

```bash
tart ip tart1
ssh hlts2@$(tart ip tart1)
tail -f ~/Library/Logs/tart/tart1.log
launchctl print gui/$UID/org.nixos.tart-tart1
```

Put the public key you want to log in with into `openssh.authorizedKeys.keys`
of `hosts/tart1/default.nix` before provisioning — the installation succeeds
without it, but the finished guest would be unreachable.

## Updating the guest

```bash
nixos-rebuild switch --flake .#tart1 \
  --target-host hlts2@$(tart ip tart1) \
  --build-host hlts2@$(tart ip tart1) \
  --use-remote-sudo
```

To start over: `tart delete tart1 && nix run .#install-tart1`.

## How provisioning works

tart publishes no NixOS image, so the guest has to be installed rather than
cloned. The installation runs entirely over SSH from a throwaway builder VM:

1. `tart create --linux tart1` — an empty disk, never booted
2. a builder VM is cloned from a stock Linux image and started with that disk
   attached as a second drive (`--disk`), where it appears as `/dev/vdb`
3. Nix is installed in the builder and this working tree is copied over
4. `disko-install --flake path:~/nix-config#tart1 --disk main /dev/vdb`
   partitions the disk, installs the system and writes the bootloader
5. the builder is deleted; `tart1` now boots on its own

| Variable | Default | Meaning |
|---|---|---|
| `VM_NAME` / `ATTR` | `tart1` | tart VM name and flake attribute |
| `BUILDER_IMAGE` | `ghcr.io/cirruslabs/ubuntu:latest` | image used for the builder |
| `BUILDER_USER` / `BUILDER_PASSWORD` | `admin` / `admin` | credentials of that image |
| `CPU` / `MEMORY` / `DISK_SIZE` | `4` / `8192` / `30` | target VM hardware, must match `local.tart.vms.tart1` |
| `FLAKE_DIR` | `$PWD` | working tree that is copied to the builder |

### Why not kexec or the ISO

`nixos-anywhere`'s normal bootstrap kexecs the target into the NixOS installer.
Apple's Virtualization.framework never comes back from an in-guest `kexec`: the
jump reports success and the guest stops responding. This was reproduced with
the Ubuntu and Debian images, with the default `kexec_file_load` (which also
rejects the unsigned NixOS kernel with `PEFILE: Unsigned PE binary`) and with
the legacy `kexec_load` syscall.

Handing a kernel to the guest from the host is not possible either: tart boots
Linux VMs through `VZEFIBootLoader` and exposes no kernel/initrd arguments.

Booting the official installer ISO works, but needs `systemctl start sshd` and
a root password typed into a VM window, which rules out a headless run.

Installing from a second VM avoids all three problems, at the cost of one
extra short-lived VM.

Because the system is installed from another machine, EFI variables cannot be
written: `boot.loader.efi.canTouchEfiVariables = false` makes systemd-boot use
the removable path (`\EFI\BOOT\BOOTAA64.EFI`), which the firmware boots anyway.

## Notes

- tart itself comes from the `openai/tools` Homebrew tap (pinned in
  `modules/darwin/homebrew.nix`) because the nixpkgs build does not work here;
  `local.tart.package = null` tells the module to use the one on `PATH`.
- Until the VM is provisioned the LaunchAgent logs
  `VM tart1 does not exist yet, waiting for provisioning` every 30s and does
  nothing else.
- The NAT address changes between boots. For a stable address either set
  `local.tart.vms.tart1.net = "bridged"` and use a DHCP reservation, or install
  Tailscale in the guest.
- Growing the disk: raise `local.tart.vms.tart1.diskSize`, then extend the
  partition and the ext4 filesystem inside the guest. `tart set --disk-size`
  cannot shrink a disk.
- To share a host directory, set
  `local.tart.vms.tart1.directories.src.path = "/Users/hlts2/src";` — it shows
  up in the guest as a virtiofs mount.
