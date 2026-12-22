# Ubuntu guest for NemoHermes (`tart-ubuntu`)

A headless Ubuntu 24.04 VM under tart on the macmini, used to run [NemoHermes](https://docs.nvidia.com/nemoclaw/latest/user-guide/hermes/get-started/quickstart.md): NVIDIA NemoClaw with Hermes Agent as the agent, inside an OpenShell sandbox (default-deny egress, credentials kept outside the sandbox, Hermes messaging gateway supervised by OpenShell).

| Item | Value |
|---|---|
| Started by the host | `local.tart.vms.tart-ubuntu` in `hosts/macmini/default.nix` (`modules/darwin/virtualisation/tart.nix`); not declared at the moment, see below |
| Image | `ghcr.io/cirruslabs/ubuntu:24.04`, cloned by the LaunchAgent on first start |
| Configuration | by hand, inside the guest (this file); not managed by Nix |
| Network | bridged on `en0` |

The guest is not a NixOS host on purpose: the NemoClaw installer assumes `apt-get`, and Ubuntu 24.04 is the only Linux distribution NemoClaw validates. NemoClaw is alpha (early preview), and arm64 is only validated on DGX Spark/Station, so treat this VM as an experiment.

## 0. Declare the VM

The VM is not part of the configuration right now. To bring it back, add it next to `vms.tart-hermes` in `hosts/macmini/default.nix`:

```nix
local.tart.vms.tart-ubuntu = {
  image = "ghcr.io/cirruslabs/ubuntu:24.04";
  cpu = 4;
  memory = 8192;
  diskSize = 50;
  net = "bridged";
  bridgedInterface = "en0";
};
```

## 1. Lock down the stock image

The cirruslabs image ships with the user `admin`, password `admin`, and password SSH login. Since the VM is bridged onto the LAN, fix this before anything else.

```bash
darwin-rebuild switch --flake .#macmini   # the LaunchAgent clones and starts tart-ubuntu
tart ip tart-ubuntu
ssh admin@$(tart ip tart-ubuntu)                 # password: admin
```

Inside the guest:

```bash
passwd                                     # replace the default password
mkdir -p ~/.ssh && chmod 700 ~/.ssh
echo '<your ssh public key>' >> ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys
```

Check that key login works from the macmini in a second terminal, then turn off password login:

```bash
echo 'PasswordAuthentication no' | sudo tee /etc/ssh/sshd_config.d/99-no-password.conf
echo 'KbdInteractiveAuthentication no' | sudo tee -a /etc/ssh/sshd_config.d/99-no-password.conf
sudo systemctl restart ssh
```

## 2. Check the OpenShell host requirements

```bash
uname -r                                   # 6.2 or newer (Landlock ABI 3)
cat /sys/kernel/security/lsm               # must contain landlock
```

Install Docker Engine (28.0 or newer) following Docker's Ubuntu instructions if it is not there yet, and make sure it works without `sudo`:

```bash
docker version --format '{{.Server.Version}}'
```

## 3. Install NemoHermes

```bash
export NEMOCLAW_DISABLE_TELEMETRY=1        # telemetry is on by default
curl -fsSL https://www.nvidia.com/nemoclaw.sh | NEMOCLAW_AGENT=hermes NEMOCLAW_SANDBOX_NAME=my-hermes bash
```

If the installer prints `newgrp docker`, run it (or log in again) before continuing. To install first and configure later, pass `--defer-onboarding` and run `nemohermes onboard` afterwards.

Choices in the onboarding flow:

- Inference provider: "Other OpenAI-compatible endpoint", base URL `https://api.relax.ai/v1`, model `Kimi-K25`, key from `RELAX_API_KEY` (entered as the compatible-endpoint key). The key stays outside the sandbox.
- Messaging: Telegram (`TELEGRAM_BOT_TOKEN`) and/or Slack (`SLACK_BOT_TOKEN`, `SLACK_APP_TOKEN`), with the matching network preset.
- Network policy tier: Restricted or Balanced; avoid Open.

Do not copy the old `~/.agents/.hermes/.env` into the sandbox: secrets belong to NemoClaw's provider/channel setup, not to files the agent can read.

## 4. Use it

The dashboard (port 18789) and the OpenAI-compatible API (port 8642, `http://127.0.0.1:8642/v1`) are forwarded to the guest's loopback only. Reach them from the macmini over SSH:

```bash
ssh -L 18789:127.0.0.1:18789 -L 8642:127.0.0.1:8642 admin@$(tart ip tart-ubuntu)
curl -sf http://127.0.0.1:8642/health
```

## 5. After a reboot

NemoClaw does not guarantee automatic recovery after a host reboot. When the macmini or the VM restarts, log in and run:

```bash
nemohermes my-hermes recover
```

## Open questions

- Whether the Telegram/Slack connections stay up 24/7 without intervention.
- Whether NemoClaw works on generic arm64 (only DGX Spark/Station are validated).
- How to migrate the existing Hermes state (`~/.agents/.hermes`: memories, skills, sessions) into `/sandbox/.hermes`.

## Removing it

Drop `local.tart.vms.tart-ubuntu` from `hosts/macmini/default.nix` and run `darwin-rebuild switch --flake .#macmini` first; otherwise the LaunchAgent clones a fresh copy as soon as the VM is gone. Then:

```bash
tart stop tart-ubuntu; tart delete tart-ubuntu
```
