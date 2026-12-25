---
description: The path from a movie library to the screen, and why direct play matters.
---

# 🎬 What happens when I press Play?

Suppose I pick the lossless track, hit Play, and get sound. Did I get the track I picked?

I can answer that question three different ways by looking at the file, the server and the soundbar. The answers can all be different. Which is a little irritating, given that the whole point of this project was to leave the movie alone.

My [first media commit](https://github.com/chaitanya2692/my-homelab/commit/bb905083cdf72a6f4e0dfb90fca8a0b2dd9ffd1f) already had Emby and Transmission on K3s. Later in March 2024 I replaced Emby with Jellyfin in [PR #8](https://github.com/chaitanya2692/my-homelab/pull/8). By December 2025 I was writing down which HDMI socket to use in [PR #328](https://github.com/chaitanya2692/my-homelab/pull/328).

Let's start at the other end. What file is Jellyfin actually opening?

## :lucide-library: From search to library { #from-search-to-library }

Take one movie. In Radarr I choose a root folder and a quality profile. If I want a remux, a smaller encode of the same film at the same resolution isn't an equivalent choice. I check the allowed qualities, their order, the upgrade cutoff and any release preferences **before** searching. For TV, Sonarr makes that decision per monitored episode.

```mermaid
flowchart TD
  R["Radarr: movie"] --> S["Filter by profile"]
  T["Sonarr: episode"] --> S
  S --> P["Prowlarr indexers"]
  P -.-> F["Optional FlareSolverr"]
  P --> M["Manager selects release"]
  M --> B["qBittorrent verifies pieces"]
  B --> C["Completed download"]
  C --> I["Radarr import + rename"]
  C --> E["Sonarr import + rename"]
  I --> L["/data/media/movies"]
  E --> V["/data/media/tv"]
  L --> J["Jellyfin library scan"]
  V --> J
  J --> K["Pick audio and subtitles, then play"]
```

Prowlarr manages the indexers the two managers can search. FlareSolverr is an optional helper for an indexer that needs it. The manager filters results against the profile and submits a release to the download client. qBittorrent checks the pieces against their hashes. Completion tells the manager there's something to import; it doesn't tell Jellyfin there's a new movie.

I unified the media paths in [PR #27](https://github.com/chaitanya2692/my-homelab/pull/27). In July 2026 [PR #849](https://github.com/chaitanya2692/my-homelab/pull/849) replaced Transmission with qBittorrent. The useful part of the earlier change survived: the path one program reports means the same thing to the next.

Compare the [Radarr](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/radarr/deployment.yaml), [Sonarr](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/sonarr/deployment.yaml), [qBittorrent](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/qbittorrent/deployment.yaml) and [Jellyfin](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/jellyfin/deployment.yaml) mounts on [htpc-pvc](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/persistent-volume-claim.yaml):

| Workload | Container path | Meaning |
| --- | --- | --- |
| qBittorrent, Radarr, Sonarr | `/data` | Same shared data tree for completed downloads and library imports. |
| Radarr | `/data/torrents/radarr` → `/data/media/movies` | Movie download area and movie library root. |
| Sonarr | `/data/torrents/tv-sonarr` → `/data/media/tv` | Episode download area and TV library root. |
| Jellyfin | `/data/media` | Only the `data/media` subpath for the library; no torrent directory. |

The first three programs mount the claim's `data` subpath at `/data`. Radarr and Sonarr's init containers create the directories and set ownership to `1000:1000`. One filesystem makes hardlinks possible: a library entry and a seeding torrent can refer to the same bytes. Whether the client and manager actually use hardlinks, categories, rate schedules, credentials or automatic upgrades is an in-app question.

**Completed download, invisible movie?** I work forward from the last thing I know happened.

1. In qBittorrent, inspect the completed file's full path and category. Compare them with Radarr's download client settings. For TV, check the `tv-sonarr` category and path against Sonarr instead.
2. In Radarr's Activity queue and history, look for an import error. Can its user read the reported file and write the movie root? A path like `/downloads` inside one container won't suddenly mean `/data/torrents/radarr` inside another.
3. Check the actual imported name under `/data/media/movies`, including title and year. For TV, check the season and episode naming under `/data/media/tv`. Match any external subtitle's basename to the renamed file; a subtitle language suffix can identify the track. The manifests don't fetch subtitles for me.
4. Only now check Jellyfin's library root, read permissions and scan. Scanning the movie directory ten times won't find a file that's still only in the torrent directory.

qBittorrent and Gluetun are containers in the same pod, sharing the pod network namespace. The downloader's network path is intended to use Gluetun's WireGuard tunnel; the pod mounts `/dev/net/tun` and grants `NET_ADMIN` to Gluetun. The Web UI is exposed on port `8080`. The namespace's [`NetworkPolicy`](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/network-policy.yaml) allows egress for the Gluetun-labeled pod to let tunnel setup occur, but that broad allow rule does not itself enforce tunnel use or prove the tunnel is connected. Keep that distinction when diagnosing connectivity.

## :lucide-audio-lines: Which streams changed { #which-streams-changed }

Jellyfin distinguishes playback modes; the names are not interchangeable. Its [playback-mode documentation](https://jellyfin.org/docs/general/post-install/transcoding/#types-of-transcoding) describes whether it can send the source unchanged or must alter it.

| Mode | What the server sends |
| --- | --- |
| Direct Play | The original file is delivered untouched. |
| Remux | The streams are copied into a different container; audio and video are not re-encoded. |
| Direct Stream | The video remains original while audio is transcoded. |
| Transcode | Video is converted to a different format or otherwise re-encoded; audio may also change. |

Audio passthrough is a separate client/output behavior: the player can pass a supported encoded audio bitstream downstream for the soundbar to decode. A server may still direct-play video while the client decodes audio, or Jellyfin may transcode audio because the client or delivery path cannot accept it. GPU acceleration concerns server-side video processing; it does not make the receiver support another audio format.

Subtitle burn-in can force video transcoding when the client cannot render the subtitle format itself. Bitrate limits and unsupported codecs or containers can also change the delivery mode. HDR tone mapping is another video-processing step when HDR content must be converted for an SDR display; whether it is needed depends on the display and client path. Jellyfin's deployment mounts the host render device `/dev/dri/renderD128` and runs privileged, but that is a device access configuration—not proof that hardware acceleration is enabled, supported, or used for a particular stream.

## :lucide-tv: Set up the player { #set-up-the-player }

The following is the historical setup documented around [PR #328](https://github.com/chaitanya2692/my-homelab/pull/328), not a claim about today's equipment: Homatics Box R 4K Plus → HDMI → Samsung HW-Q995D soundbar → LG G4 television, with the player on wired LAN. The box connects to the soundbar; the soundbar connects to the TV's eARC-capable HDMI port. eARC carries the TV's return audio toward the soundbar; in this chain, audio from the box reaches the soundbar directly. Exact format support still depends on firmware, files, and device settings.

!!! warning "Flashing erases the selected drive"
    Back up the removable media and verify the target drive and exact box revision. These are my historical settings, not a recommendation to install an old build on a different box.

1. Select the compatible [CoreELEC image](https://coreelec.org/) for the device. My notes used **21.3**, Amlogic-ng Generic. Flash the image to the USB drive with an image writer, then reopen its boot partition.
2. For this model, copy `sc2_s905x4_sei_smb_280.dtb` from `device_trees` to the root of that partition, beside `kernel.img`. Rename the copy `dtb.img`.
3. Connect Ethernet, insert the drive and power on. If Android starts instead, follow the device-specific USB boot and recovery options in the [CoreELEC boot instructions](https://wiki.coreelec.org/coreelec:ceboot). Finish the first-run wizard and check that the wired interface has a connection. Profile 7 FEL depended on a compatible Dolby Vision module and build for this hardware.
4. Install the official Jellyfin repository in Kodi, then **Install from repository → Jellyfin Kodi Add-ons → Video add-ons → Jellyfin**. Follow [Jellyfin for Kodi](https://jellyfin.org/docs/general/clients/kodi/): enter the full HTTPS reverse-proxy URL, sign in, choose **Add-on** mode and select the libraries to sync.

**Native** mode is a different experiment. Kodi reads from SMB or NFS using path mappings, bypassing Jellyfin for file delivery. A mount at `/data/media` in a server pod doesn't publish a share to the living room. I use Add-on mode to test the Jellyfin delivery path.

In Kodi Settings, switch the settings level to **Expert**. Here are the values I would compare, one group at a time. Menu names vary by build.

| Menu | Historical setting | What it changes |
| --- | --- | --- |
| Services → [Caching](https://kodi.wiki/view/Settings/Services/Caching) | All network filesystems, memory size 512 MB, read factor 10× | How far and how aggressively to read ahead. Budget RAM first; a buffer can't fix sustained low throughput. |
| System → Audio | `ALSA:AML-AUGESOUND, HDMI Multi Ch PCM`, 7.1 channels, output configuration **Best Match**, keep audio device alive **Always** | Output for audio the player decodes. The channel count isn't a passthrough switch. |
| System → Audio → Passthrough | Allow passthrough; `ALSA:AML-AUGESOUND, HDMI` | Enable only receiver-supported AC3, E-AC3, DTS, TrueHD and DTS-HD options. Unsupported bitstreams can mean silence. |
| Display / CoreELEC video options | TV-led Dolby Vision; **Disable noise reduction** on | Leave Dolby Vision processing to a compatible TV and avoid extra filtering. |
| System → Logging | Debug logging temporarily on | Reproduce once, then switch it off. |

## :lucide-circle-play: Verify playback { #verify-playback }

Use one known compatible sample and change one variable at a time. First inspect Jellyfin's playback mode and any transcode reason. Then retry with another audio track, and separately with subtitles off/on. Compare the receiver's reported input format with the TV's reported HDR mode. That separates a server conversion from an audio handoff or display-mode change.

A brief SDR/Dolby Vision transition at the opening can be a display lock transition; retry the opening after the display settles before calling it sustained buffering. If playback keeps pausing, check the client link, server delivery mode, and storage/network path rather than assuming the title needs more CPU. The historical goal was Profile 7 FEL video with TrueHD Atmos passthrough. That target explains why the chain and track choices mattered; it does not establish that a particular file or device combination achieved it.

**Next question:** how does the request reach Jellyfin, and which route rules apply? [Follow the networking story](network.md), or use the [playback field guide](../guide/playback.md).
