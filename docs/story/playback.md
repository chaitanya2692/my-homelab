---
description: The path from a movie library to the screen, and why direct play matters.
---

# 🎬 What happens when I press Play?

Suppose I pick the lossless track, hit Play, and get sound. Did I get the track I picked?

I have to check the track in the file, what Kodi sends over HDMI and what the soundbar receives. The server just hands over the bytes.

My [first media commit](https://github.com/chaitanya2692/my-homelab/commit/bb905083cdf72a6f4e0dfb90fca8a0b2dd9ffd1f) already had Emby and Transmission on K3s. Later in March 2024 I replaced Emby with Jellyfin in [PR #8](https://github.com/chaitanya2692/my-homelab/pull/8). By December 2025 I was writing down which HDMI socket to use in [PR #328](https://github.com/chaitanya2692/my-homelab/pull/328).

Here's the part you wouldn't guess from the Kubernetes manifests. **Kodi runs on a separate Homatics Box.** It reads movies and series directly from the Ubuntu filesystem over a Samba share. The request goes from Kodi through the LAN router to the Dell OptiPlex. Neither Jellyfin nor Traefik is involved.

So how does the file get there?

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
  L --> U["Ubuntu filesystem on the Dell OptiPlex"]
  V --> U
  K["Kodi on the Homatics Box"] -->|SMB| A["LAN router"]
  A --> D["Samba on Ubuntu"]
  D --> U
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
4. Browse the Samba share in Kodi's **Videos → Files**. If the file is missing there, check the exported directory and read permissions on Ubuntu. If it opens there but doesn't appear in the library, check the source's content type and rescan it in Kodi.

qBittorrent and Gluetun are containers in the same pod, sharing the pod network namespace. The downloader's network path is intended to use Gluetun's WireGuard tunnel; the pod mounts `/dev/net/tun` and grants `NET_ADMIN` to Gluetun. The Web UI is exposed on port `8080`. The namespace's [`NetworkPolicy`](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/network-policy.yaml) allows egress for the Gluetun-labeled pod to let tunnel setup occur, but that broad allow rule does not itself enforce tunnel use or prove the tunnel is connected. Keep that distinction when diagnosing connectivity.

## :lucide-audio-lines: Which streams changed { #which-streams-changed }

Samba serves the file as stored. Kodi selects the tracks, renders subtitles and either decodes the audio or passes the bitstream to the soundbar. I can switch tracks without asking the Dell to transcode anything.

### Separate case: playback in Jellyfin

When troubleshooting a Jellyfin client, I use Jellyfin's [playback modes](https://jellyfin.org/docs/general/post-install/transcoding/#types-of-transcoding). None of these modes describes Kodi reading a file over SMB.

| Mode | What the server sends |
| --- | --- |
| Direct Play | The original file is delivered untouched. |
| Remux | The streams are copied into a different container; audio and video are not re-encoded. |
| Direct Stream | The video remains original while audio is transcoded. |
| Transcode | Video is converted to a different format or otherwise re-encoded; audio may also change. |

Audio passthrough is a separate client/output behavior: the player can pass a supported encoded audio bitstream downstream for the soundbar to decode. A server may still direct-play video while the client decodes audio, or Jellyfin may transcode audio because the client or delivery path cannot accept it. GPU acceleration concerns server-side video processing; it does not make the receiver support another audio format.

Subtitle burn-in can force video transcoding when the client cannot render the subtitle format itself. Bitrate limits and unsupported codecs or containers can also change the delivery mode. HDR tone mapping is another video-processing step when HDR content must be converted for an SDR display; whether it is needed depends on the display and client path. The GPU path is separate from Kodi's SMB playback; the next section explains how Jellyfin gets device access.

## :lucide-settings: How Jellyfin gets the GPU { #jellyfin-gpu }

I followed the [strongtz/i915-sriov-dkms tutorial](https://github.com/strongtz/i915-sriov-dkms) to use Intel SR-IOV. Proxmox VE assigns a virtual function of the integrated GPU to the Ubuntu VM, rather than passing through the whole physical function. The guest's `i915` driver exposes `/dev/dri/renderD128`.

The [Jellyfin Deployment](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/jellyfin/deployment.yaml) runs privileged and mounts that Ubuntu device through a `hostPath` at the same path using `render-device`. The device mapping makes the render node available to the container; it does not prove that a particular stream uses it. During a transcode, check the Jellyfin playback mode and corresponding FFmpeg log for hardware video processing.

This path does not affect Kodi's SMB playback or HDMI audio passthrough.

## :lucide-tv: Set up the player { #set-up-the-player }

For optimal quality with high-end audio/video formats, a dedicated client setup eliminates transcoding issues common with TV-integrated clients:

- **Client Device**: [Homatics Box R 4K Plus](https://www.homatics.com/products/box-r-4k-plus) running [CoreELEC](https://coreelec.org/)
  - Enables hardware-accelerated decoding and HDMI passthrough for Dolby Vision, HDR10/10+, Dolby Atmos, DTS:X, and lossless codecs. (Ref: [Device Codec Compatibility](https://docs.google.com/spreadsheets/u/0/d/15i0a84uiBtWiHZ5CXZZ7wygLFXwYOd84/htmlview#gid=845372636))
  - Avoids transcoding limitations of WebOS clients that force AAC audio conversion and HDR fallbacks from Dolby Vision 7.

- **Connection Chain**: Router —> LAN —> Homatics Box —> HDMI —> Samsung HW-Q995D Soundbar —> HDMI eARC —> LG G4 TV.
  - **Compatibility**: Full support for Dolby Vision 7.6 (with FEL) and Dolby TrueHD Atmos lossless audio passthrough. (Ref: [Test Results](https://discourse.coreelec.org/t/ce-ng-dolby-vision-fel-for-dv-licensed-socs-s905x2-s922x-z-s905x4/50953))

- **Key Advantages**:
  - Eliminates audio transcoding to AAC and video fallbacks to standard HDR
  - Reduces latency and server load through direct bitstreaming
  - Future-proofs for 8K/120Hz content with HDMI 2.1 compliance

> 💡 **Hardware Optimization**: This setup prioritizes direct play over compatibility, ensuring lossless transmission of advanced formats like Dolby Vision 7 and Dolby Atmos through the entire chain.

### Setup Instructions

#### Initial Installation

- Get a USB Drive and flash [CoreELEC 21.3](https://github.com/CoreELEC/CoreELEC/releases/download/21.3-Omega/CoreELEC-Amlogic-ng.arm-21.3-Omega-Generic.img.gz) using [Balena Etcher](https://etcher.balena.io/).
- Browse to the Device Trees folder on USB flash drive, and:
  - Copy the correct `sc2_s905x4_sei_smb_280.dtb` image file for the device to the root folder, the same level as `kernel.img`
  - Rename it to `dtb.img` (ignore any warnings after renaming)
- Copy the [dovi.ko](https://drive.google.com/file/d/1985DIi9Bh6ZIm2IXCpCuhCvQQk9xCNCQ/view?usp=drive_link) file into the same location.
- Insert the USB drive into any of the USB ports on the box and insert the power adapter. The device should boot to CoreELEC via the USB.
  - If not, either restart the device from the Android TV GUI until it identifies the USB drive or try the reset button technique on the [official website](https://wiki.coreelec.org/coreelec:ceboot) and try to reboot from the android recovery menu
- Once you see the CoreELEC logo and the OS has successfully booted, complete the initial setup
  - Enable SSH for debugging or development (recommended)
- SSH into the device after it is assigned an IP address and copy the latest release from [avdvbuilds](https://github.com/avdvplus/Builds) in the [update folder](https://wiki.coreelec.org/coreelec:updates#update_by_manual_place_a_update_file) and reboot.

#### Kodi Configuration

**Cache Settings** (Settings → Services → [Caching](https://kodi.wiki/view/Settings/Services/Caching))

- Turn on expert settings and modify:
  - **Buffer mode**: All network filesystems (optimizes network streaming)
  - **Memory Size**: 512MB (allocates sufficient buffer for 4K Remuxes)
  - **Read Factor**: 10.00x (reduces buffering during playback)

**Audio Settings** (Settings → Services → Audio)

- Configure for lossless ATMOS passthrough:
  - **Audio Output Device**: ALSA:AML-AUGESOUND, HDMI Multi Ch PCM
  - **Number of Channels**: 7.1
  - **Output Configuration**: Best Match
  - **Keep Audio Device Alive**: Always (prevents audio device reinitialization)
  - **Enable "Audio Passthrough"**: Enabled
  - **Passthrough Output Device**: ALSA:AML-AUGESOUND, HDMI
  - **Enable all audio codecs**: AC3, E-AC3, DTS, TrueHD, DTS-HD (for Dolby Atmos/DTS:X support)

**Display Settings** (Settings → Services → Display)

- Turn on expert settings and modify:
  - **Enable "Disable Noise Reduction"**: Enabled (preserves original video quality)
  - **Dolby Vision LED Mode**: TV-Led (optimizes DV tone mapping)

**(Optional) Debug Logging** (Settings → Services → Logging)

- **Enable Debug logging**: For troubleshooting only (disable after resolving issues as it consumes CPU)

#### System Configuration

**Network Settings** (Settings → CoreELEC → Network)

- **Turn off wireless connection** (wired Ethernet ensures stable streaming for high-bitrate content)

**Update Settings** (Settings → CoreELEC → Updates)

- **Turn off all settings** (prevents automatic updates that may cause instability)

#### Jellyfin Integration

- Install [Jellyfin](https://jellyfin.org/docs/general/clients/kodi/#embedded-devices-android-tv-firestick-and-other-tv-boxes) and navigate the GUI to add all libraries.
- Shutdown the device. Connect it to Dolby Vision display or soundbar with passthrough capabilities. Ensure a wired LAN connection as well.

**NOTE** - Prefer [sambashare](https://wiki.coreelec.org/coreelec:smb) to reduce complexity.

### :lucide-circle-play: Verify playback { #verify-playback }

Movies which are in Dolby Vision 7.6 with FEL should work now. There might be a few frame drops for a few seconds while the TV display switches between SDR to Dolby Vision.

- **Workaround**: Rewind the movie to the beginning. It should play perfectly as the display has already switched to the desired mode.

**Next question:** [Who tells my browser where Jellyfin lives?](pihole.md) · [Playback field guide](../guide/playback.md)
