---
description: Trace a metric from its monitor and network path to the Grafana query.
---

# 📈 What does an empty graph mean?

If I move Prometheus into another namespace, how many lines do I have to change to get a graph back?

Here's my favorite pair. One line says which pods may talk to a metrics exporter. The other says which measurements Grafana should ask for. I could spend all afternoon fixing the wrong one.

I added the monitoring stack in June 2025 in [PR #36](https://github.com/chaitanya2692/my-homelab/pull/36) and moved monitoring to its own namespace in May 2026 in [PR #731](https://github.com/chaitanya2692/my-homelab/pull/731). In December, [PR #1248](https://github.com/chaitanya2692/my-homelab/pull/1248) changed both the HTPC network policy and a Scraparr panel. Here's how I'd decide which line matters for a blank graph.

## :lucide-crosshair: How a target appears { #how-a-target-appears }

Scraparr collects information from applications such as Prowlarr and exposes metrics. A monitor describes how to find an endpoint. Prometheus discovers a target, scrapes it and stores the samples; Grafana queries those time series.

```mermaid
flowchart TD
  A["Scraparr pod: app=scraparr"] --> B["PodMonitor: selector app=scraparr"]
  B --> C["named port http, /metrics, 30s"]
  C --> D["Prometheus target and scrape"]
  D --> E["Prometheus time series"]
  E --> F["Grafana query and variables"]
  G["Nextcloud Service"] --> H["ServiceMonitor selector"]
  H --> I["service port http, /metrics"]
  I --> D
```

**Pod selection.** The [Scraparr PodMonitor](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/scraparr/podmonitor.yaml) matches `app: scraparr` on the [pod template](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/scraparr/deployment.yaml). Its `port: http` resolves to container port `7100`. Prometheus requests `/metrics` every 30 seconds.

**Service selection.** The [Nextcloud ServiceMonitor](https://github.com/chaitanya2692/my-homelab/blob/main/base/utils/nextcloud/servicemonitor.yaml) looks for `app.kubernetes.io/name: nextcloud` on a [Service](https://github.com/chaitanya2692/my-homelab/blob/main/base/utils/nextcloud/nextcloud-service.yaml). That Service exposes `http` on port 80 and selects pods by `run: nextcloud`. Check its endpoints for the `/metrics` scrape. Putting the Service label only on the pods would miss the first selection entirely.

Both monitors carry `release: kube-prometheus-stack`. That's a label on the monitor itself. In the [chart values](https://github.com/chaitanya2692/my-homelab/blob/main/base/monitoring/values-kube-prometheus-stack.yaml), `serviceMonitorSelectorNilUsesHelmValues` and `podMonitorSelectorNilUsesHelmValues` are `false`. The chart doesn't inject its release filter when those selectors are empty. Check the rendered Prometheus monitor and namespace selectors separately from each monitor's own workload selector.

There's another discovery path: the `kubernetes-pods` job keeps running, non-init containers with a port named `metrics`. It drops matches for the Argo CD ApplicationSet controller, kube-state-metrics, Traefik, kube-dns, Redis and the configured CloudNativePG label pair. It adds `namespace`, `pod` and `container` labels. Scraparr's `http` port doesn't qualify just because its path is `/metrics`.

**One exporter, three upstreams.** The [Redis PodMonitor](https://github.com/chaitanya2692/my-homelab/blob/main/base/utils/redis-exporter/podmonitor.yaml) sends three `/scrape` requests with different `target` parameters: Nextcloud Redis, Immich Valkey and Argo CD Redis. Relabeling copies `__param_target` to `instance`. When only one cache looks unhealthy, check that instance before restarting the shared exporter.

[Argo CD values](https://github.com/chaitanya2692/my-homelab/blob/main/argocd/values.yaml) permit `run: redis-exporter` in `utils` to reach the Redis port in `argocd`. The same file deliberately rewrites the controller and repo-server metric jobs to `argocd-metrics` and `argocd-repo-server`. The job name on a sample isn't necessarily the name above the Deployment.

## :lucide-search: Diagnose a blank panel { #diagnose-a-blank-panel }

I separate three states: no target, a target that cannot scrape, and a healthy scrape whose samples do not match the panel. Start with Prometheus **Status → Targets** and search for the relevant job or pod. That screen distinguishes discovery from scrape errors without guessing what Grafana's empty rectangle means.

| What I find | Next check |
| --- | --- |
| No target | Is the PodMonitor or ServiceMonitor present? Does its selector match the pod labels or Service labels? Does the chosen named port exist? Is its `release` label/selection compatible with this Prometheus? |
| Target is down | Read the target's scrape error. Check endpoint path and port, pod readiness/endpoints, then network policy reachability from the monitoring namespace. |
| Target is up, panel empty | Query the metric without the dashboard filter, inspect the returned label set, then compare it with the panel's matchers and current variable values. |

For this namespace, [`allow-prometheus-scrape`](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/network-policy.yaml) allows ingress from the `monitoring` namespace only when the source pod has label `app.kubernetes.io/name: prometheus`. A discovered target can still fail if that policy does not permit the actual scrape source; a successful target does not guarantee its exporter can reach its own upstream applications.

The first change in PR #1248 replaced `infra` with `monitoring` for that peer. To check discovery and the two ends of the connection:

```sh
kubectl -n htpc get podmonitor scraparr
kubectl -n htpc get pods -l app=scraparr --show-labels
kubectl -n monitoring get pods -l app.kubernetes.io/name=prometheus
kubectl -n htpc describe networkpolicy allow-prometheus-scrape
```

If the target is **up**, stop editing policies for a moment. In Prometheus, query the metric without any panel filters:

```promql
prowlarr_application_sync_level_total
```

If the series is absent, check `scraparr_services_up` for Prowlarr and verify the exporter's upstream access. If it's present, inspect its actual `job` and `alias`. The second change in PR #1248 replaced `job="scraparr"` in the [Scraparr dashboard](https://github.com/chaitanya2692/my-homelab/blob/main/base/monitoring/dashboards/scraparr-dashboard-cm.yaml) with a variable. Here's that same metric in Grafana:

```promql
prowlarr_application_sync_level_total{job="$job", alias="$prowlarr"}
```

The dashboard's `$job` variable is defined with `label_values(scraparr_services_up,job)`. Grafana substitutes the selected variable into the PromQL before sending it to Prometheus; `$job` is dashboard syntax, not a Prometheus label or a magical wildcard. In #1248, changing a literal job matcher to a variable let the dashboard follow the discovered series' job label. Check the variable's selected value and the query's other label matchers if the raw metric exists but the panel is still blank. The same dashboard defines `$prowlarr` from `label_values(scraparr_services_up{scraparr_services="prowlarr"},alias)`.

An `up` value of 1 says Prometheus completed that scrape. It does not establish that Scraparr successfully queried Prowlarr or that Prowlarr's underlying service is healthy. For that, inspect the exporter metric and the application through its own health view.

## :lucide-layout-dashboard: What the dashboards can tell me { #what-the-dashboards-can-tell-me }

[PR #1258](https://github.com/chaitanya2692/my-homelab/pull/1258) expanded monitoring and adjusted resources. To find the custom dashboards actually included, I read [the Kustomization](https://github.com/chaitanya2692/my-homelab/blob/main/base/monitoring/dashboards/kustomization.yaml), not the directory listing.

| Included dashboard | Useful question |
| --- | --- |
| Argo CD | Which applications report sync and health state? |
| cert-manager | How much time remains before a certificate expires? |
| HTPC | What CPU and memory use does a workload show across the selected period? |
| Kubernetes | How much allocatable capacity is left after requests? |
| Scraparr | Can the exporter still reach Prowlarr, Radarr and Sonarr? |
| Redis | What does the exporter report about cache hit ratio, memory, clients and commands? |

For the certificate question, Prometheus can express remaining time in seconds as:

```promql
certmanager_certificate_expiration_timestamp_seconds - time()
```

A result depends on the certificate series being scraped; it is a metrics signal, not a TLS handshake test. For the route, certificate and ingress checks, see [who can reach the movie server](network.md#how-tls-reaches-each-route).

A dashboard definition on disk is not necessarily in the included list: MetalLB and FlareSolverr, for example, are not entries in that Kustomization. Prometheus is configured as one replica with `retention: 0s`, `retentionSize: 10GB`, and a 10 GiB storage request. The `0s` duration means there is no configured time-based retention; the size cap is separate, so the history length is not a fixed number of days. Metrics are selected measurements, not application or container logs. Alertmanager is disabled here, including its alert rules and `Watchdog`; a graph should not be mistaken for an alerting guarantee.

Which brings me back to the couch. Suppose I turn on subtitles and Jellyfin's CPU jumps. I can check for a video transcode, switch the subtitles off and see whether the work goes away. But even a perfect graph of that experiment couldn't tell me whether Kodi decoded the audio to PCM.

**One last question:** what actually reached the soundbar? [Replay the same scene and check the receiver](playback.md#verify-playback). · [Operations quick checks](../guide/operations.md)
