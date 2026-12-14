# The Hermes image adapted to OpenShell's Docker driver, built by
# hermes-sandbox.service (../hermes-sandbox.sh). The driver runs the sandbox as
# the image's USER and uses its WORKDIR as the workspace, which must be writable
# by that user; the upstream image has USER root and WORKDIR /opt/hermes.
ARG BASE
FROM ${BASE}
# XDG_RUNTIME_DIR: the gateway puts its control socket here. The image's root
# entrypoint (skipped in the sandbox) would hand it to the hermes user.
USER root
RUN install -d -o 10000 -g 10000 -m 700 /tmp/hermes-runtime
# Claude Code from Anthropic's apt repository (stable channel), for Hermes to
# delegate coding to. Docker caches this layer; rebuild without the cache to
# upgrade. The sandbox cannot write /usr, so the CLI must not update itself.
RUN install -d -m 0755 /etc/apt/keyrings \
 && curl -fsSL https://downloads.claude.ai/keys/claude-code.asc -o /etc/apt/keyrings/claude-code.asc \
 && echo "deb [signed-by=/etc/apt/keyrings/claude-code.asc] https://downloads.claude.ai/claude-code/apt/stable stable main" \
      >/etc/apt/sources.list.d/claude-code.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends claude-code \
 && rm -rf /var/lib/apt/lists/*
ENV DISABLE_AUTOUPDATER=1
# GitHub CLI from GitHub's apt repository, for the github provider (git is in
# the base image). Cached like the layer above.
RUN curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
      -o /etc/apt/keyrings/githubcli-archive-keyring.gpg \
 && chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg \
 && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
      >/etc/apt/sources.list.d/github-cli.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends gh \
 && rm -rf /var/lib/apt/lists/*
# The image's hermes user; must match process.run_as_user in policy.yaml.
USER 10000:10000
# OpenShell-managed workspace. Hermes' state is in /opt/data (bind mount).
WORKDIR /sandbox
