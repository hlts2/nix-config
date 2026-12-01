# Create and provision the tart NixOS guest on macmini, end to end.
#
# tart has no NixOS image, so a stock Linux image is used as a seed and
# nixos-anywhere kexecs into the NixOS installer, partitions the disk with
# disko and installs hosts/tart1. No ISO, no GUI, no manual steps.
#
# SSH_KEY is mandatory and has no default: it selects the private key used for
# root access during the installation, so a general purpose key is never picked
# up by accident. Everything else is overridable too, e.g.
#
#   SSH_KEY=~/.ssh/id_tart MEMORY=12288 ./scripts/install-tart1.sh

VM_NAME="${VM_NAME:-tart1}"
FLAKE="${FLAKE:-.#tart1}"
SEED_IMAGE="${SEED_IMAGE:-ghcr.io/cirruslabs/ubuntu:latest}"
SEED_USER="${SEED_USER:-admin}"
SEED_PASSWORD="${SEED_PASSWORD:-admin}"
CPU="${CPU:-4}"
MEMORY="${MEMORY:-8192}"
DISK_SIZE="${DISK_SIZE:-30}"
SSH_KEY="${SSH_KEY:-}"
export TART_HOME="${TART_HOME:-$HOME/.tart}"

SSH_OPTS=(-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR)

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }

if ! command -v tart >/dev/null; then
  echo "tart is not in PATH" >&2
  exit 1
fi

if [[ -z "$SSH_KEY" ]]; then
  cat >&2 <<'EOF'
SSH_KEY is not set.

Set it to the private key used to reach the guest during installation, e.g.

    ssh-keygen -t ed25519 -f ~/.ssh/id_tart -C "hlts2@macmini-tart"
    SSH_KEY=~/.ssh/id_tart nix run .#install-tart1

The matching public key must also be listed in
hosts/tart1/default.nix (openssh.authorizedKeys.keys).
EOF
  exit 1
fi

if [[ ! -f "$SSH_KEY" ]]; then
  echo "missing private key: $SSH_KEY" >&2
  exit 1
fi

if [[ ! -f "$SSH_KEY.pub" ]]; then
  echo "missing public key: $SSH_KEY.pub" >&2
  exit 1
fi

if [[ -d "$TART_HOME/vms/$VM_NAME" ]]; then
  log "VM '$VM_NAME' already exists, reusing it"
else
  log "Cloning $SEED_IMAGE into '$VM_NAME'"
  tart clone "$SEED_IMAGE" "$VM_NAME"
  tart set "$VM_NAME" --cpu "$CPU" --memory "$MEMORY" --disk-size "$DISK_SIZE"
fi

log "Booting '$VM_NAME' headless"
tart run "$VM_NAME" --no-graphics &
run_pid=$!

stop_vm() {
  kill "$run_pid" 2>/dev/null || true
  wait "$run_pid" 2>/dev/null || true
}
trap stop_vm EXIT

log "Waiting for the guest to obtain an address"
ip="$(tart ip "$VM_NAME" --wait 120)"
log "Guest address: $ip"

log "Waiting for SSH on the seed system"
for _ in $(seq 1 60); do
  if sshpass -p "$SEED_PASSWORD" ssh "${SSH_OPTS[@]}" "$SEED_USER@$ip" true 2>/dev/null; then
    break
  fi
  sleep 5
done

log "Authorising root login with $SSH_KEY.pub"
pubkey="$(cat "$SSH_KEY.pub")"
sshpass -p "$SEED_PASSWORD" ssh "${SSH_OPTS[@]}" "$SEED_USER@$ip" \
  "sudo install -d -m 700 /root/.ssh \
   && echo '$pubkey' | sudo tee /root/.ssh/authorized_keys >/dev/null \
   && sudo chmod 600 /root/.ssh/authorized_keys"

log "Installing NixOS from $FLAKE (closure is built on the guest)"
nix run github:nix-community/nixos-anywhere -- \
  --flake "$FLAKE" \
  --build-on remote \
  --ssh-option StrictHostKeyChecking=no \
  --ssh-option UserKnownHostsFile=/dev/null \
  --kexec-extra-flags "--kexec-syscall" \
  -i "$SSH_KEY" \
  "root@$ip"

log "Installation finished, shutting the VM down"
stop_vm
trap - EXIT
tart stop "$VM_NAME" 2>/dev/null || true

log "Done. Enable local.tart on macmini and run: darwin-rebuild switch --flake .#macmini"
