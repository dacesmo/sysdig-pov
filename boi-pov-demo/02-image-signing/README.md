# 02 — Image signing & signature enforcement (cosign + Sysdig)

**Covers:** C2.3 & C3.1 (deploy of unsigned image is **blocked** + alert "unsigned image"),
C2C3.3 & C2C3.4 (reject unsigned/modified artifact + signature-mismatch details),
C12.1–C12.4 (admission-control blocking of non-compliant images / YAML bypass attempts).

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

## Step 2 — Build & push the demo image

```bash
export REGISTRY=<acct>.dkr.ecr.<region>.amazonaws.com
export REPO=demo/signed-app
aws ecr get-login-password --region <region> | docker login --username AWS --password-stdin $REGISTRY
aws ecr create-repository --repository-name $REPO --region <region> 2>/dev/null || true

docker build -t $REGISTRY/$REPO:v1 .
docker push $REGISTRY/$REPO:v1
```

## Step 3 — Sign the image (by digest — always sign the digest, not the tag)

`build-sign-push.sh` does steps 2–3 in one shot. Manually:
```bash
DIGEST=$(docker inspect --format='{{index .RepoDigests 0}}' $REGISTRY/$REPO:v1)
cosign sign --key cosign.key --yes "$DIGEST"
cosign verify --key cosign.pub "$DIGEST"   # local sanity check
```

## Step 4 — Create the Sysdig policy (paste the public key)

1. Sysdig Secure → **Policies → Threat Detection → Vulnerability/Supply-chain policies**
   → **Image Signature Validation** → **+ New Policy** (name it `Require cosign signature`).
2. **Verifier / trust root:** choose **Public key** and paste the full contents of
   `cosign.pub` (the `-----BEGIN PUBLIC KEY----- … -----END PUBLIC KEY-----` block).
3. **Scope:** limit to your registry/repo (e.g. `$REGISTRY/demo/*`) so you don't block the
   whole cluster.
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
- `Dockerfile` — trivial app to sign.
- `build-sign-push.sh` — build + push + sign by digest.
- `unsigned-deploy.yaml` — references the unsigned `:v1` tag (gets blocked).
- `signed-deploy.yaml` — references the signed **digest** (gets admitted; fill in the digest).
