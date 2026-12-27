#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
if (( $# > 1 )); then
  echo "Usage: bash scripts/check-deploy.sh [helm-example.yaml]" >&2
  exit 2
fi
# Ignore local Compose overrides and credentials. Only the synthetic key should reach config.
clean=(env -i "PATH=$PATH" "HOME=$HOME")
with_key=("${clean[@]}" ENDERDASH_AGENT_KEY=validation-placeholder)
image=ghcr.io/enderdash-com/enderdash-agent
compose=(docker compose --env-file /dev/null -f agent/compose.yaml)
pinned=$("${with_key[@]}" docker compose --env-file agent/compose.env.example -f agent/compose.yaml config --images)
[[ "$pinned" == "$image:"* && "${pinned##*:}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
[[ "$("${with_key[@]}" "${compose[@]}" config --images)" == "$image:latest" ]]
[[ "$("${with_key[@]}" ENDERDASH_AGENT_VERSION=2.1.22 "${compose[@]}" config --images)" == "$image:2.1.22" ]]
if "${clean[@]}" "${compose[@]}" config --quiet 2>/dev/null; then
  echo "Expected Compose to reject a missing agent key" >&2
  exit 1
fi

if [[ $# -eq 1 ]]; then
  [[ "$pinned" == "$image:$(yq -r '.image.tag' "$1")" ]] || {
    echo "The Compose and Helm example versions differ" >&2
    exit 1
  }
fi

for variant in base readonly; do
  manifest=$(kubectl kustomize "agent/kustomize/$variant")
  deployment=$(yq -N 'select(.kind == "Deployment") | .spec.template.spec.containers[] | select(.name == "agent")' <<<"$manifest")
  [[ "$(yq -r '.image' <<<"$deployment")" == "$image:latest" ]]
  [[ "$(yq -r '.env[] | select(.name == "ENDERDASH_AGENT_KEY") | .valueFrom.secretKeyRef.key' <<<"$deployment")" == agentKey ]]
  [[ "$(yq -r '.env[] | select(.name == "ENDERDASH_AGENT_KEY") | .valueFrom.secretKeyRef.name' <<<"$deployment")" == enderdash-agent ]]
  if [[ "$variant" == readonly ]]; then
    verbs=$(yq -N -r 'select(.kind == "ClusterRole") | .rules[].verbs[]' <<<"$manifest" | sort -u)
    [[ "$verbs" == $'get\nlist\nwatch' ]]
  fi
done
echo "Validated $pinned, latest, rollback and both Kustomize variants"
