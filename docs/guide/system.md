---
description: A compact map of the repository groups and their source manifests.
---

# 🗺️ System map

Built on [htk8s](https://github.com/fabito/htk8s).

The repository separates cluster configuration into five ApplicationSet paths. Each path has an overlay that assembles its source; environment components select a few production or staging differences. This describes checked-in configuration, not live cluster health.

## :lucide-network: Homelab architecture { #homelab-architecture }

The Ubuntu VM runs Samba and K3s; [Pi-hole LXC](../story/pihole.md#lan-dns) answers DNS, and [Home Assistant OS VM](../story/home-assistant.md#zigbee) runs the smart home. Only the K3s boundary is managed by Argo CD. Homepage links to these guests but does not deploy them.

<a class="homelab-map-link" href="system-map-full/" target="_blank" rel="noopener" aria-label="Open full-size homelab architecture diagram in a new tab">

<div class="homelab-map" markdown="1" role="region" aria-label="Homelab architecture">

--8<-- "guide/system-map.mmd"

</div>

</a>

## :lucide-layers: Five application groups { #five-application-groups }

### Core Platform

| Logo | Service | Description |
| ------ | ------ | ------ |
| <img src="https://k3s.io/img/k3s-logo-light.svg" alt="k3s logo"> | [k3s](https://k3s.io/) | Lightweight Kubernetes |
| <img src="https://raw.githubusercontent.com/homarr-labs/dashboard-icons/refs/heads/main/svg/argo-cd.svg" alt="ArgoCD logo"> | [ArgoCD](https://argoproj.github.io/cd/) | GitOps Deployment |
| <img src="https://raw.githubusercontent.com/homarr-labs/dashboard-icons/refs/heads/main/svg/traefik.svg" alt="Traefik logo"> | [Traefik](https://traefik.io/) | Ingress Controller |
| <img src="https://raw.githubusercontent.com/cert-manager/cert-manager/master/logo/logo.svg" alt="Cert-Manager logo"> | [Cert-Manager](https://cert-manager.io/) | Certificate Management |
| <img src="https://raw.githubusercontent.com/metallb/metallb/main/website/static/images/logo/metallb-blue.svg" alt="MetalLB logo"> | [MetalLB](https://metallb.universe.tf/) | Load Balancer |
| <img src="https://avatars.githubusercontent.com/u/34656521" alt="Sealed Secrets logo"> | [Sealed Secrets](https://sealed-secrets.netlify.app/) | GitOps Secret Management |

### Observability

| Logo | Service | Description |
| ------ | ------ | ------ |
| <img src="https://raw.githubusercontent.com/homarr-labs/dashboard-icons/refs/heads/main/svg/prometheus.svg" alt="Prometheus logo"> | [Prometheus](https://prometheus.io/) | Metrics Collection |
| <img src="https://raw.githubusercontent.com/grafana/grafana/main/public/img/grafana_icon.svg" alt="Grafana logo"> | [Grafana](https://grafana.com/) | Visualization |

### Personal Cloud

| Logo | Service | Description |
| ------ | --------- | ------------- |
| <img src="https://raw.githubusercontent.com/homarr-labs/dashboard-icons/refs/heads/main/svg/nextcloud.svg" alt="Nextcloud logo"> | [Nextcloud](https://nextcloud.com/) | File Sync & Share |
| <img src="https://raw.githubusercontent.com/homarr-labs/dashboard-icons/refs/heads/main/png/homepage.png" alt="Homepage logo"> | [Homepage](https://gethomepage.dev/) | Service Dashboard |
| <img src="https://raw.githubusercontent.com/homarr-labs/dashboard-icons/refs/heads/main/svg/immich.svg" alt="Immich logo"> | [Immich](https://immich.app/) | Photo Management |
| <img src="https://raw.githubusercontent.com/homarr-labs/dashboard-icons/refs/heads/main/svg/tandoor-recipes.svg" alt="Tandoor logo"> | [Tandoor](https://tandoorrecipes.com/) | Recipe Management |

### Media Services

| Logo | Service | Description |
| ------ | --------- | ------------- |
| <img src="https://raw.githubusercontent.com/homarr-labs/dashboard-icons/refs/heads/main/svg/jellyfin.svg" alt="Jellyfin logo"> | [Jellyfin](https://jellyfin.org/) | Media Streaming |
| <img src="https://raw.githubusercontent.com/homarr-labs/dashboard-icons/refs/heads/main/svg/sonarr.svg" alt="Sonarr logo"> | [Sonarr](https://sonarr.tv/) | TV Management |
| <img src="https://raw.githubusercontent.com/homarr-labs/dashboard-icons/refs/heads/main/svg/radarr.svg" alt="Radarr logo"> | [Radarr](https://radarr.video/) | Movie Management |
| <img src="https://raw.githubusercontent.com/homarr-labs/dashboard-icons/refs/heads/main/svg/prowlarr.svg" alt="Prowlarr logo"> | [Prowlarr](https://prowlarr.com/) | Index Management |
| <img src="https://raw.githubusercontent.com/homarr-labs/dashboard-icons/refs/heads/main/svg/qbittorrent.svg" alt="qBittorrent logo"> | [qBittorrent](https://www.qbittorrent.org/) | BitTorrent Client |
| <img src="https://raw.githubusercontent.com/homarr-labs/dashboard-icons/refs/heads/main/svg/gluetun.svg" alt="Gluetun logo"> | [Gluetun](https://github.com/qdm12/gluetun) | WireGuard VPN for qBittorrent |
| <img src="https://raw.githubusercontent.com/homarr-labs/dashboard-icons/refs/heads/main/png/flaresolverr.png" alt="FlareSolverr logo"> | [FlareSolverr](https://github.com/FlareSolverr/FlareSolverr) | CAPTCHA Solver |
| <img src="https://raw.githubusercontent.com/thecfu/scraparr/HEAD/.forgejo/assets/logos/scraparr_logo.svg" alt="Scraparr logo"> | [Scraparr](https://github.com/TheCfu/Scraparr) | Metadata Scraper |

### Data Layer

| Logo | Service | Description |
| ------ | --------- | ------------- |
| <img src="https://cloudnative-pg.io/images/hero_image.png" alt="CNPG logo"> | [CloudNativePG](https://cloudnative-pg.io/) | PostgreSQL Operator |
| <img src="https://raw.githubusercontent.com/homarr-labs/dashboard-icons/refs/heads/main/svg/valkey.svg" alt="Valkey logo"> | [Valkey](https://valkey.io/) | (Immich) Caching Layer |
| <img src="https://raw.githubusercontent.com/homarr-labs/dashboard-icons/refs/heads/main/svg/redis.svg" alt="Redis logo"> | [Redis](https://redis.io/) | (General) Caching Layer |

## :lucide-settings: Environment components { #environment-components }

The production and staging variants are selected separately under [`overlays/environment`](https://github.com/chaitanya2692/my-homelab/tree/main/overlays/environment). The infra components choose certificate and issuer settings; the ingress components attach the corresponding certificate to routes. They are Kustomize components included by the group overlays, not a second set of applications.

The `homelab-apps` ApplicationSet generates one Argo CD application per configured path and points each at `overlays/<path>`. Its source revision is set in [`argocd/values.yaml`](https://github.com/chaitanya2692/my-homelab/blob/main/argocd/values.yaml). Review that branch target separately from the documentation's `main` branch links: publishing this site does not select what Argo CD deploys.

## :lucide-route: Follow a path { #follow-a-path }

- [Trace playback](../story/playback.md#from-search-to-library) through one import and a missing-file diagnosis.
- [Route matrix](../story/network.md#who-gets-through) shows host, service port, middleware, and namespace.
- [Storage inventory](../story/storage.md#storage-inventory) separates explicit PVCs from generated database claims.
- [Dashboard coverage](../story/monitoring.md#what-the-dashboards-can-tell-me) lists only dashboards included by Kustomize.
- [First install](bootstrap.md) is a fresh-cluster handoff; [existing installs](../story/rebuild.md#changing-a-running-cluster) use the self-managed Argo path.

The repository is the source of intended configuration. It is not proof that a particular node, address, certificate, or external service is currently available. For how that distinction grew, read [Could I build it twice?](../story/rebuild.md).
