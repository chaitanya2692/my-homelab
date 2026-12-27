---
description: Preview changes, follow Argo CD reconciliation, and narrow a missing metric.
---

# 🛠️ Change and troubleshoot

## :lucide-git-pull-request: Make a reviewable change { #make-a-reviewable-change }

- **Before review:** render the affected overlay with Helm enabled and run [validate.sh](https://github.com/chaitanya2692/my-homelab/blob/main/scripts/validate.sh). [Follow a Jellyfin change through CI](../story/rebuild.md#changing-a-running-cluster).
- **After merge:** compare the [ApplicationSet target](https://github.com/chaitanya2692/my-homelab/blob/main/argocd/values.yaml) with the resolved commit, sync and health. Pages publishes `main`; that doesn't select the cluster revision.

## :lucide-search: Trace a missing application signal { #trace-a-missing-application-signal }

- **No movie import:** compare downloader category/path and Radarr/Sonarr root in [From search to library](../story/playback.md#from-search-to-library).
- **URL inaccessible or wrong certificate:** check each network layer in [From the LAN to Jellyfin](../story/network.md#from-the-lan-to-jellyfin) and [How TLS reaches each route](../story/network.md#how-tls-reaches-each-route).
- **PVC Pending:** distinguish consumer scheduling from provisioning in [Where a claim lands](../story/storage.md#where-a-claim-lands).
- **Scraparr panel blank:** find the target first. If it's down, check the [scrape policy](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/network-policy.yaml). If it's up, [compare raw series with Grafana filters](../story/monitoring.md#diagnose-a-blank-panel).

## :lucide-gauge: Size only from evidence { #size-only-from-evidence }

[Identify the container](../story/limits.md#count-the-containers), check restarts and throttling, then [interpret the sizing panel](../story/limits.md#read-a-sizing-panel) before changing a request or limit.

## :lucide-monitor: Preview this site locally { #preview-this-site-locally }

From the repository root, use the first command for an editing preview. Stop it with Ctrl+C, then run the same strict build as Pages:

```sh
uv run --locked zensical serve
uv run --locked zensical build --clean --strict
```
