---
description: How cert-manager, Cloudflare DNS-01 and Traefik give internal services a publicly trusted wildcard certificate.
---

# 🌐 How does Jellyfin get HTTPS on my LAN?

When I open `https://jellyfin.my-homelab.party` in a browser on my LAN, I want a certificate the browser already trusts. How can Let's Encrypt verify a server it can't reach?

It doesn't have to. With **DNS-01**, I prove control of the domain by publishing a temporary TXT record. LAN DNS points my browser to Traefik. Public DNS tells Let's Encrypt that I control the name. Neither step requires forwarding a port from the internet.

I added TLS in [PR #13](https://github.com/chaitanya2692/my-homelab/pull/13). I later tried external access in [PR #678](https://github.com/chaitanya2692/my-homelab/pull/678), reverted most of it because I didn't need it, and removed CrowdSec. All services, including Jellyfin, are intended for internal use only.

## :lucide-lock: How TLS reaches each route { #how-tls-reaches-each-route }

```mermaid
flowchart TD
  C["Certificate: *.my-homelab.party"] --> CM["cert-manager"]
  CM -->|Publish challenge TXT| CF["Cloudflare DNS"]
  LE["Let's Encrypt"] -->|Check TXT| CF
  LE -->|Issue certificate| CM
  CM --> S["TLS Secret in infra"]
  S -->|Reflector copies on update| H["TLS Secret in htpc"]
  H -->|IngressRoute tls.secretName| T["Traefik"]
  B["Browser on the LAN"] -->|HTTPS :443| T
  T -->|HTTP :8096| J["Jellyfin"]
```

### Proving control of the name

The [Certificate](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/cert-manager/certificates/certificate.yaml) named `cluster-certificate` in `infra` requests `*.my-homelab.party`. That covers `jellyfin.my-homelab.party` and `grafana.my-homelab.party`, but neither the bare domain nor `tv.jellyfin.my-homelab.party`.

Its `issuerRef` points to the [ClusterIssuer](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/cert-manager/issuers/cluster-issuer.yaml) `letsencrypt-issuer`. For the `my-homelab.party` zone, cert-manager uses the Cloudflare solver to publish a TXT record at `_acme-challenge.my-homelab.party`. The solver reads the `cloudflare-token` key from `cloudflare-token-secret` in `infra`, the configured cluster resource namespace. The token needs permission to read the zone and edit its DNS records.

There's a wrinkle when the same domain has different answers inside and outside the house. Before asking Let's Encrypt to validate, cert-manager checks that the TXT record is visible. I [configured that check](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/cert-manager/values.yaml) to use only `1.1.1.1:53` and `9.9.9.9:53`. A correct answer from my LAN resolver alone wouldn't tell me what the public resolvers see.

### Issuing once and renewing across namespaces

After validation, cert-manager stores the certificate chain and private key in a TLS Secret in `infra`. The `secretTemplate` on the Certificate annotates that Secret for [Reflector](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/cert-manager/kustomization.yaml). When cert-manager renews the certificate, Reflector propagates the updated Secret to `argocd`, `htpc`, `utils` and `monitoring`.

Each IngressRoute points to the copy in its own namespace through `spec.tls.secretName`. The convenience costs me a shared private key: anyone who can read one of those Secrets can use the wildcard certificate for the other covered names, too.

### Keeping the issuer and routes in sync

The base manifests leave the ACME server and Secret names to Kustomize. The issuer's account key identifies cert-manager to Let's Encrypt. Traefik needs the **TLS Secret**, not that account key.

| Environment | ACME account key Secret | TLS Secret referenced by routes |
| --- | --- | --- |
| [Staging issuer](https://github.com/chaitanya2692/my-homelab/blob/main/overlays/environment/staging-infra/kustomization.yaml) | `letsencrypt-staging` | [Staging ingress](https://github.com/chaitanya2692/my-homelab/blob/main/overlays/environment/staging-ingress/kustomization.yaml): `staging-certificate-secret` |
| [Production issuer](https://github.com/chaitanya2692/my-homelab/blob/main/overlays/environment/production-infra/kustomization.yaml) | `letsencrypt-production` | [Production ingress](https://github.com/chaitanya2692/my-homelab/blob/main/overlays/environment/production-ingress/kustomization.yaml): `production-certificate-secret` |

All five overlays select `production-ingress`; `infra` also selects `production-infra`. To test issuance against staging, switch both components together. Otherwise cert-manager can report a healthy staging certificate while Traefik still serves the old production one. Clients won't trust a staging certificate by default.

## :lucide-network: From the LAN to Jellyfin { #from-the-lan-to-jellyfin }

[LAN DNS](pihole.md#lan-dns) should resolve the Jellyfin hostname to [Traefik's LoadBalancer address](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/traefik/values.yaml). On a different network, reserve an address inside the [MetalLB pool](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/metallb/metallb.yaml) but outside DHCP allocation. Update the pool, Service address and LAN DNS together.

Traefik redirects HTTP to HTTPS on `websecure`. During the TLS handshake, the browser sends the hostname via SNI so Traefik can select the wildcard certificate. Only after that handshake does Traefik match the HTTP `Host` rule and forward the request to the [Jellyfin Service](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/jellyfin/service.yaml) over **HTTP on port 8096**.

!!! warning "The client verifies Traefik, not the backend"
    TLS ends at Traefik for Jellyfin. Even for HTTPS backends, `serversTransport.insecureSkipVerify=true` disables upstream certificate verification on Traefik's default transport.

### Checking the certificate Traefik serves

I start with the hostname, not the Kubernetes objects. This checks the chain and hostname against the local trust store and prints the leaf certificate's issuer, validity and covered names.

```sh
host=jellyfin.my-homelab.party
getent ahostsv4 "$host"
kubectl -n infra get svc -l app.kubernetes.io/name=traefik
openssl s_client -connect "$host:443" -servername "$host" -verify_hostname "$host" -verify_return_error </dev/null |
  openssl x509 -noout -issuer -dates -ext subjectAltName
```

If DNS disagrees with Traefik's `EXTERNAL-IP`, set `vip` to that LAN address and try `curl -I --resolve "$host:443:$vip" "https://$host/"`. This bypasses DNS without changing the name the client verifies.

If the certificate is wrong or expired, trace it from issuance to the route without printing any private keys:

```sh
kubectl get clusterissuer letsencrypt-issuer
kubectl -n infra describe certificate cluster-certificate
kubectl -n infra get orders.acme.cert-manager.io,challenges.acme.cert-manager.io
kubectl -n htpc get ingressroute ingressroute-external -o jsonpath='{.spec.tls.secretName}'
kubectl -n infra get secret production-certificate-secret -o name
kubectl -n htpc get secret production-certificate-secret -o name
```

- **Challenge pending:** inspect the Challenge's `Reason` and check `dig @1.1.1.1 TXT _acme-challenge.my-homelab.party` while validation is in progress. cert-manager cleans up the TXT record afterward.
- **Certificate ready, wrong certificate served:** compare the route's Secret name with the Certificate's `spec.secretName` and check that Reflector created the copy in `htpc`.
- **TLS succeeds, request fails:** check route middleware and app sign-in for an access denial. For an unavailable backend, check `kubectl -n htpc get endpointslices -l kubernetes.io/service-name=jellyfin` for ready endpoints.

## :lucide-shield-check: What the certificate doesn't control { #who-gets-through }

The same wildcard certificate works for every host below. Access rules are separate. Jellyfin's [HTPC route](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/ingress-route.yaml) is still named `ingressroute-external` and lacks the `local-only` middleware. Its internal-only intent depends on the network edge keeping Traefik unreachable from the internet.

These are host prefixes under `my-homelab.party`. The other routes live in [infra](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/ingress-route.yaml), [utils](https://github.com/chaitanya2692/my-homelab/blob/main/base/utils/ingress-route.yaml), [monitoring](https://github.com/chaitanya2692/my-homelab/blob/main/base/monitoring/ingress-route.yaml) and [Argo CD](https://github.com/chaitanya2692/my-homelab/blob/main/argocd/values.yaml).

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

[`local-only`](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/traefik/local-only.yaml) checks the source IP against private RFC1918 ranges. [`homelab-auth`](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/traefik/secret/middleware.yaml) adds HTTP basic authentication. Neither changes which certificate Traefik presents.

**Next question:** who installs the controllers that make those objects mean anything? [Could I build it twice?](rebuild.md) · [System map](../guide/system.md)
