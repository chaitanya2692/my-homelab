---
description: Troubleshoot CoreELEC playback over Samba and check Jellyfin's separate web interface.
---

# 🎞️ Trace a movie

## :lucide-files: Follow the file to CoreELEC { #follow-the-manifests }

- **Download complete, movie missing?** Compare qBittorrent's category and path with the import history before rescanning. [Follow the file](../story/playback.md#from-search-to-library).
- **Buffering?** [Compare local and SMB playback](../story/playback.md#verify-playback) on the Homatics Box. Check the LAN connection through the router and the Ubuntu Samba share on the Dell OptiPlex.
- **Wrong audio or HDR?** Compare [CoreELEC and CoreELEC settings](../story/playback.md#set-up-the-player), then [test one track at a time](../story/playback.md#verify-playback).

## :lucide-route: Check the separate Jellyfin web interface { #interpret-the-route }

- **URL unreachable?** Compare DNS with the LoadBalancer address, then [follow the request to port 8096](../story/network.md#from-the-lan-to-jellyfin).
- **Access denied?** Look up the host in the [route matrix](../story/network.md#who-gets-through) and compare the [HTPC rules](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/ingress-route.yaml).
- **Wrong certificate?** Compare the issuer, route reference and [reflected Secret name](../story/network.md#how-tls-reaches-each-route).
- **GPU mapped but transcode still on CPU?** Check the playback mode and FFmpeg log against [the Jellyfin GPU path](../story/playback.md#jellyfin-gpu).
