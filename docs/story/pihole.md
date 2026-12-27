---
description: How Pi-hole answers LAN DNS, filters domain lookups and points local service names toward Traefik.
---

# 🛡️ Who tells my browser where Jellyfin lives?

Ubuntu originally ran directly on the Dell OptiPlex. Once the Kubernetes `htpc` workloads were running, I still had capacity to explore sharing the same CPU. I moved the host to Proxmox VE and used helper scripts to freshly provision an Ubuntu VM for K3s and Samba, a Pi-hole LXC container, and a Home Assistant VM. The router gives these guests stable addresses. This came before I started working on TLS in K3s.

The [community Pi-hole installer](https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/ct/pihole.sh) is where I started. These guests have separate lifecycles, but they still share one physical machine; Argo CD manages the Kubernetes boundary, not the Proxmox guests. I checked Pi-hole's current configuration on 27 December 2026.

## :lucide-network: LAN DNS { #lan-dns }

My router distributes Pi-hole as the LAN's DNS resolver. Pi-hole's own DHCP server is off, so address assignment remains with the router. For example, when a client asks for `jellyfin.my-homelab.party`, Pi-hole's explicit local entry returns the same address Traefik uses for ingress. The other names in the [route matrix](network.md#who-gets-through) follow the same pattern.

That answer only maps a name to an address. Pi-hole does not proxy the browser request: the browser connects to Traefik, which selects a route and backend. A local DNS entry is not a wildcard record, proof that a route exists, or proof that a certificate was issued.

Cloudflare's public DNS has a different job: cert-manager temporarily publishes a TXT record there so Let's Encrypt can validate domain control. That DNS-01 check is separate from the [LAN path and TLS handshake](network.md#how-tls-reaches-each-route).

## :lucide-shield: Filtering a lookup { #filtering }

A domain matching an enabled blocklist or custom rule gets Pi-hole's configured NULL-mode response; CNAME inspection can also reveal a blocked target behind an alias. A cached answer can be returned without another upstream request. An allowed cache miss is forwarded to a resolver listening on Pi-hole's own loopback port `5335`.

DNS filtering works by hostname, not by inspecting page content. If an ad shares a hostname with the page or another resource the browser needs, blocking that name could break both; Pi-hole cannot selectively remove just the ad from an otherwise allowed response. Some pages can therefore still show ads.

When a direct query to another resolver succeeds but the normal lookup fails, that points toward which resolver the client is using or how its DNS request reaches Pi-hole. A successful DNS answer alone says nothing about whether TLS validates or the selected backend responds.

**Next question:** [What happens to my lights when I press Play?](home-assistant.md) · [System map](../guide/system.md#homelab-architecture)
