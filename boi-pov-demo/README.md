# Sysdig PoV — Demo Runbook

End-to-end demo assets for the BoI RFP use cases. Everything runs against your existing
**EKS cluster** (with the Sysdig agent / **Cluster Shield** installed) plus a **GitHub** repo
for the Code-to-Cloud portion.

## Use-case coverage

| Module | Demo asset | RFP IDs covered |
|--------|-----------|-----------------|
| [01-crypto-mining](01-crypto-mining/) | XMRig miner workload + drift exec | **C5.1, C5.2** (crypto-mining) + *Identify & Prevent Container Drift* |
| [02-image-signing](02-image-signing/) | cosign-signed image + Image Signature Validation policy | **C2.3, C3.1** (enforce signing), **C2C3.3, C2C3.4** (artifact integrity), **C12.1–C12.4** (admission control) |
| [03-hostpath](03-hostpath/) | Pod with `hostPath` volume + custom Falco rule (K8s audit) | **C9.1, C9.2** (detect hostPath) |
| [04-code2cloud-github](04-code2cloud-github/) | Terraform (public ingress) + GitHub Actions IaC scan + gated `dev→integration→main` | **C2C2.1–C2C2.5** (IaC), **C2C6.1–C2C6.4** (unified "no public ingress"), **C2C3.1/3.2** (pipeline tampering), **C2C4.3/4.4** (drift) |

## Prerequisites (do once, before the demo)

1. **Sysdig agent + Cluster Shield on EKS.** Cluster Shield provides both runtime detection
   *and* the admission controller used for image-signing and non-compliant-image blocking.
   ```bash
   helm repo add sysdig https://charts.sysdig.com && helm repo update
   helm upgrade --install sysdig-agent sysdig/sysdig-deploy \
     --namespace sysdig-agent --create-namespace \
     --set global.sysdig.accessKey=<AGENT_ACCESS_KEY> \
     --set global.sysdig.region=<YOUR_REGION> \
     --set global.kspm.deploy=true \
     --set clusterShield.enabled=true \
     --set clusterShield.cluster_shield.features.admission_control.enabled=true \
     --set clusterShield.cluster_shield.features.audit.enabled=true
   ```
   > `features.audit.enabled=true` turns on the **Kubernetes audit** feed that the custom
   > hostPath rule (module 03) needs. `admission_control.enabled=true` is required for
   > modules 02 and 03/12 (blocking).

2. **A Sysdig Secure API token** (Settings → Sysdig Secure API Token) exported as
   `SYSDIG_SECURE_TOKEN`, and your region API URL as `SYSDIG_SECURE_URL`
   (e.g. `https://us2.app.sysdig.com` / `https://eu1.app.sysdig.com`).

3. **An image registry** the cluster can pull from (ECR recommended since you're on EKS).
   Export `REGISTRY=<acct>.dkr.ecr.<region>.amazonaws.com` and a `REPO` per module.

4. **Enable the managed policies** in Sysdig Secure → *Policies → Threat Detection*:
   *Sysdig Runtime Threat Detection*, *Sysdig Runtime Notable Events*, the **Cryptomining
   (ML)** policy, and **Drift Control**. These are on by default in most trials — just confirm.

## Suggested live-demo flow (≈35–40 min)

The story: *"follow one insecure change from a developer's laptop all the way to a running
workload — Sysdig catches it at every stage."* Run modules **04 → 02 → 03 → 01** so you go
left-to-right across the SDLC (shift-left first, runtime last):

1. **Code to Cloud (module 04) — 12 min.** Open a PR from `dev` that adds a security group
   with `0.0.0.0/0` ingress. GitHub Action runs the Sysdig IaC scan → **PR blocked** with the
   violated rule ("no public ingress"). Fix it, merge `dev→integration→main`; `main` auto-runs
   `terraform apply`. Then show the same resource in Sysdig **CSPM** and demo **drift** by
   editing the SG in the AWS console. *(C2C2.x, C2C6.1–6.3, C2C4.3/4.4)*

2. **Supply chain / image signing (module 02) — 8 min.** `kubectl apply` an **unsigned**
   image → admission controller **rejects** it, event says *unsigned image*. Sign the same
   image with cosign, apply again → **admitted**. *(C2.3, C3.1, C2C3.3/3.4, C12.1–12.4)*

3. **Misconfiguration / hostPath (module 03) — 5 min.** Deploy the pod with a `hostPath`
   mount → custom Falco rule fires an event including **path + namespace** (and optionally the
   admission controller blocks it). *(C9.1, C9.2)*

4. **Runtime threat — crypto-mining (module 01) — 8 min.** The finale. Start the XMRig
   workload → Sysdig fires **crypto-mining** + anomalous network, and because the binary
   wasn't in the original image you also get a **Drift** detection. Show the process tree,
   then (optional) trigger an **automatic response action** to kill/pause the pod.
   *(C5.1, C5.2 + Container Drift)*

Each module folder has its own `README.md` with copy-paste commands and "what to point at
on screen."

## Cleanup

```bash
kubectl delete -f 01-crypto-mining/xmrig-miner.yaml --ignore-not-found
kubectl delete -f 03-hostpath/hostpath-pod.yaml --ignore-not-found
kubectl delete -f 02-image-signing/signed-deploy.yaml -f 02-image-signing/unsigned-deploy.yaml --ignore-not-found
cd 04-code2cloud-github/terraform && terraform destroy   # tears down the AWS demo resources
```
