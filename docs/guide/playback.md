---
description: Trace the configured Jellyfin request path, storage mount, and render device.
---

# 🎞️ Trace a movie

## :lucide-files: Follow the manifests { #follow-the-manifests }

- **Download complete, movie missing?** Compare qBittorrent's category and path with the import history before rescanning. [Follow the file](../story/playback.md#from-search-to-library).
- **Buffering?** Read the playback reason before assuming the server needs CPU. [Identify the changed stream](../story/playback.md#which-streams-changed) and check the [render mount](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/jellyfin/deployment.yaml).
- **Wrong audio or HDR?** Compare [CoreELEC and Kodi settings](../story/playback.md#set-up-the-player), then [test one track at a time](../story/playback.md#verify-playback).

## :lucide-route: Interpret the route { #interpret-the-route }

- **URL unreachable?** Compare DNS with the LoadBalancer address, then [follow the request to port 8096](../story/network.md#from-the-lan-to-jellyfin).
- **Access denied?** Look up the host in the [route matrix](../story/network.md#who-gets-through) and compare the [HTPC rules](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/ingress-route.yaml).
- **Wrong certificate?** Compare the issuer, route reference and [reflected Secret name](../story/network.md#how-tls-reaches-each-route).
