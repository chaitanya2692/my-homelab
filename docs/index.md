---
description: Why a Blu-ray hobby grew into a small Kubernetes homelab.
---

# 💿 I just wanted to watch a Blu-ray

I wanted to watch a Blu-ray without compressing the movie all over again. So why does this repo have a Kubernetes cluster in it?

It doesn't. A disc player would have saved me an astonishing amount of YAML. But I put the first media services on K3s, and now I can ask a much more interesting question: if I change the audio track on the couch, why might the CPU graph change on the server?

“Uncompressed” here means I don't want to apply another lossy encode to the movie before playback. Blu-ray video is already encoded; the point is to preserve the disc's existing video and audio streams where the client and equipment can play them directly.

[Read the story](story/playback.md){ .md-button .md-button--primary }
[Open the field guide](guide/system.md){ .md-button }

![An optical disc beside a home media server and TV](assets/images/homelab.png)

## :lucide-book-open: Follow the question { #follow-the-question }

1. [What happens when I press Play?](story/playback.md) — where does a file become a library item, then a stream?
2. [Who can reach my movie server?](story/network.md) — what do the address, route, middleware and certificate each do?
3. [Could I build it twice?](story/rebuild.md) — what does a fresh-cluster handoff restore, and what stays outside Git?
4. [Where did my files go?](story/storage.md) — what do these claims hold, and what would an actual restore require?
5. [How much memory does a movie need?](story/limits.md) — what can a request, limit or sizing panel tell me?
6. [What does an empty graph mean?](story/monitoring.md) — is the signal missing at discovery, transport, or query time?

## :lucide-compass: Skip to the useful bit { #skip-to-the-useful-bit }

<div class="grid cards" markdown>

- :lucide-network: **System map**

    Find the five overlays, route matrix, storage claims, and dashboards actually included.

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
