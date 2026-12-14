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
# Coding agents and tools from the VM's /nix/store, bind-mounted read-only.
# Appended, so the image's own binaries (e.g. /usr/bin/curl, which policy.yaml
# matches by path) keep precedence.
ARG TOOLS
ENV PATH=${PATH}:${TOOLS}/bin
# The image's hermes user; must match process.run_as_user in policy.yaml.
USER 10000:10000
# OpenShell-managed workspace. Hermes' state is in /opt/data (bind mount).
WORKDIR /sandbox
