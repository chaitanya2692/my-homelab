---
description: Trace a Jellyfin request from LAN DNS to a pod, then check access rules and wildcard TLS.
---

# 🌐 Who can reach my movie server?

I'd like to watch a movie away from home. I'd rather not offer the rest of the internet a button that changes what gets downloaded next.

I added TLS in July 2024 in [PR #13](https://github.com/chaitanya2692/my-homelab/pull/13). It took until April 2026 for [PR #678](https://github.com/chaitanya2692/my-homelab/pull/678) to separate out external access to Jellyfin. There's a reason those were different changes. A perfectly valid certificate can sit in front of a service that refuses to let you in.

## :lucide-network: From the LAN to Jellyfin { #from-the-lan-to-jellyfin }

Start with the same hostname Kodi uses. On the LAN I want DNS to return the virtual IP (VIP) requested by [Traefik](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/traefik/values.yaml). For a different network, reserve an unused address **inside** the [MetalLB pool](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/metallb/metallb.yaml) but **outside** DHCP allocation. Change the pool, Service address and local DNS together.

```mermaid
flowchart TD
  C["Client resolves Jellyfin host"] --> T["Traefik LoadBalancer VIP"]
  T --> R["websecure: Host rule"]
  R --> S["jellyfin ClusterIP: 8096"]
  S --> P["Pod: run = jellyfin"]
  P --> M["/data/media on htpc-pvc"]
  P --> D["/dev/dri/renderD128 on host"]
```

MetalLB allocates the Service address and its L2 advertisement lets a speaker answer ARP for that IPv4 address. It doesn't see the movie request as HTTP. With `externalTrafficPolicy: Local`, traffic arriving at a node needs a local Traefik endpoint. That avoids forwarding to another node and preserves the source IP at this hop. An upstream proxy or NAT can still change which address arrives.

Traefik redirects HTTP on `web` to HTTPS on `websecure`. Its Kubernetes CRD provider matches the `Host` rule in the [HTPC IngressRoute](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/ingress-route.yaml). The [Jellyfin Service](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/jellyfin/service.yaml) maps port `8096` to the same port on pods labeled `run: jellyfin`. Inside the [pod](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/jellyfin/deployment.yaml), the library is a volume mount and the render device comes from the host.

Here's how I separate a bad DNS answer from an empty backend. Substitute your own hostname when using a fork.

```sh
host=jellyfin.my-homelab.party
getent ahostsv4 "$host"
kubectl -n infra get svc -l app.kubernetes.io/name=traefik
kubectl -n htpc get ingressroute ingressroute-external
kubectl -n htpc get endpointslices -l kubernetes.io/service-name=jellyfin
kubectl -n htpc get pods -l run=jellyfin -o wide
```

Compare the DNS answer with the LoadBalancer's external address. If they differ, try `curl -I --resolve "$host:443:$vip" "https://$host/"` with `vip` set to the observed address. This bypasses DNS while keeping the HTTP host and TLS server name intact. If only that works, start at DNS. If the Service has no ready endpoints, compare the selector to the pod labels and readiness. Neither a LAN success nor the name `ingressroute-external` proves that public DNS, firewall rules or WAN forwarding work.

## :lucide-shield-check: Who gets through { #who-gets-through }

Try the same request with the Radarr hostname. Same address. Same wildcard certificate. Different answer, by design.

These are host prefixes under `my-homelab.party`. The rules come from [HTPC](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/ingress-route.yaml), [infra](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/ingress-route.yaml), [utils](https://github.com/chaitanya2692/my-homelab/blob/main/base/utils/ingress-route.yaml), [monitoring](https://github.com/chaitanya2692/my-homelab/blob/main/base/monitoring/ingress-route.yaml) and [Argo CD](https://github.com/chaitanya2692/my-homelab/blob/main/argocd/values.yaml).

| Host | Namespace / backend | Middleware |
| --- | --- | --- |
| `jellyfin` | `htpc/jellyfin:8096` | None on this route |
| `prowlarr` | `htpc/prowlarr:9696` | `local-only` |
| `sonarr` | `htpc/sonarr:8989` | `local-only` |
| `radarr` | `htpc/radarr:7878` | `local-only` |
| `qbittorrent` | `htpc/qbittorrent:8080` | `local-only` |
| `flaresolverr` | `htpc/flaresolverr:8191` | `local-only` |
| `traefik` | `infra/api@internal` (TraefikService) | `local-only` |
| `argocd` | `argocd/argocd-server:443` | `local-only` |
| `nextcloud` | `utils/nextcloud:80` | `local-only` plus Nextcloud chain |
| `home` | `utils/homepage:3000` | `local-only`, `homelab-auth` |
| `recipes` | `utils/recipes:http` | `local-only` |
| `immich` | `utils/immich-server:2283` | `local-only` |
| `grafana` | `monitoring/grafana:80` | `local-only` |
| `prometheus` | `monitoring/prometheus-prometheus:9090` | `local-only`, `homelab-auth` |

Nextcloud adds `nextcloud-forwarded-headers`, `nextcloud-securityheaders`, `nextcloud-redirectregex1`, `nextcloud-redirectregex2` and `nextcloud-compress`, in that order. The recipes backend uses a named Service port. Traefik allows cross-namespace references, which is why routes in `utils` can reuse middleware from `infra`.

- **Source:** [`local-only`](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/traefik/local-only.yaml) checks RFC1918 private source ranges. A proxy connecting from an allowed address can change the trust boundary. Check the source Traefik actually sees.
- **Identity:** [`homelab-auth`](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/traefik/secret/middleware.yaml) adds HTTP basic authentication on two routes. App sign-in is separate. Removing `local-only` from Jellyfin doesn't sign anybody in.
- **Pod ingress:** [HTPC policies](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/network-policy.yaml) start with default deny. They admit other `htpc` pods, `app.kubernetes.io/name: traefik` in `infra`, and `app.kubernetes.io/name: prometheus` in `monitoring`. Each paired pod and namespace selector must match the same peer. Enforcement depends on the network implementation; these rules don't cover every namespace.

!!! warning "HTTPS ends at the edge for Jellyfin"
    Traefik forwards to Jellyfin's HTTP port. Even for HTTPS backends, the checked-in `serversTransport.insecureSkipVerify=true` disables upstream certificate verification on the default transport. The browser's lock says nothing about that hop.

## :lucide-lock: How TLS reaches each route { #how-tls-reaches-each-route }

How does a LAN-only service get a public certificate? Let's Encrypt needs proof of control over the DNS name. It doesn't need to log into my Grafana.

1. cert-manager uses the [ClusterIssuer](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/cert-manager/issuers/cluster-issuer.yaml) to present a DNS-01 challenge via Cloudflare. The solver needs a working token and permission to update the zone's TXT records.
2. The [Certificate](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/cert-manager/certificates/certificate.yaml) requests `*.my-homelab.party`. After issuance, cert-manager writes a TLS Secret in `infra`. That wildcard covers one subdomain level, not the apex.
3. Reflector annotations allow automatic reflection across `argocd`, `htpc`, `infra`, `utils` and `monitoring`. Check for a copy in the route's namespace. Each route references a local Secret, not a file on the Traefik host.

| Environment | Issuer and certificate | Internal and external routes |
| --- | --- | --- |
| Staging | [Staging ACME](https://github.com/chaitanya2692/my-homelab/blob/main/overlays/environment/staging-infra/kustomization.yaml) writes `staging-certificate-secret` | [Ingress patch](https://github.com/chaitanya2692/my-homelab/blob/main/overlays/environment/staging-ingress/kustomization.yaml) reads `staging-certificate-secret` |
| Production | [Production ACME](https://github.com/chaitanya2692/my-homelab/blob/main/overlays/environment/production-infra/kustomization.yaml) writes `production-certificate-secret` | [Ingress patch](https://github.com/chaitanya2692/my-homelab/blob/main/overlays/environment/production-ingress/kustomization.yaml) reads `production-certificate-secret` |

All five overlays select production ingress; `infra` also selects production infra. Change only the issuer side and `ingressroute-internal` and `ingressroute-external` can keep reading an old production Secret while a perfectly healthy staging certificate renews elsewhere. Staging certificates aren't publicly trusted.

**Wrong certificate?** Inspect what the client receives and compare it with the requested issuer, readiness, route reference and reflected Secret name. No Secret contents needed.

```sh
openssl s_client -connect "$host:443" -servername "$host" </dev/null 2>/dev/null |
  openssl x509 -noout -issuer -dates -ext subjectAltName
kubectl get clusterissuer letsencrypt-issuer
kubectl -n infra get certificate cluster-certificate
kubectl -n infra get orders.acme.cert-manager.io,challenges.acme.cert-manager.io
kubectl -n htpc get ingressroute ingressroute-external -o jsonpath='{.spec.tls.secretName}'
kubectl -n htpc get secret production-certificate-secret -o name
```

If issuance stalls, start with the challenge and DNS propagation. If the right certificate arrives but access is denied, check middleware and then application auth. If Traefik accepts the host but can't serve the backend, go back to the Service port and ready endpoints.

**Next question:** who installs the controllers that make those objects mean anything? [Could I build it twice?](rebuild.md) · [System map](../guide/system.md)
