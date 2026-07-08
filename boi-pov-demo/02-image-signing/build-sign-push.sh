#!/usr/bin/env bash
# Build, push, and cosign-sign the demo image (signs the DIGEST, not the tag).
# Prereqs: docker, cosign, aws cli logged in to ECR. Run cosign generate-key-pair first.
set -euo pipefail

: "${REGISTRY:?set REGISTRY=<acct>.dkr.ecr.<region>.amazonaws.com}"
REPO="${REPO:-demo/signed-app}"
TAG="${TAG:-v1}"
IMAGE="$REGISTRY/$REPO:$TAG"
export COSIGN_PASSWORD="${COSIGN_PASSWORD:-}"

echo ">> building $IMAGE"
docker build -t "$IMAGE" .

echo ">> pushing $IMAGE"
docker push "$IMAGE"

# Resolve the immutable digest that was just pushed.
DIGEST=$(docker inspect --format='{{index .RepoDigests 0}}' "$IMAGE")
echo ">> signing $DIGEST"
cosign sign --key cosign.key --yes "$DIGEST"

echo ">> verifying"
cosign verify --key cosign.pub "$DIGEST"

echo
echo "Signed digest (put this in signed-deploy.yaml):"
echo "  $DIGEST"
