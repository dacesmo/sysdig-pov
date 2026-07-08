# 04 — Code to Cloud: IaC scanning + gated GitHub pipeline

**Covers:** C2C2.1–2.3 (detect insecure IaC), C2C2.4/2.5 (enforce policy-as-code + explain the
rule), C2C6.1–6.3 (unified "no public ingress" blocks PR → build → deploy), C2C3.1/3.2
(pipeline tampering / mandatory gate), and the drift talking point C2C4.3/4.4.

## Repository layout

```
04-code2cloud-github/
├── terraform/                 # AWS IaC: SG with public ingress + S3 bucket
└── .github/workflows/
    ├── iac-scan.yml           # PR gate on dev / integration / main  (blocks merge)
    └── terraform-apply.yml    # push to main -> re-scan gate -> terraform apply
```

## Branch strategy: `dev → integration → main`

```
feature ─▶ dev ─(PR, IaC scan must pass)─▶ integration ─(PR, IaC scan must pass)─▶ main ─▶ terraform apply
```

- **`iac-scan.yml`** runs on **every PR** into `dev`, `integration`, and `main`. With
  `stop-on-failed-policy-eval: true` it fails the check when the Sysdig IaC policy fails
  (e.g. public ingress) → the PR **cannot be merged**.
- **`terraform-apply.yml`** runs **only on push to `main`**: it re-runs the scan as a final
  gate, then automatically `terraform apply`s if the gate passes.

### Branch protection (makes the gate real — set once in repo Settings → Branches)

For **each** of `dev`, `integration`, `main`:
- ✅ *Require a pull request before merging*
- ✅ *Require status checks to pass* → select **`Sysdig IaC Scan / iac-scan`**
- ✅ *Do not allow bypassing the above settings* (this is what defeats the "modify the YAML
  to skip the scan" tampering attempt — C2C3.1/3.2; the check is required, not optional).

## One-time setup

1. Push this folder to a GitHub repo (`terraform/` and `.github/` at the repo root).
2. Repo **Settings → Secrets and variables → Actions**:
   - `SYSDIG_SECURE_TOKEN` — Sysdig Secure API token.
   - `SYSDIG_SECURE_URL` — e.g. `https://eu1.app.sysdig.com`.
   - `AWS_DEPLOY_ROLE_ARN` — IAM role for OIDC (or swap for `AWS_ACCESS_KEY_ID`/`SECRET`).
3. In Sysdig Secure → **Posture → Policies**, ensure an **IaC/posture policy** with a
   control that fails on **public ingress** (e.g. *"Security group allows ingress from
   0.0.0.0/0"*) is in scope. To make "no public ingress" your own named rule, use the
   `sysdig-posture` skill to author a custom control + policy.
4. Create the branches: `main`, `integration`, `dev`.

## Live demo script

1. **Show the violation blocks the PR (C2C2.x, C2C6.1).**
   The repo ships with `allow_public_ingress = true` (SG open to `0.0.0.0/0`). From a feature
   branch, open a PR into `dev`. The **Sysdig IaC Scan** check runs and **fails** — open the
   run logs / PR annotation to show the failed control and its **explanation** (C2C2.5).

2. **Fix and promote.**
   Set `allow_public_ingress = false` in `terraform/variables.tf` (or the `main.tf` CIDR),
   push. Scan passes → merge PR into `dev`. Open PR `dev → integration` (scan runs again),
   merge. Open PR `integration → main`, merge.

3. **`main` auto-deploys (C2C6.3).**
   The merge to `main` triggers **Terraform Apply (main)**: it re-scans (gate) then runs
   `terraform apply`. Show the created SG + S3 bucket in AWS.

4. **Cloud posture + drift (C2C4.1, C2C4.3/4.4).**
   In Sysdig Secure → **Posture / Inventory**, find the new security group — it's now scanned
   at runtime. Then in the **AWS console**, manually edit the SG back to `0.0.0.0/0`. Sysdig's
   ongoing CSPM scan re-flags it — that's the drift between declared IaC and actual state.
   *(Note per your mapping: showing the finding tied back to the exact IaC line/PR requires
   the Sysdig↔GitHub integration; the posture re-flag itself does not.)*

## Cleanup
```bash
cd terraform && terraform destroy -auto-approve
```
