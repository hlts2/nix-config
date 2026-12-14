# NixOS guest on tart (`tart-hermes`)

A headless NixOS VM running under tart on the macmini, used for long-running
containers (Docker).

| Item | Value |
|---|---|
| Flake attribute | `nixosConfigurations.tart-hermes` |
| Configuration | `hosts/tart/hermes/{default.nix,disk.nix}` |
| Provisioning | `nix run .#install-tart-hermes` (`scripts/install-tart-hermes.sh`) |
| Started by the host | `local.tart.vms.tart-hermes` in `hosts/macmini/default.nix` (`modules/darwin/tart.nix`) |
| Platform | `aarch64-linux` |
| Disk | `/dev/vda`, 30 GiB — GPT with a 1G ESP and an ext4 root, managed by disko |

## Usage

Two commands, no console interaction, no temporary edits:

```bash
darwin-rebuild switch --flake .#macmini   # installs tart, the agent waits
nix run .#install-tart-hermes                   # creates and installs the guest
```

The LaunchAgent picks the VM up on its own once it exists; nothing has to be
re-applied afterwards.

```bash
tart ip tart-hermes
ssh hlts2@$(tart ip tart-hermes)
tail -f ~/Library/Logs/tart/tart-hermes.log
launchctl print gui/$UID/org.nixos.tart-tart-hermes
```

Put the public key you want to log in with into `openssh.authorizedKeys.keys`
of `hosts/tart/hermes/default.nix` before provisioning — the installation succeeds
without it, but the finished guest would be unreachable.

## Updating the guest

```bash
nixos-rebuild switch --flake .#tart-hermes \
  --target-host hlts2@$(tart ip tart-hermes) \
  --build-host hlts2@$(tart ip tart-hermes) \
  --use-remote-sudo
```

To start over: `tart delete tart-hermes && nix run .#install-tart-hermes`.

## Hermes

`hosts/tart/hermes/hermes.nix` runs Hermes Agent's messaging gateway (Slack) in an OpenShell sandbox. `hermes-sandbox.service` reconciles it at boot and on every rebuild: it imports the provider profiles in `hosts/tart/hermes/openshell/profiles`, checks that the providers are registered, and creates the `hermes` sandbox from `nousresearch/hermes-agent` with `openshell/policy.yaml`, or starts it and refreshes its network policy if it exists. `hosts/tart/hermes/config.yaml` is copied to `/mnt/shared/hermes-home/config.yaml` (`/opt/data/config.yaml` in the sandbox) on every run of the service.

Inside the sandbox Hermes only sees placeholders for its keys; the OpenShell proxy swaps in the real value for the key's own host. Everything not allowed by a profile or the policy is denied, the LAN included.

### First run

The API key and Slack tokens never go into Nix or git. Register them once on the guest, typing the values instead of pasting them into the command line:

```bash
read -rs RELAX_API_KEY && export RELAX_API_KEY
openshell provider create --name relax --type relax --credential RELAX_API_KEY

read -rs SLACK_BOT_TOKEN && export SLACK_BOT_TOKEN
read -rs SLACK_APP_TOKEN && export SLACK_APP_TOKEN
openshell provider create --name slack --type slack --credential SLACK_BOT_TOKEN --credential SLACK_APP_TOKEN

read -rs GITHUB_TOKEN && export GITHUB_TOKEN
openshell provider create --name github --type github --credential GITHUB_TOKEN

# Claude subscription token: run `claude setup-token` anywhere, then type it here
read -rs CLAUDE_CODE_OAUTH_TOKEN && export CLAUDE_CODE_OAUTH_TOKEN
openshell provider create --name claude --type claude-code --credential CLAUDE_CODE_OAUTH_TOKEN
```

The GitHub token is a fine-grained personal access token with its resource owner set to the account or organization of the repositories, limited to selected repositories. The profile allows reads and writes, push included, so the token's repositories and permissions are what limit the agent.

