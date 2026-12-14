# Bring the Hermes OpenShell sandbox to the declared state. Run by
# hermes-sandbox.service (./hermes.nix), which sets:
#   IMAGE         upstream Hermes image reference
#   DOCKERFILE    adapts IMAGE to OpenShell, built locally as hermes-openshell
#   TOOLS         store path whose bin/ is added to the sandbox's PATH
#   PROFILES_DIR  provider profiles (*.yaml, file name = profile id)
#   POLICY        sandbox policy
#   CONFIG        Hermes config.yaml
#   PROVIDERS     space-separated provider names that must be registered
#   PASS_ENV      space-separated optional settings passed to the sandbox
#   DATA_DIR      host directory bind-mounted as /opt/data (HERMES_HOME)
# Secrets are never handled here: providers are registered by hand once
# (docs/tart-hermes.md) and the gateway keeps them.

# shellcheck disable=SC2153 # set by hermes-sandbox.service
read -ra providers <<<"$PROVIDERS"
# shellcheck disable=SC2153 # set by hermes-sandbox.service
read -ra pass_env <<<"$PASS_ENV"

echo "waiting for the OpenShell gateway"
until curl -sf http://127.0.0.1:8081/readyz >/dev/null; do sleep 2; done
openshell gateway add http://127.0.0.1:8080 --name openshell-docker >/dev/null 2>&1 || true

for profile in "$PROFILES_DIR"/*.yaml; do
  id="$(basename "$profile" .yaml)"
  if ! openshell provider profile describe "$id" >/dev/null 2>&1; then
    echo "importing provider profile $id"
    openshell provider profile import -f "$profile"
  fi
done

missing=0
for provider in "${providers[@]}"; do
  if ! openshell provider get "$provider" >/dev/null 2>&1; then
    echo "provider '$provider' is not registered; see docs/tart-hermes.md" >&2
    missing=1
  fi
done
[ "$missing" -eq 0 ] || exit 1

openshell policy lint "$POLICY"

# Hermes reads $HERMES_HOME/config.yaml, and HERMES_HOME (/opt/data) is
# DATA_DIR bind-mounted, so the config is placed from here.
install -m 644 "$CONFIG" "$DATA_DIR/config.yaml"

# Cached after the first build; the gateway uses the local image as is
# (image_pull_policy = "if_not_present").
# shellcheck disable=SC2153 # set by hermes-sandbox.service
image="hermes-openshell:${IMAGE##*:}"
echo "building $image from $IMAGE"
# shellcheck disable=SC2153 # set by hermes-sandbox.service
docker build --quiet --build-arg BASE="$IMAGE" --build-arg TOOLS="$TOOLS" \
  -t "$image" - <"$DOCKERFILE" >/dev/null

if openshell sandbox get hermes >/dev/null 2>&1; then
  openshell sandbox start hermes >/dev/null 2>&1 || true
  # Only network_policies apply live; filesystem/process changes, a new image
  # or a new config.yaml need the sandbox to be recreated.
  openshell policy set hermes --policy "$POLICY" --wait
  exit 0
fi

args=(
  --name hermes
  --from "$image"
  --policy "$POLICY"
  --cpu 2
  --memory 4Gi
  --detach
  --restart-policy on-failure
  # The image sets these, and the sandbox's main process gets them, but
  # `openshell sandbox exec` does not; pass them so both agree on the Hermes
  # home and the runtime dir holding the gateway's control socket.
  --env HERMES_HOME=/opt/data
  --env XDG_RUNTIME_DIR=/tmp/hermes-runtime
  --env HOME=/opt/data
  # /nix/store: the tools in TOOLS (and their dependencies) live there.
  --driver-config-json "{\"docker\":{\"mounts\":[{\"type\":\"bind\",\"source\":\"$DATA_DIR\",\"target\":\"/opt/data\",\"read_only\":false},{\"type\":\"bind\",\"source\":\"/nix/store\",\"target\":\"/nix/store\",\"read_only\":true}]}}"
)
for provider in "${providers[@]}"; do
  args+=(--provider "$provider")
done
for name in "${pass_env[@]}"; do
  if [ -n "${!name:-}" ]; then
    args+=(--env "$name=${!name}")
  fi
done

# The image's entrypoint starts s6-overlay, which needs root; the sandbox runs
# as UID 10000 (the image's hermes user, see ./openshell/Dockerfile), so skip
# it and start the gateway from the venv directly.
echo "creating sandbox hermes from $image"
openshell sandbox create "${args[@]}" -- /opt/hermes/.venv/bin/hermes gateway run
