# 01 — Crypto-mining detection (well-known binary) + Container Drift

**Covers:** C5.1 (anomalous CPU/network), C5.2 ("crypto-mining threat" category), and
*Identify & Prevent Container Drift* (the miner binary is not part of the original image).

**Well-known binary:** [**XMRig**](https://github.com/xmrig/xmrig) — the canonical Monero
miner. Sysdig's managed rules detect it by binary name/hash *and* by the **Stratum** mining
protocol on the wire, so it lights up multiple detections at once. This is stronger than a
synthetic event generator because it produces real miner behaviour.

> The container never needs to *successfully* mine. Just launching XMRig and letting it
> attempt the Stratum handshake is enough to trigger detection. Use the dummy wallet below
> (or any throwaway) — do **not** point it at a wallet you care about.

## Build & push the image (reproducible, from the official release)

`Dockerfile` fetches the signed official XMRig release binary onto a minimal base — nothing
obfuscated, so it's safe to show the customer exactly what's in it.

```bash
export REGISTRY=<acct>.dkr.ecr.<region>.amazonaws.com
export REPO=demo/xmrig
aws ecr get-login-password --region <region> | docker login --username AWS --password-stdin $REGISTRY
aws ecr create-repository --repository-name $REPO --region <region> 2>/dev/null || true

docker build -t $REGISTRY/$REPO:latest .
docker push $REGISTRY/$REPO:latest
```

Then set the image in `xmrig-miner.yaml` (replace `REGISTRY/REPO`).

## Option A — miner as the workload (simplest)

```bash
kubectl apply -f xmrig-miner.yaml
kubectl logs -n demo deploy/xmrig-miner -f   # you'll see XMRig banner + stratum connect attempts
```

**Point at on screen** (Sysdig Secure → *Threats* / *Events*):
- Event **"Crypto Mining Activity"** / **"Detect crypto miners using the Stratum protocol"**.
- The **Cryptomining (ML)** policy detection (anomalous behaviour, C5.1).
- Open the event → **Process tree**: `xmrig` with the pool address in the command line.
- Network: outbound connection on the mining port (anomalous network, C5.1).

## Option B — Container Drift (recommended finale; covers drift too)

Start an innocent workload, then introduce the miner at runtime so it *drifts* from the image:

```bash
kubectl run drift-demo -n demo --image=ubuntu:22.04 --command -- sleep infinity
# wait for Running, then:
kubectl exec -n demo -it drift-demo -- bash -c '
  apt-get update && apt-get install -y curl xz-utils &&
  curl -fsSL -o /tmp/x.tar.gz https://github.com/xmrig/xmrig/releases/download/v6.21.3/xmrig-6.21.3-linux-x64.tar.gz &&
  tar -xf /tmp/x.tar.gz -C /tmp && /tmp/xmrig-6.21.3/xmrig --url=pool.demo.invalid:3333 --user=DEMO --coin=monero'
```

**Point at on screen:**
- **Drift Control** detection — *"executable ran that was not part of the original image"*
  (this is the "container drifting from its original form" note in your mapping).
- Simultaneously the **crypto-mining** detections from Option A.

## Optional — automatic response

In Sysdig Secure → *Response Actions*, attach **Kill Process** / **Pause Container** to the
crypto-mining policy, re-run, and show the pod being killed automatically. Great closer for
the "Respond with Automatic Response Actions" optional use case.

## Cleanup
```bash
kubectl delete -f xmrig-miner.yaml --ignore-not-found
kubectl delete pod drift-demo -n demo --ignore-not-found
```
