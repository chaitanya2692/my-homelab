---
description: Prepare a K3s host, hand a fresh installation to Argo CD and verify the revision it actually deploys.
---

# 🧰 Could I build it twice?

If I gave you my Git repo and an empty Ubuntu machine, at what point would you need to call me?

On October 25, 2024 I added a host bootstrap script in [PR #24](https://github.com/chaitanya2692/my-homelab/pull/24) and Nextcloud in [PR #25](https://github.com/chaitanya2692/my-homelab/pull/25). Same day. One change made it easier to replace the machine. The other gave me an excellent reason to care about what was on it.

I added Argo CD in March 2025 in [PR #30](https://github.com/chaitanya2692/my-homelab/pull/30). Now there are two answers to “how do I install this?” The first time I have to install the thing that reads Git. Every time after that, **it already reads Git**.

!!! warning "Already running homelab-apps?"
    Go straight to [Changing a running cluster](rebuild.md#changing-a-running-cluster). Don't bootstrap the host again or use kickstart as an upgrade.

## :lucide-list-checks: Before the first install { #before-the-first-install }

I start on the Ubuntu VM on Proxmox VE with Git, sudo access and a reviewed copy of [my repository](https://github.com/chaitanya2692/my-homelab). Use your fork's URL instead if you intend to deploy changes. The scripts expect the repository root; they bootstrap the K3s guest, not the Proxmox guests themselves.

```sh
git clone https://github.com/chaitanya2692/my-homelab.git
cd my-homelab
less scripts/bootstrap.sh
lsblk -f
df -h /opt
```

[The bootstrap script](https://github.com/chaitanya2692/my-homelab/blob/main/scripts/bootstrap.sh) upgrades Ubuntu packages, runs external installers and sets up tools including Docker and Helm. On a new installation it disables K3s ServiceLB, bundled Traefik and local-storage. The repo supplies MetalLB, Traefik and its own local-path provisioner instead. It can copy the admin kubeconfig into the user's home directory and change shell startup files.

!!! warning "Check mounts and existing data first"
    `./scripts/bootstrap.sh` recursively changes ownership and mode under `/opt/cluster` to the invoking user and `755`. Existing files could become readable by other users. Don't run it over restored data or an existing kubeconfig without reviewing those effects.

After reviewing the script, run `./scripts/bootstrap.sh` on the Ubuntu VM. Sign out and back in so environment and group changes take effect. Check the tools and the **actual** cluster. This rebuild path does not recreate the Proxmox guests, router settings, Pi-hole DNS records or Home Assistant automations.

```sh
command -v git kubectl kustomize helm yq kubeconform kubeseal
kubectl config current-context
kubectl get nodes
kubectl get crd applicationsets.argoproj.io --ignore-not-found
ls -ld /opt/cluster/{htpc,infra,utils,monitoring}
ls -l /dev/dri/renderD128 /dev/net/tun
kustomize build overlays/argocd --enable-helm | yq 'select(.kind == "ApplicationSet") | .spec.template.spec.source'
```

- If the CRD exists, check `kubectl -n argocd get applicationset homelab-apps --ignore-not-found`. An existing set means stop. If only some controllers exist, investigate the partial installation first.
- Match the Ready node name to the [provisioner map](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/local-path-provisioner/configmap.yaml). Bootstrap creates `htpc`, `utils` and `infra`, **not** `monitoring`. Prepare the fourth path on the intended disk. A directory existing on the root filesystem doesn't mean the data disk mounted.
- Check the render node for Jellyfin and the tunnel device for Gluetun. The [GPU passthrough path](playback.md#jellyfin-gpu) gives the Ubuntu VM a virtual GPU function and exposes its render node to the Jellyfin pod. Review [LAN DNS](pihole.md#lan-dns), address reservations, Cloudflare access and [both TLS components](network.md#how-tls-reaches-each-route) for your environment.
- Inspect the rendered `repoURL` and `targetRevision`. Cloning a fork doesn't change the ApplicationSet. Set them in [the chart values](https://github.com/chaitanya2692/my-homelab/blob/main/argocd/values.yaml) and make sure the reviewed overlays are available on that remote ref **before** handing over control.

## :lucide-workflow: The first handoff { #the-first-handoff }

The first chicken-and-egg problem is an API. How can the media group create a PodMonitor if the monitoring group hasn't installed that kind of object yet?

```mermaid
flowchart TD
  A["Render Argo CD overlay"] --> B["Establish CRDs including monitor APIs"]
  B --> C["Install Sealed Secrets in infra"]
  C --> D["Wait for Argo CD workloads"]
  D --> E["Create homelab-apps"]
  E --> F["Five overlays reconcile in parallel"]
```

!!! warning "Mutating action: fresh installs only"
    [Kickstart](https://github.com/chaitanya2692/my-homelab/blob/main/scripts/kickstart.sh) writes to the selected cluster. Automated pruning can delete resources removed from the selected manifests. The script prints the initial Argo CD admin password. Use a private terminal without transcript capture. Keep it out of logs, issues and Git, and rotate or disable the bootstrap credential after first sign-in.

Only after preflight do I run `./scripts/kickstart.sh`. To find where it stopped, follow its order:

1. [The overlay](https://github.com/chaitanya2692/my-homelab/blob/main/overlays/argocd/kustomization.yaml) points to [argocd/kustomization.yaml](https://github.com/chaitanya2692/my-homelab/blob/main/argocd/kustomization.yaml). Kustomize renders the Helm chart locally into `install_argocd.yaml`. Argo CD isn't installed as a Helm release. If rendering fails, check Helm access, chart version and `--enable-helm` first.
2. The chart supplies Argo CD CRDs. [The CRD bundle](https://github.com/chaitanya2692/my-homelab/blob/main/argocd/crds/kustomization.yaml) adds cert-manager and Traefik. A [bootstrap-only bundle](https://github.com/chaitanya2692/my-homelab/blob/main/argocd/crds/monitoring/kustomization.yaml) seeds ServiceMonitor and PodMonitor. The script applies the CRDs server-side and waits up to 60 seconds for `Established`. Inspect `kubectl get crd` if a kind is still unknown. After handoff `monitoring-apps` owns those two CRDs.
3. Create `argocd` and `infra`, then install Sealed Secrets with Helm in `infra`. If the wait stalls, inspect `kubectl -n infra get deployments,pods`. This installs a controller, not the private key from another cluster.
4. Apply the remaining Argo CD objects except the ApplicationSet. Wait up to 300 seconds for Deployments and StatefulSets. Check `kubectl -n argocd get deployments,statefulsets,pods` for the controller that isn't ready.
5. Create `homelab-apps` last. Check the generated applications below. The five groups can now reconcile in parallel; the order of the list isn't a dependency or readiness guarantee.

The list generator in [`extraObjects`](https://github.com/chaitanya2692/my-homelab/blob/main/argocd/values.yaml) takes `path: htpc`, names the Application `htpc-apps`, reads [overlays/htpc](https://github.com/chaitanya2692/my-homelab/blob/main/overlays/htpc/kustomization.yaml) and targets namespace `htpc`. That overlay combines [base/htpc](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/kustomization.yaml) with production ingress. `overlays/argocd`, `overlays/infra`, `overlays/utils` and `overlays/monitoring` follow the same naming rule. Argo CD even manages its own installation.

`CreateNamespace` lets Argo create a missing destination namespace. `ApplyOutOfSyncOnly` limits application to objects that differ. `ServerSideApply` tracks field ownership at the API server. Automated sync includes pruning, but `selfHeal` isn't enabled. Reverting a manifest can't roll back a database transaction.

## :lucide-key-round: Sealing for another cluster { #sealing-for-another-cluster }

Here's the second chicken-and-egg problem. In April 2026 I put encrypted values in Git with [PR #685](https://github.com/chaitanya2692/my-homelab/pull/685). That's useful precisely because somebody with a clone and a brand-new controller **can't** read my secrets.

`kubeseal` encrypts for a controller's public key. I commit a `SealedSecret`; the controller uses its private key to create a Kubernetes `Secret`. A missing matching key can leave the SealedSecret unsynced and a dependent pod waiting for a Secret that never appears. Check status and references without dumping values:

```sh
kubectl config current-context
kubectl -n infra get deployment sealed-secrets-controller
kubectl -n htpc get sealedsecrets -o 'custom-columns=NAME:.metadata.name,SYNCED:.status.conditions[0].status'
kubectl -n htpc get pods
```

For recovery, check whether you restored the matching controller keys. For a different installation, supply your own values. Don't rotate an application encryption key casually: existing data may require that exact key.

1. Confirm the controller above is ready and the context is the intended target. In a private working copy prepare only the necessary plaintext Secret YAML under `base/`. Never stage it.
2. Run `./scripts/seal-secrets.sh`. [The helper](https://github.com/chaitanya2692/my-homelab/blob/main/scripts/seal-secrets.sh) searches all `*.yaml` under `base/` for `kind: Secret` and rewrites each matching file **in place**. It defaults to `sealed-secrets-controller` in `infra`. Its `cluster-wide` scope doesn't bind ciphertext to a name or namespace; it still needs a matching key.
3. Stop on any failure. Earlier files may already be encrypted while others remain plaintext. The [pre-commit hook](https://github.com/chaitanya2692/my-homelab/blob/main/.pre-commit-config.yaml) passes no filenames, so inspect every affected file, not just the one you edited. Verify `kind: SealedSecret` and encrypted data only before staging for review.
4. After reconciliation, check the SealedSecret condition and the dependent pods again. A synced object with an unready consumer calls for checking the referenced name, keys and namespace, not printing the Secret.

## :lucide-git-branch: Changing a running cluster { #changing-a-running-cluster }

Suppose I change Jellyfin's memory request in [its Deployment](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/jellyfin/deployment.yaml). From the repository root I preview the actual HTPC overlay and inspect just the resources:

```sh
kustomize build overlays/htpc --enable-helm |
  yq 'select(.kind == "Deployment" and .metadata.name == "jellyfin") | .spec.template.spec.containers[].resources'
./scripts/validate.sh
```

The local hooks include YAML and Markdown lint, sealing and gitleaks. In [PR CI](https://github.com/chaitanya2692/my-homelab/blob/main/.github/workflows/push.yml), both linters gate validation. YAML lint also gates TruffleHog. Validation and the secret scan must both pass before `test-build`. On a push to `main`, [merge CI](https://github.com/chaitanya2692/my-homelab/blob/main/.github/workflows/merge.yml) scans the change, builds the site and publishes the Pages artifact.

So if you can read this sentence, did my new Jellyfin request deploy? **No way to tell from this page.** Pages follows `main`. The checked-in ApplicationSet sets `targetRevision: argocd-helm`. Make the reviewed change available on the branch the Application actually tracks, then check reconciliation:

```sh
kubectl -n argocd get applications
kubectl -n argocd get applications -o custom-columns=NAME:.metadata.name,TARGET:.spec.source.targetRevision,RESOLVED:.status.sync.revision,SYNC:.status.sync.status,HEALTH:.status.health.status
```

For `htpc-apps`, compare `TARGET` (desired ref) and `RESOLVED` (commit used for comparison) with the intended change. `Synced` means the compared state agrees with Git under the configured diff rules. `Healthy` is the resource health assessment. A new revision can be synced while its pods are still progressing. Check the rollout before measuring the new setting.

For Argo CD itself, change `overlays/argocd` and its chart inputs through `argocd-apps`, **not** kickstart. The existing application-controller StatefulSet needs `controller.revisionHistoryLimit: 10`; Kubernetes rejects changing that field on this StatefulSet. The Kustomize patches also preserve immutable name-only selectors and container identities. Server-side apply merges containers by name, so a rename can add a second container instead of updating the old one.

## :lucide-terminal: What the scripts actually do { #what-the-scripts-actually-do }

| Script | Effect and boundary |
| --- | --- |
| [bootstrap.sh](https://github.com/chaitanya2692/my-homelab/blob/main/scripts/bootstrap.sh) | Changes the host, K3s, kubeconfig and storage permissions. |
| [kickstart.sh](https://github.com/chaitanya2692/my-homelab/blob/main/scripts/kickstart.sh) | Installs controllers and hands a fresh cluster to GitOps. Prints an admin credential. |
| [seal-secrets.sh](https://github.com/chaitanya2692/my-homelab/blob/main/scripts/seal-secrets.sh) | Rewrites discovered Secret manifests using the target controller. |
| [validate.sh](https://github.com/chaitanya2692/my-homelab/blob/main/scripts/validate.sh) | Parses YAML with yq, runs strict kubeconform skipping Secrets and missing schemas, builds Kustomizations with Helm enabled and removes generated chart directories. |
| [update-manifests.sh](https://github.com/chaitanya2692/my-homelab/blob/main/scripts/update-manifests.sh) | Can skip a clean checkout. Attempts in-place `components/` replacements, but current overlays use `environment/`. Builds only HTPC, utils, infra and Argo CD. `install.yaml` omits monitoring. |
| [deploy.sh](https://github.com/chaitanya2692/my-homelab/blob/main/scripts/deploy.sh) | Directly applies CRDs then other resources from `install.yaml`, outside the normal GitOps path. |
| [nuke.sh](https://github.com/chaitanya2692/my-homelab/blob/main/scripts/nuke.sh) | Destructive K3s uninstall and reinstall. Not a restore procedure. |

[Renovate](https://github.com/chaitanya2692/my-homelab/blob/main/renovate.json) tracks container images, Helm charts, CRD URLs and pre-commit revisions, with automerge configured for minor and patch updates. A version bump still has to work with the objects already on the node.

**Next question:** I've got Nextcloud back. [Where did my files go?](storage.md) · [First-install checks](../guide/bootstrap.md) · [Operations](../guide/operations.md)
