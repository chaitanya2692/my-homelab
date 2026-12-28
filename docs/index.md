---
description: Why a Blu-ray hobby grew into a small Kubernetes homelab.
---

# 💿 I just wanted to watch a Blu-ray

I wanted to watch a Blu-ray without compressing the movie all over again. So why does this repo have a Kubernetes cluster in it?

A disc player would have saved me an astonishing amount of YAML. I put the services that manage my library on K3s. But when I press Play, CoreELEC on the Homatics Box reads the file directly from a Samba share on the Ubuntu VM running on Proxmox VE on the Dell OptiPlex.

“Uncompressed” here means I don't want to apply another lossy encode to the movie before playback. Blu-ray video is already encoded; the point is to preserve the disc's existing video and audio streams where the client and equipment can play them directly.

[Read the story](story/playback.md){ .md-button .md-button--primary }
[Open the field guide](guide/system.md){ .md-button }

![An optical disc beside a home media server and TV](assets/images/homelab.png)

## :lucide-book-open: Follow the question { #follow-the-question }

1. [What happens when I press Play?](story/playback.md) — how does a movie get from the Ubuntu filesystem to the TV?
2. [Who tells my browser where Jellyfin lives?](story/pihole.md) — how does the Pi-hole guest answer LAN lookups without proxying the request?
3. [What happens to the lights when I press Play?](story/home-assistant.md) — how do Zigbee, Thread and Wi-Fi devices meet in Home Assistant?
4. [How does Jellyfin get HTTPS on my LAN?](story/network.md) — one wildcard certificate, five namespaces, no public web server.
5. [Could I build it twice?](story/rebuild.md) — what does a fresh-cluster handoff restore, and what stays outside Git?
6. [Where did my files go?](story/storage.md) — what do these claims hold, and what would an actual restore require?
7. [How much memory does a movie need?](story/limits.md) — what can a request, limit or sizing panel tell me?
8. [What does an empty graph mean?](story/monitoring.md) — is the signal missing at discovery, transport, or query time?

## :lucide-compass: Skip to the useful bit { #skip-to-the-useful-bit }

<div class="grid cards" markdown>

- :lucide-network: **System map**

    Find the Proxmox guests, five overlays, route matrix, storage claims, and dashboards actually included.

    [Map the repository](guide/system.md)

- :lucide-tv: **Trace a movie**

    Trace a missing import, inaccessible URL, playback mode, audio path, or HDR transition.

    [Trace playback](guide/playback.md)

- :lucide-rocket: **First install**

    Check the host, review pruning, and find the right path for a new or existing cluster.

    [Read the install path](guide/bootstrap.md)

- :lucide-activity: **Operations**

    Jump to GitOps state, PVC placement, resource sizing, or the next scrape/query check.

    [Find the checks](guide/operations.md)

</div>
