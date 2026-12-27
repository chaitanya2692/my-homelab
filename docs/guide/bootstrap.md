---
description: Check the host, storage, and GitOps prerequisites before a first cluster install.
---

# 🚀 First install

!!! warning "Fresh cluster only"
    If `homelab-apps` exists, use the [existing installation procedure](../story/rebuild.md#changing-a-running-cluster). Kickstart prints the initial admin password and hands control to an ApplicationSet with automated pruning. Keep output private and review the tracked revision before handoff.

## :lucide-server: Check the host before bootstrap { #check-the-host-before-bootstrap }

Match the node name, disks, devices, DNS and LAN pool to your host. Review [bootstrap.sh](https://github.com/chaitanya2692/my-homelab/blob/main/scripts/bootstrap.sh) before it changes the machine. [Run through preflight](../story/rebuild.md#before-the-first-install).

## :lucide-boxes: Bootstrap a new cluster { #bootstrap-a-new-cluster }

- **Ready to install?** Confirm the context and fork. [Follow the handoff](../story/rebuild.md#the-first-handoff) in [kickstart.sh](https://github.com/chaitanya2692/my-homelab/blob/main/scripts/kickstart.sh).
- **Missing decryption key?** Check controller identity before [resealing for the new cluster](../story/rebuild.md#sealing-for-another-cluster).

## :lucide-shield-check: Continue carefully { #continue-carefully }

Compare the [storage inventory](../story/storage.md#storage-inventory) with the volumes you can recover. [Check files, databases and keys](../story/storage.md#what-a-restore-needs) separately.
