---
description: How Home Assistant connects Zigbee, Thread and Wi-Fi devices, and coordinates lights with media playback.
---

# 🏠 What happens to the lights when I press Play?

Before buying an apartment, I spent a lot of time researching home automation. Home Assistant looked like a way to keep flexibility across devices from different makers. I now run Home Assistant OS in a Proxmox KVM guest, alongside the Ubuntu VM and Pi-hole container—not as a Kubernetes workload.

The running setup has separate Apps for Mosquitto, Zigbee2MQTT, Matter Server and OpenThread Border Router. Those are software services, not names for the radios themselves. Home Assistant brings their device events and automations together. I checked the current setup on 27 December 2026.

## :lucide-lightbulb: Zigbee lights and controls { #zigbee }

Most of my ceiling lights and bulbs are IKEA devices on Zigbee. A SkyConnect coordinator connects that network to Zigbee2MQTT; Mosquitto carries its messages to Home Assistant. My Philips Hue dimmer and Tap dial switches, plus a Philips Hue motion sensor, use this same Zigbee path. The switches can toggle or adjust lights through their Zigbee2MQTT actions.

The Philips Hue motion sensor is distinct from the Aqara Motion and Light Sensor P2. The Hue sensor is Zigbee; the Aqara is the Thread device described next.

## :lucide-radio: Matter, Thread and Wi-Fi { #matter }

The Aqara P2 reaches Home Assistant through Matter Server and the OpenThread Border Router. My custom setup uses a [Nordic nRF52840 Dongle](https://www.nordicsemi.com/Products/Development-hardware/nRF52840-Dongle) as the Thread radio. The dongle is not itself the Matter Server: the border router joins the Thread network to the IP network, and Matter Server handles the Matter connection.

My Shelly 1 Mini Gen3 relays sit behind wall switches and connect to Home Assistant over Wi-Fi only. They are not Thread devices and do not use the Nordic dongle. If Home Assistant stops, I can still operate the relays in the Shelly phone app while the network and Shelly service remain available; that is a separate control path, not a promise that Home Assistant automations keep running.

## :lucide-toggle-right: A fallback at the wall { #shelly }

The Shelly relays provide a fallback way to operate the connected lights without relying on Home Assistant. That matters for wall switches: the automation system adds coordination, but the Shelly app remains another way to reach the relays when Home Assistant is unavailable and connectivity is still working.

## :lucide-sun-moon: Lights and playback { #lights-and-playback }

One enabled automation watches the LG webOS media player entering `playing`. It checks that the sun is below the horizon and that an IKEA light group is bright enough, then requests a gradual dim to 10%. The brightness condition reads the raw brightness value, not a percentage. A retained trace stopped at that condition, so it shows a skipped action—not a broken automation. This is a conditional response to that media-player state, not a claim that CoreELEC over HDMI or Jellyfin triggers it, or that lights restore on pause.

A separate Aqara automation turns on a different IKEA Zigbee group when the motion sensor reports occupancy and illuminance is low. When occupancy clears, it requests a fade off without the same brightness check. Retained traces reached both action branches. In both cases, Home Assistant hands an event across protocols—from Matter/Thread sensing to Zigbee lighting—but an automation action is a request, not proof the bulb physically changed state.

This lighting rule doesn't change the media route: CoreELEC still reads the file over SMB. [Which streams changed?](playback.md#which-streams-changed)

**Next question:** A name can resolve without making the browser trust its certificate. [How does Jellyfin get HTTPS on my LAN?](network.md) · [System map](../guide/system.md#homelab-architecture)
