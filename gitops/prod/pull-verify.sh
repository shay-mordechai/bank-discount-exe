#!/usr/bin/env bash
set -euo pipefail

# Executed inside the isolated production domain (pull-only; zero inbound SSH/WinRM from CI).
MANIFEST_FILE="${1:-gitops/prod/release-manifest.yaml}"
DEPLOYMENT_FILE="${2:-iac/k8s/deployment.yaml}"
COSIGN_PUB_KEY="${COSIGN_PUB_KEY:-/etc/pki/cosign/discount-internal.pub}"

# 1. Extract and strictly validate immutable @sha256 digest from promoted DMZ manifest
IMAGE_REF=$(python3 - "$MANIFEST_FILE" << 'PYEOF'
import pathlib, re, sys, yaml

data = yaml.safe_load(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
spec = data["spec"]
ref = f"{spec['targetRegistry']}/{spec['repository']}@{spec['immutableDigest']}"
if not re.match(r"^prod-registry\.bank-internal\.local/core-banking/ledger-health@sha256:[0-9a-f]{64}$", ref):
    sys.exit(f"FAIL-CLOSED: Invalid or unpinned image reference: {ref}")
print(ref)
PYEOF
)

# 2. Offline Cosign signature verification against administrator-owned public key
echo "Verifying Cosign signature offline for ${IMAGE_REF}..."
cosign verify \
  --key "${COSIGN_PUB_KEY}" \
  --insecure-ignore-tlog \
  "${IMAGE_REF}" >/dev/null

# 3. Pin verified digest into Kubernetes manifest and apply rollout
python3 - "$IMAGE_REF" "$DEPLOYMENT_FILE" << 'PYEOF'
import pathlib, re, sys

new_ref, path = sys.argv[1], pathlib.Path(sys.argv[2])
content = path.read_text(encoding="utf-8")
updated, count = re.subn(
    r"image:\s+prod-registry\.bank-internal\.local/core-banking/ledger-health@sha256:[0-9a-f]{64}",
    f"image: {new_ref}",
    content,
)
if count != 1:
    sys.exit("FAIL-CLOSED: Unable to pin verified digest into deployment manifest.")
path.write_text(updated, encoding="utf-8")
PYEOF

echo "Verified digest pinned to ${DEPLOYMENT_FILE}:${IMAGE_REF}"