The profiles must exist before `provider create`; the first start of `hermes-sandbox.service` imports them and then stops with "provider ... is not registered". Non-secret but personal settings (`SLACK_ALLOWED_USERS`, `SLACK_HOME_CHANNEL`) go into `/var/lib/hermes-sandbox/settings.env` as `KEY=value` lines. Then:

```bash
sudo systemctl restart hermes-sandbox
journalctl -u hermes-sandbox -f
openshell sandbox get hermes
```

Hermes strips `GITHUB_TOKEN` and `GH_TOKEN` from the commands it runs, so `gh` and git need a stored login in Hermes' home instead. Once the sandbox is up, log `gh` in with the token placeholder (`gh` refuses to store a login while `GITHUB_TOKEN` is set) and make it git's credential helper:

```bash
openshell sandbox exec -n hermes -- sh -c 'printenv GITHUB_TOKEN | env -u GITHUB_TOKEN -u GH_TOKEN /usr/bin/gh auth login --with-token && env -u GITHUB_TOKEN -u GH_TOKEN /usr/bin/gh auth status'
openshell sandbox exec -n hermes -- /usr/bin/gh auth setup-git
```

Both land in `/opt/data` (`.config/gh/hosts.yml`, `.gitconfig`). The stored value is the placeholder, not the token, and it belongs to this sandbox: log in again after recreating the sandbox or updating the `github` provider. `setup-git` only needs to run once.

### Changing it

Network rules in `policy.yaml` apply on the next rebuild. A new image tag, `config.yaml`, the filesystem/process part of the policy or the settings need a new sandbox: `openshell sandbox delete hermes && sudo systemctl restart hermes-sandbox`. Profiles are only imported when missing, so after editing one, update it with `openshell provider profile update`.

Hermes state (`/opt/data`, its `HERMES_HOME`) is a bind mount of `/mnt/shared/hermes-home`, the virtiofs share of the macmini's `~/tart-shared/hermes-home`, so it survives deleting the sandbox or the VM. Create that directory on the macmini before the first run. The gateway allows bind mounts for this (`modules/nixos/openshell/gateway.toml`); a bind mount bypasses the sandbox's filesystem policy for the mounted path.

## How provisioning works

tart publishes no NixOS image, so the guest has to be installed rather than
cloned. The installation runs entirely over SSH from a throwaway builder VM:

1. `tart create --linux tart-hermes` — an empty disk, never booted
2. a builder VM is cloned from a stock Linux image and started with that disk
   attached as a second drive (`--disk`), where it appears as `/dev/vdb`
3. Nix is installed in the builder and this working tree is copied over
4. `disko-install --flake path:~/nix-config#tart-hermes --disk main /dev/vdb`
   partitions the disk, installs the system and writes the bootloader
5. the builder is deleted; `tart-hermes` now boots on its own

| Variable | Default | Meaning |
|---|---|---|
| `VM_NAME` / `ATTR` | `tart-hermes` | tart VM name and flake attribute |
| `BUILDER_IMAGE` | `ghcr.io/cirruslabs/ubuntu:latest` | image used for the builder |
| `BUILDER_USER` / `BUILDER_PASSWORD` | `admin` / `admin` | credentials of that image |
| `CPU` / `MEMORY` / `DISK_SIZE` | `4` / `8192` / `30` | target VM hardware, must match `local.tart.vms.tart-hermes` |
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

- Until the VM is provisioned the LaunchAgent logs
  `VM tart-hermes does not exist yet, waiting for provisioning` every 30s and does
  nothing else.
- The NAT address changes between boots. For a stable address either set
  `local.tart.vms.tart-hermes.net = "bridged"` and use a DHCP reservation, or install
  Tailscale in the guest.
- Growing the disk: raise `local.tart.vms.tart-hermes.diskSize`, then extend the
  partition and the ext4 filesystem inside the guest. `tart set --disk-size`
  cannot shrink a disk.
- To share a host directory, set
  `local.tart.vms.tart-hermes.directories.src.path = "/Users/hlts2/src";` — it shows
  up in the guest as a virtiofs mount.
