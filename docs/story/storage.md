---
description: Find each local volume request and work out what a Nextcloud, Tandoor or Immich restore needs beyond Git.
---

# 🗄️ Where did my files go?

Say I upload a photo to Nextcloud, replace the machine, then let Argo CD recreate every object in Git. I get a login screen. Where's the photo?

This is a thought experiment. I don't have to lose the photo to find the hole in that recovery plan.

In October 2024 [PR #25](https://github.com/chaitanya2692/my-homelab/pull/25) added Nextcloud. In February 2025 [PR #27](https://github.com/chaitanya2692/my-homelab/pull/27) gave the media services a common view of `/data`. That's a great way for two programs to find the same file. It's a terrible way to get a second copy of it.

## :lucide-hard-drive: Where a claim lands { #where-a-claim-lands }

A persistent volume claim (PVC) asks for storage. The provisioner creates a persistent volume (PV) to satisfy it. In this lab the [provisioner map](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/local-path-provisioner/configmap.yaml) names the node `ubuntu`. The four [StorageClasses](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/local-path-provisioner/storageclass.yaml) are explicitly non-default. Each selects one parent directory on that node.

```mermaid
flowchart TD
  N["Nextcloud"] --> A["App files"]
  J["Cron"] --> A
  A --> F["nextcloud/app"]
  N --> P["PostgreSQL"]
  P --> D["CNPG volume"]
  N --> R["Redis"]
  R --> C["Redis claim"]
```

The application and its background job share one tree. Database writes go to PostgreSQL on another volume; Redis has its own claim. All three can still depend on the same physical disk.

| Class | Parent directory |
| --- | --- |
| `local-path-htpc` | `/opt/cluster/htpc` |
| `local-path-infra` | `/opt/cluster/infra` |
| `local-path-monitoring` | `/opt/cluster/monitoring` |
| `local-path-utils` | `/opt/cluster/utils` |

`WaitForFirstConsumer` delays binding until the scheduler can pick a node for a consumer. The resulting volume's node affinity constrains where future consumers can run. `ReadWriteOnce` means read-write from **one node**, not one pod. That's how the movie services can share a claim. `Retain` leaves the volume behind when the claim is released. It doesn't bind a new claim with the same name to those bytes, replicate them or protect them against disk loss.

**Pending PVC?** I start with the consumer, not a delete button.

```sh
kubectl -n htpc get pvc htpc-pvc
kubectl -n htpc describe pvc htpc-pvc
kubectl -n htpc get pods -o wide
kubectl -n htpc get events --sort-by=.metadata.creationTimestamp
```

1. Check `Used By` and the claim events. Waiting for the first consumer with no pod yet can be normal.
2. If a consumer exists but can't be placed, inspect its scheduling events. Resource requests, taints or node affinity can stop node selection before the provisioner has work to do.
3. If a node was selected and the events say `ProvisioningFailed`, compare that node to the map, the class's `nodePath` to the mounted disk and the helper pod's ability to create a directory. Check disk space and permissions on the host. A `500Gi` request isn't a reading of free bytes or a filesystem quota.

## :lucide-database: Storage inventory { #storage-inventory }

These are requests in Git, not measurements of attached volumes. The namespace determines which table entry to look up; the explicit `storageClassName` determines placement.

**Shared services.** Each row links to its claim manifest and uses `local-path-` followed by the namespace.

| Namespace | Claim | Request | Consumer |
| --- | --- | ---: | --- |
| [htpc](https://github.com/chaitanya2692/my-homelab/blob/main/base/htpc/persistent-volume-claim.yaml) | `htpc-pvc` | 500Gi | Media, downloads and application configuration |
| [infra](https://github.com/chaitanya2692/my-homelab/blob/main/base/infra/persistent-volume-claim.yaml) | `traefik-data-pvc` | 1Gi | Traefik persistence, not the wildcard TLS Secret |
| [monitoring](https://github.com/chaitanya2692/my-homelab/blob/main/base/monitoring/persistent-volume-claim.yaml) | `grafana-data-pvc` | 5Gi | Grafana data, not Prometheus samples |

**[Personal cloud claims](https://github.com/chaitanya2692/my-homelab/blob/main/base/utils/persistent-volume-claim.yaml)** in `utils`, all on `local-path-utils`:

| Claim | Request | Consumer |
| --- | ---: | --- |
| `immich-library-pvc` | 20Gi | Immich photos and videos |
| `immich-valkey-pvc` | 5Gi | Valkey persistence |
| `immich-server-cache-pvc` | 5Gi | Immich server cache at `/cache` |
| `immich-ml-cache-pvc` | 10Gi | Machine-learning model cache |
| `nextcloud-pvc` | 31Gi | Nextcloud application tree shared with cron |
| `nextcloud-redis-pvc` | 1Gi | Nextcloud Redis data |
| `tandoor-data-pvc` | 20Gi | Tandoor media and static assets |

**Generated claims.** Looking for individual PVC files would miss these four requests. The names below identify the source workloads, not the generated PVC names.

| Source | Class | Request |
| --- | --- | ---: |
| [Prometheus claim template](https://github.com/chaitanya2692/my-homelab/blob/main/base/monitoring/values-kube-prometheus-stack.yaml) | `local-path-monitoring` | 10Gi |
| [nextcloud-db](https://github.com/chaitanya2692/my-homelab/blob/main/base/utils/nextcloud/postgres-cluster.yaml) | `local-path-utils` | 10Gi |
| [tandoor-db](https://github.com/chaitanya2692/my-homelab/blob/main/base/utils/tandoor/postgres-cluster.yaml) | `local-path-utils` | 5Gi |
| [immich](https://github.com/chaitanya2692/my-homelab/blob/main/base/utils/immich/postgres-cluster.yaml) | `local-path-utils` | 20Gi |

## :lucide-history: What a restore needs { #what-a-restore-needs }

In April 2025 [PR #35](https://github.com/chaitanya2692/my-homelab/pull/35) moved Nextcloud and Tandoor to CloudNativePG (CNPG) and removed the old Nextcloud backup job. So I wouldn't go hunting for a database dump in the 31Gi Nextcloud claim just because a comment mentions backups.

**Nextcloud.** The [application](https://github.com/chaitanya2692/my-homelab/blob/main/base/utils/nextcloud/nextcloud-deployment.yaml) and [five-minute CronJob](https://github.com/chaitanya2692/my-homelab/blob/main/base/utils/nextcloud/nextcloud-cronjob.yaml) mount `nextcloud/app` at `/var/www/html`. The job runs `cron.php`, not a database backup. The app waits for `redis:6379` and `nextcloud-db-rw:5432`. [Redis](https://github.com/chaitanya2692/my-homelab/blob/main/base/utils/nextcloud/redis-deployment.yaml) has its own state. The file tree, application configuration and PostgreSQL metadata about that photo need to agree.

**Tandoor.** The [recipes Deployment](https://github.com/chaitanya2692/my-homelab/blob/main/base/utils/tandoor/deployment.yaml) mounts `media` and `static` under `/opt/recipes/mediafiles` and `/opt/recipes/staticfiles`. Nginx serves the same subpaths read-only at `/media` and `/static`. Restoring `tandoor-db` can give me a recipe with a reference to a picture. To see the picture I need the uploaded media too. Static assets can be rebuilt with the matching application version.

**Immich.** The [chart values](https://github.com/chaitanya2692/my-homelab/blob/main/base/utils/immich/values.yaml) reference the library, Valkey data, server cache and machine-learning cache separately. The application connects to `immich-rw`. Its PostgreSQL image includes VectorChord, preloads `vchord.so` and initializes `vchord` and `earthdistance`. Restore into a compatible database environment. I can fetch a model again; I can't regenerate my original photo from an embedding.

[Homepage](https://github.com/chaitanya2692/my-homelab/blob/main/base/utils/homepage/rbac.yaml) can show me the applications again through cluster-wide `get` and `list` permissions on selected resources, including pods, routes and resource metrics. It isn't Grafana, and a working tile doesn't verify a single recovered file.

!!! warning "A schedule is not a backup"
    The [CNPG operator](https://github.com/chaitanya2692/my-homelab/blob/main/base/utils/cnpg/values.yaml) is scoped to `utils`. Each cluster requests one instance. All three declare `backup.volumeSnapshot.className: local-path-utils` and separately `retentionPolicy: 30d`. A StorageClass isn't a VolumeSnapshotClass, and the retention field doesn't prove snapshots survive 30 days.

[Immich's ScheduledBackup](https://github.com/chaitanya2692/my-homelab/blob/main/base/utils/immich/backup.yaml) specifies `11 12 3 * * *` (seconds first: daily at 03:12:11). It doesn't explicitly select a snapshot method. Check what actually ran:

```sh
kubectl -n utils get scheduledbackups.postgresql.cnpg.io
kubectl -n utils get backups.postgresql.cnpg.io
kubectl get volumesnapshotclasses.snapshot.storage.k8s.io
kubectl -n utils get volumesnapshots.snapshot.storage.k8s.io
```

Check the backup's method, destination, completion time and status. For snapshots, verify the API exists, the driver supports the volume and a ready snapshot exists. For an object store, verify the archive and recovery data are accessible independently of this node.

My test for the original photo is simple:

1. Pick a consistent recovery point for files, configuration and database. Recover the keys needed to read the data, not just new credentials for a blank installation.
2. On an isolated target, keep application writes and scheduled jobs stopped while restoring the tree, permissions and matching database. Reconnect services and verify the application version before resuming jobs.
3. Rebuild disposable caches. Check pending work, locks and queues separately before discarding Redis or Valkey state. Sign in, open the photo, download it and compare it with a known copy. Check its sharing metadata too.

**Next question:** a `500Gi` library tells me nothing about what belongs in RAM. [How much memory does a movie need?](limits.md) · [Storage and operations shortcuts](../guide/operations.md)
