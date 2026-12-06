# Hardened Enterprise DevSecOps Pipeline — Bank Discount Assignment

## Overview
This repository demonstrates a zero-trust, air-gapped (מנותק רשת) DevSecOps CI/CD pipeline for an internal banking microservice (`ledger-health-service`), engineered for environments with **no outbound internet access** and **strict network/domain isolation** between build runners and production targets.

## Architecture & Promotion Flow
```text
[ Air-Gapped Build Zone ]                   [ DMZ Staging ]                [ Isolated Prod Domain ]
1. Offline Trivy SCA (local DB)   --->  2. Podman Build & Push  --->  4. Internal ArgoCD Pulls Manifest
2. Offline Checkov IaC Scan             3. Cosign HSM Sign + SBOM     5. Kyverno Verifies Cosign + SHA-256
                                          (No inbound SSH/WinRM!)       6. Restricted Pod + NetworkPolicy

```

## Key Security Controls

- **Application Stub (`app/main.py`):** Minimal 28-line FastAPI service validating internal PostgreSQL connectivity via `/health`, running as non-root UID `10001` with `readOnlyRootFilesystem: true` and `capabilities.drop: ["ALL"]`.
- **Air-Gapped SCA (`devsecops-pipeline.yml`):** Executes Trivy with `--offline-scan --skip-db-update --skip-java-db-update` against a locally mounted vulnerability database, enforces a `< 48h` DB freshness check, blocks unignored `CRITICAL` CVEs (`cryptography==41.0.0` included as demonstration), and supports expiring, `CODEOWNERS`-governed exceptions in `security/.trivyignore.yaml`.
- **Offline IaC Hardening (`iac/k8s/` + Checkov):** Enforces Kubernetes `restricted` Pod Security Standards, `RuntimeDefault` seccomp profile, `automountServiceAccountToken: false`, and zero-trust default-deny `NetworkPolicy` validated offline via `checkov --skip-download`.
- **Cross-Domain Pull Promotion (`gitops/prod/`):** Eliminates cross-firewall push connections by staging Cosign-signed immutable `@sha256` digests and CycloneDX SBOM attestations in a DMZ registry for pull-based GitOps deployment.
