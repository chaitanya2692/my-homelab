---
description: What container requests and limits mean, and how I compare them with observed use.
---

# 🧮 How much memory does a movie need?

How much memory should I give the downloader? I have a beautifully precise answer to that question, right down to the mebibyte. Unfortunately, it's for a downloader I no longer run.

In May 2025 [PR #38](https://github.com/chaitanya2692/my-homelab/pull/38) added resource settings to Argo CD and changed FlareSolverr's. In January 2026 [PR #440](https://github.com/chaitanya2692/my-homelab/pull/440) raised Transmission's memory request from `64Mi` to `128Mi` and its limit from `128Mi` to `256Mi`. CPU stayed at `25m` requested and `100m` limited. The change tells me exactly which numbers moved. It doesn't tell me whether a container was killed.

Then in July [PR #849](https://github.com/chaitanya2692/my-homelab/pull/849) replaced Transmission with qBittorrent behind Gluetun. Now even the number of containers in the question has changed.

I use **requests** to reason about placement. Understate sustained use and the scheduler can pack too much onto the node. Overstate it and a pod can sit Pending even when CPU graphs look quiet. CPU requests also determine relative shares under contention.

**Limits** act at runtime. A container that burns through its CPU quota can be throttled until the next period. There's no equivalent pause that makes allocated memory go away. Enforcement is reactive: if memory can't be reclaimed under pressure, the kernel may terminate a process. That's why I look for a termination reason before calling a restart an OOM.

## :lucide-boxes: Count the containers { #count-the-containers }

The current [`qbittorrent` Deployment](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/qbittorrent/deployment.yaml) has two regular containers in one pod: qBittorrent and Gluetun. The latter provides the VPN network path; it is not just spare capacity for the downloader. [`Jellyfin`](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/jellyfin/deployment.yaml) is a separate pod and has a different workload profile.

| Current container | Request | Limit | Why keep it separate |
| --- | --- | --- | --- |
| Jellyfin | 500m CPU, 1 Gi memory | 3 CPU, 4 Gi memory | Media server; render device is mounted, but that does not prove hardware acceleration is active. |
| qBittorrent | 100m CPU, 384 Mi memory | 1 CPU, 1 Gi memory | Downloader container in the Gluetun pod. |
| Gluetun | 25m CPU, 160 Mi memory | 200m CPU, 256 Mi memory | VPN tunnel and firewall container in that same pod. |
| `fix-permissions` init | 10m CPU, 16 Mi memory | 250m CPU, 64 Mi memory | Runs before the regular containers, not alongside them. |

For this pod I add the regular containers, then compare that sum with the sequential init request, separately for each resource:

- CPU: `max(100m + 25m, 10m) = 125m`, or one eighth of a core.
- Memory: `max(384Mi + 160Mi, 16Mi) = 544Mi`.

The init finishes before the two regular containers start, so it doesn't increase either request here. The limits don't form a common pool. Gluetun can't borrow qBittorrent's unused memory allowance to get past its own `256Mi` ceiling.

To check the last termination for each regular container without dumping the pod configuration:

```sh
kubectl -n htpc get pods -l run=qbittorrent -o jsonpath='{range .items[*].status.containerStatuses[*]}{.name}{"\t"}{.restartCount}{"\t"}{.lastState.terminated.reason}{"\n"}{end}'
```

The columns are container name, restart count and last termination reason. A blank reason isn't a history of every previous pod. Compare the same workload and time interval in Prometheus.

## :lucide-gauge: Read a sizing panel { #read-a-sizing-panel }

The HTPC dashboard currently contains these Jellyfin queries in [`htpc-dashboard-cm.yaml`](https://github.com/chaitanya2692/my-homelab/blob/main/base/monitoring/dashboards/htpc-dashboard-cm.yaml):

```promql
quantile_over_time(0.9, sum(container_memory_working_set_bytes{namespace="htpc", container="jellyfin"})[7d:5m]) * 1.15 / 1073741824
```

```promql
quantile_over_time(0.9, sum(rate(container_cpu_usage_seconds_total{namespace="htpc", container="jellyfin"}[5m]))[7d:5m]) * 1.15
```

The memory expression samples the working-set series, reduces matching series with `sum`, takes a 90th percentile over seven days sampled every five minutes, applies the dashboard's 15% heuristic, then converts bytes to GiB. CPU is a five-minute usage rate in cores, summarized the same way. These are dashboard heuristics, not an observed peak or an automatic resource setting. A seven-day range asks for seven days of data; it does not guarantee Prometheus retained that much history or that every scrape succeeded.

Suppose the working-set p90 were 1 GiB. The panel would suggest 1.15 GiB even if a single conversion hit 3 GiB. That's a hypothetical, not a reading from this cluster. The `sum` also drops every label. During a rollout it can add two pods together. Two scrape jobs can count the same container twice.

Before changing Jellyfin's `1Gi` request, I check what went into the sum. Then I look for throttled CPU periods during the playback test:

```promql
count by (pod, container, id, job) (
  container_memory_working_set_bytes{namespace="htpc", container="jellyfin"}
)
```

```promql
rate(container_cpu_cfs_throttled_periods_total{
  namespace="htpc", container="jellyfin"
}[5m])
```

Compare pod and cgroup IDs across jobs. For duplicates, restrict the sizing query to one verified scrape source before summing. The second query counts throttled periods per second, not lost seconds. Compare with `rate(container_cpu_cfs_periods_total[5m])` for the same labels. Missing counters don't mean zero throttling. I also check sample gaps, peaks and last exit reasons, then repeat the same playback test before and after a change.

The dashboard also retains historical Transmission panels. A panel name is not proof the workload still exists: compare it with the current `htpc` manifests before interpreting it. If the panel has no points, first confirm Prometheus has the relevant series at all; the [monitoring story](monitoring.md#diagnose-a-blank-panel) walks that path.

**Next question:** what does an empty panel tell me about the scrape, the query, or the data that was retained? [Follow the monitoring story](monitoring.md), or open the [operations quick checks](../guide/operations.md).
