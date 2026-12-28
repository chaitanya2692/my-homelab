# 🏡 Welcome to my homelab

Movie night, photos, and the answer to “what’s for dinner?” all share one little Dell OptiPlex. Here’s what I run on it.

[Take the tour →](https://chaitanya2692.github.io/my-homelab/)

[![Build](https://github.com/chaitanya2692/my-homelab/actions/workflows/merge.yml/badge.svg?branch=main)](https://github.com/chaitanya2692/my-homelab/actions/workflows/merge.yml)
[![GitHub Actions](https://img.shields.io/badge/GitHub_Actions-2088FF?style=for-the-badge&logo=github-actions&logoColor=white)](https://github.com/chaitanya2692/my-homelab/actions)
[![Argo CD](https://img.shields.io/badge/Argo_CD-EF7B4D?style=for-the-badge&logo=argo&logoColor=white)](https://chaitanya2692.github.io/my-homelab/story/rebuild/#the-first-handoff)
[![Proxmox](https://img.shields.io/badge/Proxmox-E57000?style=for-the-badge&logo=proxmox&logoColor=white)](https://chaitanya2692.github.io/my-homelab/guide/system/#homelab-architecture)
[![Home Assistant](https://img.shields.io/badge/home%20assistant-%2341BDF5.svg?style=for-the-badge&logo=home-assistant&logoColor=white)](https://chaitanya2692.github.io/my-homelab/story/home-assistant/)

## Core Platform

<details>
<summary>Services</summary>

| Logo | Service | Description |
| ------ | ------ | ------ |
| <img src="docs/assets/images/k3s-logo-light.svg" alt="k3s logo" height="32"> | [k3s](https://k3s.io/) | Lightweight Kubernetes |
| <img src="docs/assets/images/argo-cd.svg" alt="ArgoCD logo" height="32"> | [ArgoCD](https://argoproj.github.io/cd/) | GitOps Deployment |
| <img src="docs/assets/images/traefik.svg" alt="Traefik logo" height="32"> | [Traefik](https://traefik.io/) | Ingress Controller |
| <img src="docs/assets/images/cert-manager.svg" alt="Cert-Manager logo" height="32"> | [Cert-Manager](https://cert-manager.io/) | Certificate Management |
| <img src="docs/assets/images/metallb-blue.svg" alt="MetalLB logo" height="32"> | [MetalLB](https://metallb.universe.tf/) | Load Balancer |
| <img src="docs/assets/images/34656521.png" alt="Sealed Secrets logo" height="32"> | [Sealed Secrets](https://sealed-secrets.netlify.app/) | GitOps Secret Management |

</details>

## Observability

<details>
<summary>Services</summary>

| Logo | Service | Description |
| ------ | ------ | ------ |
| <img src="docs/assets/images/prometheus.svg" alt="Prometheus logo" height="32"> | [Prometheus](https://prometheus.io/) | Metrics Collection |
| <img src="docs/assets/images/grafana_icon.svg" alt="Grafana logo" height="32"> | [Grafana](https://grafana.com/) | Visualization |

</details>

## Personal Cloud

<details>
<summary>Services</summary>

| Logo | Service | Description |
| ------ | --------- | ------------- |
| <img src="docs/assets/images/nextcloud.svg" alt="Nextcloud logo" height="32"> | [Nextcloud](https://nextcloud.com/) | File Sync & Share |
| <img src="docs/assets/images/homepage.png" alt="Homepage logo" height="32"> | [Homepage](https://gethomepage.dev/) | Service Dashboard |
| <img src="docs/assets/images/immich.svg" alt="Immich logo" height="32"> | [Immich](https://immich.app/) | Photo Management |
| <img src="docs/assets/images/tandoor-recipes.svg" alt="Tandoor logo" height="32"> | [Tandoor](https://tandoorrecipes.com/) | Recipe Management |

</details>

## Media Services

<details>
<summary>Services</summary>

| Logo | Service | Description |
| ------ | --------- | ------------- |
| <img src="docs/assets/images/jellyfin.svg" alt="Jellyfin logo" height="32"> | [Jellyfin](https://jellyfin.org/) | Media Streaming |
| <img src="docs/assets/images/sonarr.svg" alt="Sonarr logo" height="32"> | [Sonarr](https://sonarr.tv/) | TV Management |
| <img src="docs/assets/images/radarr.svg" alt="Radarr logo" height="32"> | [Radarr](https://radarr.video/) | Movie Management |
| <img src="docs/assets/images/prowlarr.svg" alt="Prowlarr logo" height="32"> | [Prowlarr](https://prowlarr.com/) | Index Management |
| <img src="docs/assets/images/qbittorrent.svg" alt="qBittorrent logo" height="32"> | [qBittorrent](https://www.qbittorrent.org/) | BitTorrent Client |
| <img src="docs/assets/images/gluetun.svg" alt="Gluetun logo" height="32"> | [Gluetun](https://github.com/qdm12/gluetun) | WireGuard VPN for qBittorrent |
| <img src="docs/assets/images/flaresolverr.png" alt="FlareSolverr logo" height="32"> | [FlareSolverr](https://github.com/FlareSolverr/FlareSolverr) | CAPTCHA Solver |
| <img src="docs/assets/images/scraparr_logo.svg" alt="Scraparr logo" height="32"> | [Scraparr](https://github.com/TheCfu/Scraparr) | Metadata Scraper |

</details>

## Data Layer

<details>
<summary>Services</summary>

| Logo | Service | Description |
| ------ | --------- | ------------- |
| <img src="docs/assets/images/hero_image.png" alt="CNPG logo" height="32"> | [CloudNativePG](https://cloud-native-pg.io/) | PostgreSQL Operator |
| <img src="docs/assets/images/valkey.svg" alt="Valkey logo" height="32"> | [Valkey](https://valkey.io/) | (Immich) Caching Layer |
| <img src="docs/assets/images/redis.svg" alt="Redis logo" height="32"> | [Redis](https://redis.io/) | (General) Caching Layer |

</details>
