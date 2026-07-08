# 02 — Image signing & signature enforcement (cosign + Sysdig, image in GHCR)

**Covers:** C2.3 & C3.1 (deploy of unsigned image is **blocked** + alert "unsigned image"),
C2C3.3 & C2C3.4 (reject unsigned/modified artifact + signature-mismatch details),
C12.1–C12.4 (admission-control blocking of non-compliant images / YAML bypass attempts).

The demo image lives in **GitHub Container Registry (GHCR)** attached to this repo:
`ghcr.io/dacesmo/sysdig-pov/signed-app`.

## How Sysdig does it

Sysdig signature verification is **powered by cosign** and runs **at admission** in
**Cluster Shield**. You create an **Image Signature Validation** policy in Sysdig Secure and
paste your **cosign public key (PEM)** into it — no Fulcio/Rekor/OIDC infra required for the
keyed flow. The policy runs at the **Admission Control** stage and can **Warn** or **Reject**.
When an unsigned (or tampered) image is deployed, admission is rejected and an admission event
is generated. Note the **15-minute signature cache** — if you re-sign mid-demo, wait or use a
new tag.

Docs: [Image Signature Validation](https://docs.sysdig.com/en/docs/sysdig-secure/policies/supply_chain_policies/image-signature-validation/) ·
[Admission Controller](https://docs.sysdig.com/en/sysdig-secure/admission-controller/)

## Step 1 — Generate a key pair

```bash
brew install cosign          # or: go install github.com/sigstore/cosign/v2/cmd/cosign@latest
export COSIGN_PASSWORD=''     # empty password for the demo keeps it non-interactive
cosign generate-key-pair      # -> cosign.key (private) and cosign.pub (public)
```
`cosign.pub` is the file whose **contents** you paste into Sysdig (Step 4).

## Step 2 — Log in to GHCR

Create a GitHub **Personal Access Token (classic)** with `write:packages` + `read:packages`
(Settings → Developer settings → Tokens). Then:
```bash
export GITHUB_TOKEN=<your PAT>
echo "$GITHUB_TOKEN" | docker login ghcr.io -u dacesmo --password-stdin
```

## Step 3 — Build, push & sign (one command)

`build-sign-push.sh` builds, pushes to GHCR, and cosign-signs the **digest** (never the tag):
```bash
export OWNER=dacesmo GITHUB_TOKEN=<your PAT>
./build-sign-push.sh
# prints the signed digest -> paste it into signed-deploy.yaml
```
Manual equivalent:
```bash
IMAGE=ghcr.io/dacesmo/sysdig-pov/signed-app:v1
docker build -t "$IMAGE" . && docker push "$IMAGE"
DIGEST=$(docker inspect --format='{{index .RepoDigests 0}}' "$IMAGE")
cosign sign --key cosign.key --yes "$DIGEST"   # signature stored back in GHCR
cosign verify --key cosign.pub "$DIGEST"
```

## Step 3b — Let EKS pull the image

GHCR packages are **private by default**. Pick one:
- **Simplest (demo):** GitHub → repo **Packages → signed-app → Package settings → Change
  visibility → Public**. No pull secret needed.
- **Keep private:** create a pull secret and reference it in the deployments:
  ```bash
  kubectl create secret docker-registry ghcr-cred -n demo \
    --docker-server=ghcr.io --docker-username=dacesmo --docker-password="$GITHUB_TOKEN"
  ```
  (`imagePullSecrets: [{name: ghcr-cred}]` is already present but commented in the manifests.)

## Step 4 — Create the Sysdig policy (paste the public key)

1. Sysdig Secure → **Policies → Threat Detection → Vulnerability/Supply-chain policies**
   → **Image Signature Validation** → **+ New Policy** (name it `Require cosign signature`).
2. **Verifier / trust root:** choose **Public key** and paste the full contents of
   `cosign.pub` (the `-----BEGIN PUBLIC KEY----- … -----END PUBLIC KEY-----` block).
3. **Scope:** limit to `ghcr.io/dacesmo/sysdig-pov/*` so you don't block the whole cluster.
4. **Stage:** **Admission Control**. **Action:** **Reject** (use **Warn** first if you want to
   show a softer mode, then switch to Reject for the "blocked" result).
5. Save. (Signature state is cached ~15 min.)

## Step 5 — Demo

```bash
# a) Unsigned tag -> REJECTED at admission ("unsigned image")
kubectl apply -f unsigned-deploy.yaml
#   -> admission webhook denies it; show the error in the CLI AND the event in
#      Sysdig Secure -> Events (Admission Control), reason: signature not found / unsigned.

# b) Signed digest -> ADMITTED
kubectl apply -f signed-deploy.yaml
kubectl get pods -n demo -l app=signed-app   # Running
```

**C12.3/C12.4 bypass attempt:** edit `unsigned-deploy.yaml` to point at the tag instead of the
signed digest, or add `imagePullPolicy: IfNotPresent` — admission still rejects it because the
resolved image has no valid signature. Show that editing the YAML doesn't get you past the gate.

**C2C3.4 tamper demo:** re-push a *different* image to the same `:v1` tag **without** re-signing
→ deploy → rejected with a signature-mismatch/not-found reason.

## Files
- `Dockerfile` — trivial nginx app to sign (labeled so the GHCR package links to the repo).
- `build-sign-push.sh` — GHCR login + build + push + sign by digest.
- `unsigned-deploy.yaml` — references the unsigned `:v1` tag (gets blocked).
- `signed-deploy.yaml` — references the signed **digest** (gets admitted; fill in the digest).
