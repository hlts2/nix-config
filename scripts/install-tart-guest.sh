# Provision a tart NixOS guest on the Mac that runs it, unattended.
#
# Apple's Virtualization.framework never recovers from an in-guest kexec, so the
# standard nixos-anywhere bootstrap hangs right after the jump, and tart exposes
# only VZEFIBootLoader, so the host cannot hand a kernel to the guest either.
# Booting the NixOS ISO would work but needs two lines typed in a VM window.
#
# Instead a throwaway builder VM is started with the (still empty) disk of the
# target VM attached as a second drive. Nix is installed in the builder, this
# flake is copied over, and disko-install partitions and installs onto that
# drive. Nothing has to be typed anywhere and the target VM is never booted
# until it already contains NixOS.
#
#   nix run .#install-tart-guest <name>
#
# <name> is both the tart VM and the nixosConfigurations attribute. Its
# hardware comes from the macmini's `local.tart.vms`, which the flake passes in
# as JSON through VMS.

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
die() {
  echo "$*" >&2
  exit 1
}

[[ $# -eq 1 ]] || die "usage: install-tart-guest <name>"
VM_NAME="$1"
ATTR="$VM_NAME"

vm="$(jq -e --arg name "$VM_NAME" '.[$name]' <<<"$VMS")" ||
  die "'$VM_NAME' is not in local.tart.vms of hosts/macmini"
CPU="$(jq -r .cpu <<<"$vm")"
MEMORY="$(jq -r .memory <<<"$vm")"
DISK_SIZE="$(jq -r .diskSize <<<"$vm")"

BUILDER_NAME="${BUILDER_NAME:-${VM_NAME}-builder}"
BUILDER_IMAGE="${BUILDER_IMAGE:-ghcr.io/cirruslabs/ubuntu:latest}"
BUILDER_USER="${BUILDER_USER:-admin}"
BUILDER_PASSWORD="${BUILDER_PASSWORD:-admin}"
BUILDER_CPU="${BUILDER_CPU:-4}"
BUILDER_MEMORY="${BUILDER_MEMORY:-8192}"
FLAKE_DIR="${FLAKE_DIR:-$PWD}"
export TART_HOME="${TART_HOME:-$HOME/.tart}"

SSH_OPTS=(-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5)

command -v tart >/dev/null || die "tart is not in PATH"
[[ -f "$FLAKE_DIR/flake.nix" ]] || die "no flake.nix in $FLAKE_DIR (set FLAKE_DIR)"

builder_ssh() {
  sshpass -p "$BUILDER_PASSWORD" ssh "${SSH_OPTS[@]}" "$BUILDER_USER@$builder_ip" "$@"
}

# ---------------------------------------------------------------- target disk
if [[ -d "$TART_HOME/vms/$VM_NAME" ]]; then
  log "VM '$VM_NAME' already exists, reusing its disk"
else
  log "Creating empty VM '$VM_NAME' (${DISK_SIZE}G)"
  tart create --linux "$VM_NAME" --disk-size "$DISK_SIZE"
fi
tart set "$VM_NAME" --cpu "$CPU" --memory "$MEMORY"

target_disk="$TART_HOME/vms/$VM_NAME/disk.img"
[[ -f "$target_disk" ]] || die "no disk image at $target_disk"

# -------------------------------------------------------------------- builder
log "Preparing builder VM '$BUILDER_NAME'"
tart delete "$BUILDER_NAME" 2>/dev/null || true
tart clone "$BUILDER_IMAGE" "$BUILDER_NAME"
tart set "$BUILDER_NAME" --cpu "$BUILDER_CPU" --memory "$BUILDER_MEMORY"

log "Booting the builder with $VM_NAME's disk attached"
tart run "$BUILDER_NAME" --no-graphics --disk="$target_disk" &
builder_pid=$!

cleanup() {
  kill "$builder_pid" 2>/dev/null || true
  wait "$builder_pid" 2>/dev/null || true
  tart stop "$BUILDER_NAME" 2>/dev/null || true
  tart delete "$BUILDER_NAME" 2>/dev/null || true
}
trap cleanup EXIT

builder_ip="$(tart ip "$BUILDER_NAME" --wait 180)"
log "Builder address: $builder_ip"

log "Waiting for SSH"
reachable=false
for _ in $(seq 1 60); do
  if builder_ssh true 2>/dev/null; then
    reachable=true
    break
  fi
  sleep 5
done
[[ $reachable == true ]] || die "the builder never became reachable at $builder_ip"

builder_ssh "test -b /dev/vdb" || die "the target disk did not show up as /dev/vdb in the builder"

# ------------------------------------------------------------------ provision
log "Installing Nix in the builder"
builder_ssh 'command -v nix >/dev/null 2>&1 || test -x /nix/var/nix/profiles/default/bin/nix || \
  curl --proto "=https" --tlsv1.2 -sSfL https://nixos.org/nix/install | sh -s -- --daemon --yes'

log "Copying the flake to the builder"
tar -C "$FLAKE_DIR" --exclude .git --exclude .direnv --exclude result -czf - . |
  builder_ssh 'rm -rf ~/nix-config && mkdir -p ~/nix-config && tar -C ~/nix-config -xzf -'

# disko-install runs the bootloader installer in a chroot where systemd-boot's
# check-mountpoints cannot see /boot, so partition with disko and install with
# nixos-install, which is the same path the installer ISO uses.
log "Partitioning /dev/vdb and installing .#$ATTR (this takes a while)"
builder_ssh "sudo bash -s" <<REMOTE
set -euo pipefail
# nixos-install hands this PATH to the chroot it installs the bootloader in.
# On a NixOS installer /run/current-system/sw/bin is already there; on this
# builder it is not, and without it the chroot cannot find mount(8).
export PATH=/nix/var/nix/profiles/default/bin:/run/current-system/sw/bin:\$PATH
flake="path:/home/$BUILDER_USER/nix-config#$ATTR"

nix --extra-experimental-features 'nix-command flakes' \
  run github:nix-community/disko -- \
  --mode destroy,format,mount --yes-wipe-all-disks \
  --flake "\$flake" --argstr device /dev/vdb

nix --extra-experimental-features 'nix-command flakes' \
  shell nixpkgs#nixos-install-tools -c \
  nixos-install --root /mnt --flake "\$flake" --no-root-passwd --no-channel-copy

umount -R /mnt
REMOTE

log "Installation finished, discarding the builder"
cleanup
trap - EXIT

log "Done. '$VM_NAME' now contains NixOS and the LaunchAgent will boot it."
