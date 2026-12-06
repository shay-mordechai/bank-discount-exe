# Hardened Enterprise DevSecOps Pipeline — Bank Discount Assignment

## Overview
This repository demonstrates a zero-trust, air-gapped DevSecOps CI/CD pipeline for an internal banking microservice (`ledger-health-service`), engineered for environments with **no outbound internet access** and **strict network/domain isolation** between build runners and production targets.

## Architecture & Promotion Flow
```text
[ Air-Gapped Build Zone ]                   [ DMZ Staging ]                [ Isolated Prod Domain ]
1. Offline Trivy SCA (local DB)   --->  2. Container Build & SBOM    --->  4. Prod Pull Agent / ArgoCD
2. Offline Checkov IaC Scan             3. Cosign KMS Sign (Offline)       5. Offline Cosign + SHA-256 Verify
                                          (No inbound SSH/WinRM!)          6. Restricted Pod + NetworkPolicy

```

## Key Security Controls

- **Application Stub (`app/main.py`):** Minimal 34-line FastAPI service validating internal PostgreSQL connectivity via `/health` using a mounted read-only secret file, running as non-root UID `10001` with `readOnlyRootFilesystem: true` and `capabilities.drop: ["ALL"]`.
- **Air-Gapped SCA & Policy Governance (`devsecops-pipeline.yml`):** Executes Trivy with `--network=none --offline-scan --skip-db-update --skip-java-db-update` against a locally mounted vulnerability database, enforces a `< 48h` DB freshness check, blocks unignored `CRITICAL` CVEs (`PyYAML==5.3.1` / `CVE-2020-14343` included as demonstration), and governs 7-day expiring exceptions via `CODEOWNERS` in `security/.trivyignore.yaml`.
- **CI/CD Control Plane Hardening:** Enforces global default-deny `permissions: {}` with job-scoped least privilege, full 40-character commit SHA pinning for workflow actions, `persist-credentials: false`, and serialized concurrency.
- **Offline IaC Hardening (`iac/k8s/` + Checkov):** Enforces Kubernetes `restricted` Pod Security Standards, `RuntimeDefault` seccomp profile, `automountServiceAccountToken: false`, mounted read-only secret files, and zero-trust default-deny `NetworkPolicy` validated offline via `checkov --skip-download`.
- **Cross-Domain Pull Promotion (`gitops/prod/`):** Eliminates cross-firewall push connections by staging Cosign-signed immutable `@sha256` digests and CycloneDX SBOM attestations in a DMZ registry, verified offline on the production side (`gitops/prod/pull-verify.sh`) before rollout.
