#!/usr/bin/env bash
# Build, push, and cosign-sign the demo image to GHCR (signs the DIGEST, not the tag).
# Prereqs: docker, cosign, and a GitHub PAT with `write:packages` (and `read:packages`).
# Run `cosign generate-key-pair` first (produces cosign.key / cosign.pub).
set -euo pipefail

OWNER="${OWNER:-dacesmo}"
IMAGE_REPO="${IMAGE_REPO:-sysdig-pov/signed-app}"   # -> ghcr.io/dacesmo/sysdig-pov/signed-app
TAG="${TAG:-v1}"
REGISTRY="ghcr.io"
IMAGE="$REGISTRY/$OWNER/$IMAGE_REPO:$TAG"
export COSIGN_PASSWORD="${COSIGN_PASSWORD:-}"

: "${GITHUB_TOKEN:?export GITHUB_TOKEN=<PAT with write:packages,read:packages>}"

echo ">> logging in to GHCR as $OWNER"
echo "$GITHUB_TOKEN" | docker login "$REGISTRY" -u "$OWNER" --password-stdin
# cosign uses the same credential store; also export for keyless-free push of the signature.
export COSIGN_REGISTRY_TOKEN="$GITHUB_TOKEN"

echo ">> building $IMAGE"
docker build -t "$IMAGE" .

echo ">> pushing $IMAGE"
docker push "$IMAGE"

# Resolve the immutable digest that was just pushed.
DIGEST=$(docker inspect --format='{{index .RepoDigests 0}}' "$IMAGE")
echo ">> signing $DIGEST"
cosign sign --key cosign.key --yes "$DIGEST"   # signature is stored back in GHCR

echo ">> verifying"
cosign verify --key cosign.pub "$DIGEST"

echo
echo "Signed digest (put this in signed-deploy.yaml):"
echo "  $DIGEST"
echo
echo "Reminder: make the package public (Repo -> Packages -> signed-app -> Package settings"
echo "-> Change visibility -> Public) OR add an imagePullSecret so EKS can pull it."
