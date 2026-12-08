# The Hermes image adapted to OpenShell's Docker driver, built by
# hermes-sandbox.service (../hermes-sandbox.sh). The driver runs the sandbox as
# the image's USER and uses its WORKDIR as the workspace, which must be writable
# by that user; the upstream image has USER root and WORKDIR /opt/hermes.
ARG BASE
FROM ${BASE}
# The image's hermes user; must match process.run_as_user in policy.yaml.
USER 10000:10000
# OpenShell-managed workspace. Hermes' state is in /opt/data (bind mount).
WORKDIR /sandbox
