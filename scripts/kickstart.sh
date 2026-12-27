#!/bin/bash
set -eo pipefail

###########################################
# Kickstart Script
# This script sets up the ArgoCD environment by building and applying
# CRDs, creating necessary namespaces and secrets, and deploying the
# ArgoCD application. It waits for workloads to roll out and displays
# the initial admin password for ArgoCD.
###########################################

# Once GitOps owns the installation, a second field manager would conflict.
appset_crd=$(kubectl get crd applicationsets.argoproj.io --ignore-not-found -o name)
if [[ -n "$appset_crd" ]]; then
    appset=$(kubectl -n argocd get applicationset homelab-apps --ignore-not-found -o name)
    if [[ -n "$appset" ]]; then
        echo "Already bootstrapped. Use Argo CD to sync argocd-apps."
        exit 0
    fi
fi

# Build and apply CRDs
echo "Building and applying CRDs..."
kustomize build "${PWD}/overlays/argocd" --enable-helm > install_argocd.yaml
yq 'select(.kind == "CustomResourceDefinition")' install_argocd.yaml > crds.yaml
echo '---' >> crds.yaml
kustomize build "${PWD}/argocd/crds/monitoring" >> crds.yaml
kubectl apply --server-side -f crds.yaml
kubectl wait --for=condition=Established --timeout=60s -f crds.yaml

# Ensure the argocd namespace exists
echo "Creating namespace..."
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -

# Deploy Sealed Secrets controller (needed before secrets can be sealed)
echo "Deploying Sealed Secrets controller..."
kubectl create namespace infra --dry-run=client -o yaml | kubectl apply -f -
helm repo add sealed-secrets https://bitnami-labs.github.io/sealed-secrets
helm repo update
helm upgrade --install sealed-secrets sealed-secrets/sealed-secrets \
    --namespace infra \
    --set fullnameOverride=sealed-secrets-controller \
    --wait

# Build and apply the rest of the application
echo "Building and applying ArgoCD application resources..."
yq 'select(.kind != "CustomResourceDefinition" and .kind != "ApplicationSet")' install_argocd.yaml |
    kubectl apply --server-side -n argocd -f -

# Wait for workloads, not the completed Redis init Job, before handing off to GitOps.
kubectl -n argocd rollout status deployment --all --timeout=300s
kubectl -n argocd rollout status statefulset --all --timeout=300s
yq 'select(.kind == "ApplicationSet")' install_argocd.yaml | kubectl apply --server-side -n argocd -f -

echo "----------------------------------------------------"
echo "ArgoCD secret password:"
kubectl get secrets/argocd-initial-admin-secret -n argocd --template={{.data.password}} | base64 -d
echo ""

# To temporarily expose the ArgoCD UI before the ingressroute is active, run the following command:
# kubectl port-forward svc/argocd-server -n argocd --address 0.0.0.0 8080:443
