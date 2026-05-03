#!/usr/bin/env bash
# =============================================================================
# setup.sh — Local GitOps cluster bootstrap
#
# Prerequisites (must be installed before running):
#   - Docker          https://docs.docker.com/get-docker/
#   - kubectl         https://kubernetes.io/docs/tasks/tools/
#   - kind            https://kind.sigs.k8s.io/docs/user/quick-start/
#   - (optional) yq   https://github.com/mikefarah/yq
#
# Usage:
#   chmod +x setup.sh
#   ./setup.sh
# =============================================================================

set -euo pipefail

# ── Colour helpers ────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; BOLD='\033[1m'; RESET='\033[0m'

info()    { echo -e "${CYAN}[INFO]${RESET}  $*"; }
success() { echo -e "${GREEN}[OK]${RESET}    $*"; }
warn()    { echo -e "${YELLOW}[WARN]${RESET}  $*"; }
error()   { echo -e "${RED}[ERROR]${RESET} $*" >&2; exit 1; }

# ── Configuration ─────────────────────────────────────────────────────────────
CLUSTER_NAME="gitops-demo"
ARGOCD_NAMESPACE="argocd"
ARGOCD_VERSION="v2.11.2"   # pin to a known-good release
ARGOCD_MANIFEST="https://raw.githubusercontent.com/argoproj/argo-cd/${ARGOCD_VERSION}/manifests/install.yaml"
ARGOCD_APP_MANIFEST="argocd/argocd-app.yaml"

# ── Dependency checks ─────────────────────────────────────────────────────────
check_deps() {
  info "Checking required dependencies..."
  local missing=()
  for cmd in docker kubectl kind; do
    if ! command -v "$cmd" &>/dev/null; then
      missing+=("$cmd")
    fi
  done
  if [[ ${#missing[@]} -gt 0 ]]; then
    error "Missing required tools: ${missing[*]}. Please install them and re-run."
  fi
  success "All required dependencies found."
}

# ── Kind cluster ──────────────────────────────────────────────────────────────
create_cluster() {
  if kind get clusters 2>/dev/null | grep -q "^${CLUSTER_NAME}$"; then
    warn "Kind cluster '${CLUSTER_NAME}' already exists — skipping creation."
  else
    info "Creating Kind cluster '${CLUSTER_NAME}'..."
    # Write a minimal Kind config that exposes ports for local testing
    cat <<EOF | kind create cluster --name "${CLUSTER_NAME}" --config=-
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
nodes:
  - role: control-plane
    kubeadmConfigPatches:
      - |
        kind: InitConfiguration
        nodeRegistration:
          kubeletExtraArgs:
            node-labels: "ingress-ready=true"
    extraPortMappings:
      - containerPort: 80
        hostPort: 8080
        protocol: TCP
      - containerPort: 443
        hostPort: 8443
        protocol: TCP
EOF
    success "Cluster '${CLUSTER_NAME}' created."
  fi

  # Point kubectl at the new cluster
  kubectl cluster-info --context "kind-${CLUSTER_NAME}" >/dev/null
  success "kubectl context set to 'kind-${CLUSTER_NAME}'."
}

# ── ArgoCD installation ───────────────────────────────────────────────────────
install_argocd() {
  info "Creating namespace '${ARGOCD_NAMESPACE}'..."
  kubectl create namespace "${ARGOCD_NAMESPACE}" --dry-run=client -o yaml \
    | kubectl apply -f -

  info "Installing ArgoCD ${ARGOCD_VERSION}..."
  kubectl apply -n "${ARGOCD_NAMESPACE}" -f "${ARGOCD_MANIFEST}"

  info "Waiting for ArgoCD server deployment to be available (timeout: 5 min)..."
  kubectl rollout status deployment/argocd-server \
    -n "${ARGOCD_NAMESPACE}" \
    --timeout=300s
  success "ArgoCD server is ready."
}

# ── Deploy the ArgoCD Application manifest ────────────────────────────────────
apply_argocd_app() {
  if [[ -f "${ARGOCD_APP_MANIFEST}" ]]; then
    info "Applying ArgoCD Application manifest..."
    kubectl apply -f "${ARGOCD_APP_MANIFEST}"
    success "ArgoCD Application manifest applied."
  else
    warn "'${ARGOCD_APP_MANIFEST}' not found — skipping. Apply it manually after updating the repoURL."
  fi
}

# ── Retrieve the initial admin password ──────────────────────────────────────
get_admin_password() {
  info "Retrieving initial ArgoCD admin password..."
  local password
  password=$(kubectl get secret argocd-initial-admin-secret \
    -n "${ARGOCD_NAMESPACE}" \
    -o jsonpath="{.data.password}" | base64 --decode)
  echo "${password}"
}

# ── Print summary ─────────────────────────────────────────────────────────────
print_summary() {
  local password="$1"
  echo ""
  echo -e "${BOLD}${GREEN}════════════════════════════════════════════════════${RESET}"
  echo -e "${BOLD}  GitOps Demo Cluster — Setup Complete!${RESET}"
  echo -e "${BOLD}${GREEN}════════════════════════════════════════════════════${RESET}"
  echo ""
  echo -e "  ${BOLD}ArgoCD UI${RESET}"
  echo -e "  Run the following command to start port-forwarding:"
  echo ""
  echo -e "  ${CYAN}kubectl port-forward svc/argocd-server -n argocd 8080:443${RESET}"
  echo ""
  echo -e "  Then open: ${BOLD}https://localhost:8080${RESET}"
  echo ""
  echo -e "  ${BOLD}Credentials${RESET}"
  echo -e "  Username : ${BOLD}admin${RESET}"
  echo -e "  Password : ${BOLD}${YELLOW}${password}${RESET}"
  echo ""
  echo -e "  ${BOLD}Next Steps${RESET}"
  echo -e "  1. Edit ${CYAN}argocd/argocd-app.yaml${RESET} and set your GitHub repoURL."
  echo -e "  2. Add the following secrets to your GitHub repository:"
  echo -e "     • ${CYAN}DOCKERHUB_USERNAME${RESET} — your Docker Hub username"
  echo -e "     • ${CYAN}DOCKERHUB_TOKEN${RESET}    — a Docker Hub access token"
  echo -e "     • ${CYAN}GH_PAT${RESET}             — a GitHub Personal Access Token (repo scope)"
  echo -e "  3. Push a change to ${CYAN}main${RESET} to trigger the CI/CD pipeline."
  echo ""
  echo -e "${BOLD}${GREEN}════════════════════════════════════════════════════${RESET}"
}

# ── Main ──────────────────────────────────────────────────────────────────────
main() {
  echo -e "${BOLD}${CYAN}"
  echo "  ╔═══════════════════════════════════════╗"
  echo "  ║   GitOps Demo — Cluster Bootstrap     ║"
  echo "  ╚═══════════════════════════════════════╝"
  echo -e "${RESET}"

  check_deps
  create_cluster
  install_argocd
  apply_argocd_app

  local password
  password=$(get_admin_password)
  print_summary "${password}"
}

main "$@"
