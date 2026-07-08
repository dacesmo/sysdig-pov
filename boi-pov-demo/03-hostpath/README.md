# 03 — Detect hostPath mount (custom Falco rule + K8s audit)

**Covers:** C9.1 (flag hostPath usage), C9.2 (alert includes **path + namespace**).

Not covered out-of-the-box, but easy with a **custom Falco rule on the Kubernetes Audit
Log** source — exactly the approach noted in the RFP mapping. Bonus talking point: **ECS
Fargate doesn't support hostPaths at all**, so this class of risk simply can't exist there.

## Setup (once)

1. Confirm Cluster Shield has the audit feed on (`features.audit.enabled=true` — see root
   README prereqs).
2. Load `falco-rule-hostpath.yaml` into Sysdig:
   - **Policies → Rules → Manage Rules → + Add Rule**, type **Falco**, source
     **Kubernetes Audit Log**. Paste the rule.
   - **Policies → Threat Detection → + New Policy**, source **Kubernetes Audit Log**, add the
     rule *"K8s Pod Created With hostPath Volume (Demo)"*, action **Notify**.

## Demo

```bash
kubectl apply -f hostpath-pod.yaml
```

**Point at on screen** (Sysdig Secure → *Events*, filter to the K8s Audit policy):
- Event *"Pod created with hostPath volume"*.
- The output line shows **`hostPaths=/`** and **`namespace=demo`** — that's C9.2 satisfied
  (path + namespace in the alert), plus the user who created it and the image.

## Optional — block it at admission (ties into C12)

If you'd rather **prevent** it, set the policy action to **Reject** at the Admission Control
stage instead of Notify. Re-applying `hostpath-pod.yaml` then fails admission.

## Cleanup
```bash
kubectl delete -f hostpath-pod.yaml --ignore-not-found
```
