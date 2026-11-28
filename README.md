# DSO202 Assignment 4 — GitOps Delivery of the Task Tracker with Argo CD

## 1. Summary and submission details

The Task Tracker from Assignments 1–3 is now delivered entirely by Argo CD from one public Git repository: after a two-step bootstrap, every change to the cluster was a commit, and the whole environment was rebuilt from Git plus one backed-up key in 9 min 35 s.

| Item | Value |
| --- | --- |
| Module | DSO202 — Scaling, Orchestration, Monitoring & Observability |
| Assignment | 4 — GitOps Delivery of the Task Tracker with Argo CD (Unit IV) |
| Student | Namgyel Wangchuk (GitHub `NamgyelHuk708`) |
| Repository | [github.com/NamgyelHuk708/dso202-gitops.git](https://github.com/NamgyelHuk708/dso202-gitops.git) (public) |
| Tags | `v1.0.0` (c72c368), `v1.1.0` (cdb08cc), `v1.2.0` (ae71687) |
| Commit SHA of `main` at submission | *fill in with `git rev-parse HEAD` after the last push* |
| Pull requests | #1–#9, all squash-merged (Task 7 and its preparation) |
| Evidence | `docs/evidence.md` (command output per task) and `docs/screenshots/` (25 screenshots; 23 reproduced below as Figures 1–23, the two near-duplicates only in `docs/evidence.md`) |

**What the repository proves.**

- Argo CD v3.5.6 is installed from versioned, declarative Kustomize files.
- The Task Tracker runs in two environments: `dso202-dev` follows `main` with automated sync, prune and self-heal; `dso202-staging` is pinned to a Git tag and changes only on a manual sync.
- Database credentials are in Git only as SealedSecrets; no plaintext or base64 value appears anywhere in the history.
- A release was promoted through the gate, a faulty release was observed, diagnosed and recovered through `git revert`, and the fix was promoted without staging ever running the faulty backend.
- Four drills show continuous reconciliation, and the cluster was destroyed and rebuilt from the repository and the sealing key.

## 2. Environment, versions and architecture

Everything runs on one laptop (Pop!\_OS, Docker) in a single-node kind cluster, `dso202-gitops`; Argo CD polls the public GitHub repository every 60 s because GitHub cannot reach the laptop.

| Component | Version |
| --- | --- |
| Argo CD (server and `argocd` CLI) | v3.5.6 |
| Sealed Secrets Helm chart / controller | 2.20.0 / 0.40.0 |
| `kubeseal` CLI | v0.40.0 |
| kind node image | `kindest/node:v1.36.1`, pinned by digest |
| Task Tracker images | `sarojsanyasi/dso202-{frontend,backend,db}:1.0`; release 1.1: `namgyelhuk708/dso202-{frontend,backend}:1.1` (section 14) |

```
Laptop (Docker)
└── kind cluster "dso202-gitops" (one control-plane node)
    ├── namespace argocd          Argo CD, 7 Pods  ── polls every 60 s ──>  GitHub: NamgyelHuk708/dso202-gitops
    ├── namespace sealed-secrets  Sealed Secrets controller (holds the sealing key)
    ├── namespace dso202-dev      Task Tracker, follows main      (automated sync, prune, self-heal)
    └── namespace dso202-staging  Task Tracker, pinned to a tag   (manual sync)
```

| Property | dev | staging |
| --- | --- | --- |
| Application | `tasktracker-dev` | `tasktracker-staging` |
| Git revision | branch `main` | tag `v1.0.0` → `v1.1.0` → `v1.2.0` |
| Sync | automated, prune, self-heal | manual |
| Frontend access | NodePort 30080 → http://localhost:30080 | NodePort 30081, reached by port-forward on 8081 |
| Credentials | `platform/dev/tasktracker-credentials.sealed.yaml` | `platform/staging/tasktracker-credentials.sealed.yaml` |

Two AppProjects enforce least privilege. `platform` (applied by hand) owns the root, the Sealed Secrets controller and the per-environment platform objects, and is the only project that may target `argocd`. `dso202` (created by the root) may deploy only to `dso202-dev` and `dso202-staging`, no cluster-scoped kinds, and only the namespaced kinds the chart needs.

The root Application delivers everything else in sync waves: `dso202` project (wave −3), `sealed-secrets` (−2), `platform-dev` / `platform-staging` (−1), then `tasktracker-dev` / `tasktracker-staging` (0). A restored Lua health check for `Application` objects makes the root wait for each wave to be Healthy.

## 3. Repository layout and design rules

The repository follows the layout of brief section 7, with one concern per directory and one addition, `release-images/` (section 14).

| Path | Concern |
| --- | --- |
| `.gitignore` | First commit; keeps key material and plaintext Secrets out of Git |
| `cluster/` | kind cluster definition |
| `bootstrap/argocd/` | Argo CD install: namespace, pinned upstream manifest, `argocd-cm` and `argocd-rbac-cm` patches (Listings 2–5) |
| `bootstrap/root/` | `platform` AppProject and the root Application (Listings 6–7), applied by hand once |
| `argocd/` | `dso202` AppProject and every Application, delivered by the root |
| `platform/<env>/` | Namespace, ResourceQuota + LimitRange, Role/RoleBinding/ServiceAccount, sealed credentials |
| `charts/tasktracker/` | The Assignment 3 chart, adjusted to contract C1–C11; identical in both environments |
| `environments/<env>/values.yaml` | The only per-environment differences: image repository/tag, replicas, NodePort, `existingSecret`, extra env |
| `release-images/` | Dockerfiles of the self-built 1.1 images |
| `docs/` | `evidence.md` and `screenshots/` |

Design rules kept throughout:

- Environments differ only in values and revision; no template checks the environment name.
- Everything is pinned: Argo CD by release tag, the Sealed Secrets chart by version, images by exact tag, staging by Git tag. `latest`, `stable`, `master` and `HEAD` never appear as a version.
- Every Argo CD object is a file; after Task 3 nothing was created in the UI or with `argocd app create`.
- The repository URL is spelled identically everywhere: `https://github.com/NamgyelHuk708/dso202-gitops.git`.
- Every file starts with a comment header (path, assignment, descriptor, purpose).
- The history is 70+ small commits; Task 7 went through nine pull requests.

## 4. Build from an empty machine and clean-up

### Build from an empty machine

This is the exact sequence used in the Task 9 rebuild (`docs/evidence.md`,
Task 9). It took 9 min 35 s from `kind create cluster` to a working dev
frontend. It needs the tools in the pinned-versions table, `docker login`,
qemu binfmt for arm64 (the Task Tracker images are arm64-only), and the
sealing-key backup at `../dso202-keys/sealing-key.backup.yaml`, kept outside
this repository.

```bash
git clone https://github.com/NamgyelHuk708/dso202-gitops.git
cd dso202-gitops

# 1. Cluster: one node; host 127.0.0.1:30080 -> NodePort 30080 (dev frontend).
kind create cluster --name dso202-gitops --config cluster/kind-cluster.yaml

# 2. Workload images. A hand step outside GitOps: the images use
#    imagePullPolicy: Never, so every image the repo references is loaded into
#    the node (pull with --platform linux/arm64 first if it is not on the host).
for i in sarojsanyasi/dso202-db:1.0 \
         sarojsanyasi/dso202-backend:1.0 sarojsanyasi/dso202-frontend:1.0 \
         namgyelhuk708/dso202-backend:1.1 namgyelhuk708/dso202-frontend:1.1 \
         busybox:1.37; do
  kind load docker-image "$i" --name dso202-gitops
done

# 3. Sealing key, BEFORE the Sealed Secrets controller exists, so the
#    controller finds it at start-up and the committed SealedSecrets decrypt.
#    (If apply complains about resourceVersion/uid: strip resourceVersion, uid
#    and creationTimestamp into a temporary copy outside the repo, apply it,
#    delete the copy.)
kubectl create namespace sealed-secrets
kubectl apply -f ../dso202-keys/sealing-key.backup.yaml

# 4. Bootstrap layer: Argo CD (server-side apply: the ApplicationSet CRD is too
#    large for client-side apply), then the platform project and the root.
kubectl apply -k bootstrap/argocd --server-side --force-conflicts
kubectl wait --for=condition=Available deployment --all -n argocd --timeout=300s
kubectl rollout status statefulset/argocd-application-controller -n argocd --timeout=300s
kubectl apply -f bootstrap/root
# Nothing else is applied by hand. Watch the waves:
#   sealed-secrets (-2) -> platform-dev/-staging (-1) -> tasktracker-dev (0)
kubectl get applications -n argocd -w

# 5. Sign in. Port 8443, not the brief's 8080 (see section 14); the
#    admin password is new on every install.
kubectl port-forward svc/argocd-server -n argocd 8443:443 &
argocd login localhost:8443 --username admin --insecure \
  --password "$(argocd admin initial-password -n argocd | head -n1)"

# 6. Staging is manual by design: sync it once, then reach it on 8081.
argocd app sync tasktracker-staging
kubectl port-forward -n dso202-staging svc/tasktracker-frontend 8081:8080 &
#    (restart this port-forward after every staging sync that replaces the
#    frontend Pod)

# 7. Verify: dev http://localhost:30080, staging http://localhost:8081.
kubectl get applications -n argocd        # all six Synced and Healthy
kubectl get job -A                        # both smoke tests Complete

# 8. Take a fresh key backup from the new cluster.
(umask 077; kubectl get secret -n sealed-secrets \
   -l sealedsecrets.bitnami.com/sealed-secrets-key -o yaml \
   > ../dso202-keys/sealing-key.backup.yaml)
chmod 600 ../dso202-keys/sealing-key.backup.yaml
```

Not restored by these steps: the database contents, and the `reviewer`
password. The account and its RBAC come back from Git, but the password
must be set again with
`argocd account update-password --account reviewer`.

### Clean-up

```bash
# Stop the port-forwards started above.
pkill -f 'kubectl port-forward svc/argocd-server -n argocd 8443:443'
pkill -f 'kubectl port-forward -n dso202-staging svc/tasktracker-frontend 8081:8080'

# Delete the whole environment: cluster, Argo CD, both environments, all data.
# Take a key backup first if the cluster will ever be rebuilt (step 8 above).
kind delete cluster --name dso202-gitops

# Optional: remove the CLI contexts and the local images.
argocd context --delete localhost:8443
argocd context --delete reviewer
docker image rm namgyelhuk708/dso202-frontend:1.1 namgyelhuk708/dso202-backend:1.1
```

Do **not** delete the `root` Application (or any Application) to clean up
inside a running cluster: its finalizer cascades and deletes every child
Application and its workloads. Delete the cluster instead. The sealing-key
backup in `../dso202-keys/` is never deleted as part of clean-up.

## 5. Task 1 — Repository, chart contract and cluster

The Assignment 3 chart was ported to `charts/tasktracker` and changed until it met all eleven contract items; `helm lint` is clean for both environments.

| # | Requirement | Where it is satisfied |
| --- | --- | --- |
| C1 | Image repository and tag are values | `images.<tier>.repository` / `.tag`; the image helper uses `required`, and the schema rejects `latest`/`stable`/`master`/`HEAD` |
| C2 | Per-tier configuration from values | `backend.extraEnv` and `frontend.extraEnv` rendered as `env:` (used for the Task 7 fix-forward) |
| C3 | Chart never renders a Secret | `secret.yaml` removed; every `secretRef` uses `existingSecret: tasktracker-credentials` |
| C4 | Readiness probes on all tiers | `pg_isready` (db), `GET /api/status` (backend), `GET /` (frontend) |
| C5 | Sync waves db 0, backend 1, frontend 2 | `argocd.argoproj.io/sync-wave` on the three workload objects |
| C6 | `progressDeadlineSeconds: 120` | Both Deployments |
| C7 | Requests and limits on every container | `database/backend/frontend.resources` in values |
| C8 | No Namespace, Quota, LimitRange, Role, RoleBinding | `quota.yaml` and `rbac.yaml` removed; their Assignment 2 equivalents moved to `platform/<env>/` |
| C9 | No Ingress by default | Ingress template removed; the browser's `/api/` calls are proxied by a frontend nginx ConfigMap (the Assignment 1 fix) |
| C10 | Frontend NodePort as a value | 30080 in dev, 30081 in staging |
| C11 | `helm lint` and `helm template` succeed | Both environments, no errors |

Other Task 1 decisions:

- The chart was renamed from `task-tracker` to `tasktracker`, so release `tasktracker` renders `tasktracker-db`, `tasktracker-backend` and `tasktracker-frontend`.
- The Assignment 3 `helm test` Pod was removed: it targeted the ingress controller and would have rendered an extra `Pod` kind.
- The chart renders 2 ConfigMaps, 2 Deployments, 3 Services and 1 StatefulSet (plus the smoke-test Job from Task 5).
- Docker had about 3.9 GB of memory, so the single-node fallback cluster was used; host port 30080 maps to NodePort 30080.
- The Assignment 2 viewer Role no longer grants `get` on `secrets`, which would have exposed the database credentials (least privilege).

## 6. Task 2 — Install Argo CD declaratively

Argo CD v3.5.6 was installed from `bootstrap/argocd/` with server-side apply; all seven Pods are Running and the three CRDs exist.

- **Pinned install.** `kustomization.yaml` pulls the upstream `install.yaml` from the immutable `v3.5.6` tag, so an upgrade would be a reviewed one-line change.
- **Render check before applying.** 6 Deployments and 1 StatefulSet; images only from `ghcr.io/dexidp`, `public.ecr.aws/docker/library/redis` and `quay.io/argoproj/argocd:v3.5.6`, none from Docker Hub; all 50 namespaced objects in `argocd`.
- **Server-side apply.** `kubectl apply -k bootstrap/argocd --server-side --force-conflicts`, because the ApplicationSet CRD is larger than the 262 144-byte client-side annotation limit. The first wait timed out while images pulled (about 3 min each); the second passed.
- **Local settings live.** `timeout.reconciliation: 60s` with 10 s jitter, `accounts.reviewer: login`, the restored Application health check, and `policy.default: ""`.
- **Access.** `argocd version` shows client and server on v3.5.6. The UI is reached on https://localhost:8443 (port note in section 14).

![Argo CD UI after sign-in](docs/screenshots/task2-argocd-ui.png)

*Figure 1. Argo CD UI after sign-in as admin (v3.5.6, no applications yet).*

## 7. Task 3 — AppProjects and the root Application

The `platform` project and the root were the last Argo CD objects applied by hand; the root then created the `dso202` project from Git, which shows it is Synced and Healthy.

- **Whitelist = what the chart renders.** `dso202` permits ConfigMap, Service, Deployment, StatefulSet and Job (the smoke-test hook). ServiceAccount was dropped because the chart renders none, and the database PVC needs no entry because the StatefulSet controller creates it. ReplicaSet and Pod were added later, with a comment, in Task 6 (section 14).
- **No cluster-scoped kinds.** `clusterResourceWhitelist: []`; destinations are only `dso202-dev` and `dso202-staging`.
- **Order.** `argocd/` was pushed and visible on GitHub (7ce3b4b) before `kubectl apply -f bootstrap/root`.
- **Result.** AppProjects `default`, `platform` and `dso202` exist; `root` is Synced and Healthy; `dso202` appears in `argocd app get root` with tracking id `root:argoproj.io/AppProject:argocd/dso202`, so it was created by the root, not by hand.

![Root Application resource tree](docs/screenshots/task3-root-tree.png)

*Figure 2. Root Application resource tree: root → dso202 AppProject, Synced and Healthy.*

## 8. Task 4 — Sealed Secrets and the platform layer

The Sealed Secrets controller, both namespaces, their quotas and RBAC, and the database credentials are all delivered from Git; the credentials exist in Git only as SealedSecrets.

1. **Controller through Git.** `argocd/applications/sealed-secrets.yaml` installs chart 2.20.0 (controller 0.40.0) from the public Helm repository, with `fullnameOverride: sealed-secrets-controller` so `kubeseal` finds it without extra flags.
2. **Key backed up first.** The sealing key was exported to `../dso202-keys/sealing-key.backup.yaml` (mode 600, directory 700), outside the repository, before anything was sealed. Only `ls -l` was ever run on it.
3. **Sealing.** Each environment was sealed separately in strict scope with `kubectl create secret generic ... --dry-run=client -o yaml | kubeseal`, so no plaintext Secret touched the disk. A first attempt was discarded before commit because the `.env` inputs had mismatched passwords; they were regenerated so `DB_*` equals `POSTGRES_*` and dev differs from staging.
4. **Platform Applications.** `platform-dev` and `platform-staging` (wave −1, `SkipDryRunOnMissingResource=true`) deliver the namespace (`Prune=false`), ResourceQuota + LimitRange, Role/RoleBinding and the SealedSecret.
5. **Result.** All four Applications Synced and Healthy; in each namespace the SealedSecret reports SYNCED and the controller created `tasktracker-credentials` with four keys.
6. **No plaintext in Git.** Every credential value was searched across all 35 commits on all refs, as plain text and as base64; every search returned 0. Only key names and counts were recorded. The `.env` files were then deleted.

![Platform layer Healthy](docs/screenshots/task4-platform-healthy.png)

*Figure 3. Platform layer Healthy: sealed-secrets, platform-dev and platform-staging under the root.*

## 9. Task 5 — Deliver the workloads to dev and staging

Dev deployed itself in wave order and passed its smoke test; staging waited at the gate until it was synchronised by hand, and both environments serve the application.

- **Images.** db, backend and frontend 1.0 and `busybox:1.37` were side-loaded into the node (`imagePullPolicy: Never`, arm64 images).
- **Smoke test.** Listing 13 as a PostSync hook, with the backend URL built from the chart helper (`tasktracker-backend:8080`) instead of a hard-coded name.
- **Baseline tag.** `v1.0.0` (c72c368) was created and pushed after the chart, smoke test and staging values were on `main`, and before the Applications were added.
- **Ordering (sync waves).** In dev the Pods were created strictly in wave order:

| Pod | Created | Ready |
| --- | --- | --- |
| db (wave 0) | 22:49:54 | 22:50:20 |
| backend (wave 1) | 22:50:21 | 22:50:43 |
| frontend (wave 2) | 22:50:43 | 22:50:54 |
| smoke test (PostSync) | 22:50:55 | Succeeded 22:51:01 |

- **Root before and after the first staging sync.** Before: root Synced/Healthy, child `tasktracker-staging` Synced/Missing. After `argocd app sync tasktracker-staging` (Succeeded in 1 m 18 s): everything Healthy. The brief expected the unsynced child to make the root not Healthy; in Argo CD 3.5.6 it stayed Healthy, and this was recorded as observed.
- **CRUD in dev.** Create (HTTP 201), read after reload, update to done (200) and delete (204) at http://localhost:30080, each confirmed through `/api/tasks`.

![All Applications Synced and Healthy](docs/screenshots/task5-apps-list.png)

*Figure 4. All six Applications Synced and Healthy.*

![tasktracker-dev resource tree](docs/screenshots/task5-dev-tree.png)

*Figure 5. tasktracker-dev resource tree.*

![CRUD create](docs/screenshots/task5-crud-create.png)

*Figure 6. CRUD in dev — create a task.*

![CRUD update](docs/screenshots/task5-crud-update.png)

*Figure 7. CRUD in dev — update to done.*

![CRUD delete](docs/screenshots/task5-crud-delete.png)

*Figure 8. CRUD in dev — delete.*

![Staging after first sync](docs/screenshots/task5-staging-after-sync.png)

*Figure 9. tasktracker-staging after its first manual sync.*

## 10. Task 6 — Access control for Argo CD users

The `reviewer` account can read the `dso202` applications and nothing else; one committed RBAC line, re-applied with the bootstrap layer, added log access.

| Test (as `reviewer`, own CLI context) | Result |
| --- | --- |
| `argocd app list` | only `tasktracker-dev` and `tasktracker-staging` |
| `can-i get applications dso202/tasktracker-dev` | yes |
| `can-i sync applications dso202/tasktracker-dev` | no (the UI Sync button is refused) |
| `can-i get logs dso202/tasktracker-dev` | no, then **yes** after the logs rule |
| `proj get platform` | PermissionDenied |

- **Password.** Set non-interactively from an environment variable, never printed.
- **Logs rule.** `p, reviewer, logs, get, dso202/*, allow` was committed (67cdd30). After the push alone `can-i get logs` was still `no`; after `kubectl apply -k bootstrap/argocd --server-side --force-conflicts` it was `yes`. The ConfigMap belongs to the hand-applied bootstrap layer, not to the root (Q4, Q6).
- **Finding.** Even with log permission, nobody (admin included) could see Pods for the Task Tracker apps: Argo CD filters an Application's resource tree through the project whitelist, which had no ReplicaSet or Pod. Both were added with a comment (b25d078), as brief Task 3 step 1 permits; the tree grew from 9 to 15 objects and the reviewer could read backend logs.

![Reviewer sync denied](docs/screenshots/task6-reviewer-sync-denied.png)

*Figure 10. Reviewer session: Sync refused.*

![Reviewer reading Pod logs](docs/screenshots/task6-reviewer-logs.png)

*Figure 11. Reviewer session reading backend Pod logs after the logs rule.*

## 11. Task 7 — A release, a faulty release, and recovery

Frontend 1.1 was released to dev and promoted through the staging gate; backend 1.1 failed in dev, was diagnosed from its log, recovered with `git revert`, fixed forward through values, and promoted as `v1.2.0`. Staging never ran the faulty backend.

| PR | Change | Commit on `main` |
| --- | --- | --- |
| #1 | Build release 1.1 images (section 14) | c99df98 |
| #2 | Frontend → `namgyelhuk708/dso202-frontend:1.1` | cdb08cc (tag `v1.1.0`) |
| #3 | Staging `targetRevision` → `v1.1.0` | dbec60f |
| #4 | Part A evidence | — |
| #5 | Backend → `namgyelhuk708/dso202-backend:1.1` (**the bad commit**) | bbadb35 |
| #6 | `git revert bbadb35` | 6428311 |
| #7 | Fix forward: backend 1.1 + `CONFIG_LOADER_VERSION: "2"` in `backend.extraEnv` | ae71687 (tag `v1.2.0`) |
| #8 | Staging `targetRevision` → `v1.2.0` | 05b51fa |
| #9 | Part B evidence and Q5 | — |

**Part A — frontend release with promotion.**

- PR #2 merged at 14:46:10; dev rolled with no manual step (new Pod 14:46:27, old Pod gone 14:46:40, smoke test complete 14:46:46). Dev showed "Field Log v1.1"; staging still showed the old header because it read `v1.0.0`.
- PR #3 moved staging to `v1.1.0`. The root applied it by 14:48:18; staging became OutOfSync ("Auto sync is not enabled") and kept serving 1.0 until `argocd app sync tasktracker-staging` (Succeeded, 22 s, smoke test passed).

**Part B — faulty backend release and recovery.**

- **Observation (14:53:10–14:56:30, no intervention).** The new backend Pod crash-looped (CrashLoopBackOff, 5 restarts, never Ready) while the old 1.0 Pod kept Running. Dev stayed Synced; health went Progressing → Degraded at 14:55:26, 121 s after the rollout began (`ProgressDeadlineExceeded`, contract C6). The smoke test did not run. http://localhost:30080 answered HTTP 200 with `db: connected` on all 24 probes, served by the old Pod.
- **Diagnosis.** `kubectl describe pod` showed exit code 1 and no environment; the log line was:

```
[config] FATAL: backend 1.1 requires environment variable CONFIG_LOADER_VERSION=2 (got: '<unset>'); refusing to start
```

- **Rollback refused.** `argocd app rollback tasktracker-dev` returned `FailedPrecondition desc = rollback cannot be initiated when auto-sync is enabled`.
- **Recovery through Git.** PR #6 reverted bbadb35; dev was Healthy on backend 1.0 at 15:03:51. This took about 6 minutes because Argo CD let the retrying sync of the bad commit finish first.
- **Fix forward.** PR #7 set backend 1.1 again plus `CONFIG_LOADER_VERSION: "2"` as a value (contract C2): new Pod Ready with 0 restarts, smoke test passed.
- **Promotion.** Tag `v1.2.0` on ae71687, PR #8, manual sync (Succeeded, 32 s). Staging's history is `v1.0.0`, `v1.1.0`, `v1.2.0` only, with no entry for bbadb35 or its revert.

![Dev frontend 1.1](docs/screenshots/task7-dev-frontend-1.1.png)

*Figure 12. Dev serving frontend 1.1 ("Field Log v1.1").*

![Staging still 1.0](docs/screenshots/task7-staging-still-1.0.png)

*Figure 13. Staging still on 1.0 while dev runs 1.1.*

![Staging OutOfSync](docs/screenshots/task7-staging-outofsync.png)

*Figure 14. Staging OutOfSync after the promotion PR, waiting for a manual sync.*

![Staging OutOfSync still 1.0](docs/screenshots/task7-staging-outofsync-still-1.0.png)

*Figure 15. Staging still serving 1.0 while OutOfSync.*

![Dev Degraded](docs/screenshots/task7-dev-degraded.png)

*Figure 16. Dev Degraded during the faulty backend 1.1 release.*

![Dev Healthy after revert](docs/screenshots/task7-dev-healthy-after-revert.png)

*Figure 17. Dev Healthy again after the revert.*

## 12. Task 8 — Drift, pruning and project guardrails

All four predictions held: drift in dev was reverted, drift in staging was reported but left alone, a removed file was pruned, and the project refused a kind it does not permit. Each prediction was committed and pushed before its drill, so the commit time proves it came first.

| Drill | Prediction (commit, time) | Observation | Explained by |
| --- | --- | --- | --- |
| 1. Scale dev backend to 3 by hand | Self-heal sets it back to 1 within seconds (f57d18d, 15:10:23) | Reverted in under 1 s by an automated sync at 15:10:37; the extra Pods never started | `tasktracker-dev`: `automated.selfHeal: true` |
| 2. Scale staging backend to 3 by hand | Stays at 3; OutOfSync with diff `1` vs `3` until synced (bae1a59, 15:12:54) | Stayed at 3/3 for 93 s; OutOfSync; `argocd app diff` showed `replicas: 3` against `1`; restored by `argocd app sync` | `tasktracker-staging` has no `automated` block |
| 3. Add `prune-drill` ConfigMap, then `git rm` | Created after the push, deleted after the removal (c0d0936, 15:15:24) | Created 15:15:44; pruned 15:17:29, 92 s after the removal push, on normal polling | `platform-dev`: `automated.prune: true` |
| 4. ResourceQuota inside the chart | Sync refused as "not permitted in project dso202"; nothing created; staging untouched (91504a4, 15:18:03) | `resource :ResourceQuota is not permitted in project dso202`; whole sync refused, dev stayed Healthy; reverted by fcf7cc0, Synced at 15:19:32 | `dso202` whitelist; staging pinned to `v1.2.0` |

- **Namespace protection (explained, not tested).** `platform/<env>/namespace.yaml` carries `argocd.argoproj.io/sync-options: Prune=false`. If that file were deleted, `platform-dev` would still not delete the namespace and everything in it; removal would need a deliberate manual step.
- **Why staging ignored drill 4.** Staging reads the chart from tag `v1.2.0`, which has no `drill-quota.yaml`, and it has no automated sync, so a commit on `main` cannot reach it.
- In drill 3 the first half used a forced refresh (7 s instead of about a minute); the removal half ran on normal polling. Both are noted in the evidence.

![Drill 2 OutOfSync](docs/screenshots/task8-drill2-outofsync.png)

*Figure 18. Drill 2: staging OutOfSync after a manual scale, not reverted.*

![Drill 4 not permitted](docs/screenshots/task8-drill4-not-permitted.png)

*Figure 19. Drill 4: sync refused, ResourceQuota not permitted in project dso202.*

## 13. Task 9 — Rebuild from Git (and Task 10 bonus)

The cluster was deleted and rebuilt from the repository plus the one backed-up sealing key: 575 s (9 min 35 s) from `kind create cluster` to a working dev frontend, about 5 minutes of it Argo CD re-pulling its own images.

1. **Before.** Fresh key backup; baseline `HEAD` ccce6e2; all six Applications Healthy; staging at `v1.2.0`.
2. **Delete and recreate.** `kind delete cluster`, then `kind create cluster` from `cluster/kind-cluster.yaml` (started 15:49:53).
3. **Images.** All six workload images side-loaded by hand, recorded as a step outside GitOps (Q6b).
4. **Key restored before the controller existed.** It applied cleanly; the controller logged `registered private key secretname=sealed-secrets-keydkwpk` and generated no new key.
5. **Bootstrap only.** `kubectl apply -k bootstrap/argocd --server-side --force-conflicts`, wait, `kubectl apply -f bootstrap/root`. Nothing else was applied by hand.
6. **Wave order.** `sealed-secrets` Healthy 15:58:23 → `platform-dev` / `platform-staging` 15:58:26 (proving the restored key decrypted the committed SealedSecrets) → `tasktracker-dev` 15:59:27.
7. **Sign-in and staging.** New admin password; `argocd app sync tasktracker-staging`; staging still at `v1.2.0` (ae71687), as before the rebuild.
8. **Verified.** Both smoke tests passed; one task was created in each environment.
9. **After.** A fresh key backup from the rebuilt cluster (still the same single key).

Lost in the rebuild, as the brief expects: the database contents and the `reviewer` password (the account and its RBAC came back from Git; the password lived only in `argocd-secret`).

**Task 10 (bonus).** `tasktracker-dev` was converted to a two-source Application (8a1c060): the chart from `charts/tasktracker`, and the values through a second source with `ref: values`, referenced as `$values/environments/dev/values.yaml`. Both follow `main`, so the rendered manifests are unchanged. Separate sources are useful when the chart should be pinned to a release tag while environment values move on a branch, or when values live in a separate configuration repository with different reviewers.

![tasktracker-dev from two sources](docs/screenshots/task10-dev-two-sources.png)

*Figure 23. Task 10: tasktracker-dev Healthy and Synced to main "and (1) more" — two sources.*

![Apps Healthy after rebuild](docs/screenshots/task9-apps-healthy.png)

*Figure 20. All six Applications Synced and Healthy after the rebuild.*

![Dev working after rebuild](docs/screenshots/task9-dev-working.png)

*Figure 21. Dev working after the rebuild (new task created).*

![Staging working after rebuild](docs/screenshots/task9-staging-working.png)

*Figure 22. Staging working after the rebuild (new task created).*

## 14. Deviations from the brief

Five points differ from the brief as written; each is recorded in the repository with its reason.

| Deviation | Reason | Where documented |
| --- | --- | --- |
| Release 1.1 images built by the student (`namgyelhuk708/dso202-frontend:1.1`, `namgyelhuk708/dso202-backend:1.1`) | The tutor-issued 1.1 tags were not on Docker Hub ("manifest unknown"; only `1.0` listed). Both were built on the tutor's 1.0 images pinned by digest: the frontend changes only its header; the backend adds an entrypoint check that refuses to start unless `CONFIG_LOADER_VERSION=2`, matching the release note ("configuration loading"). The app code is unchanged, and the failure was designed, not discovered. | README "Release images"; `release-images/`; evidence "Task 7 preparation"; PR #1 |
| Argo CD port-forward on 8443 instead of 8080 | Host port 8080 is held by a Jenkins service on this machine. Only the local port changes. | README "Local port note" |
| ReplicaSet and Pod added to the `dso202` whitelist | Argo CD filters the resource tree and Pod logs through the project whitelist; without them no Pod or log was visible. Brief Task 3 step 1 allows extra namespaced kinds with a comment. Trade-off: a commit could now create a bare Pod in the two workload namespaces. | `argocd/projects/dso202.yaml`; evidence 6.5 |
| Single-node kind cluster | Docker had about 3.9 GB of memory; brief section 3.3 permits the single-node fallback. | `cluster/kind-cluster.yaml` header |
| Root stayed Healthy before the first staging sync | The brief expected a never-synced child to keep the root from being Healthy; in Argo CD 3.5.6 it did not. Recorded as observed. | Evidence 5.7; Q3 |

## 15. Written answers Q1–Q6

### Q1 — Why `platform` is applied by hand and `dso202` by the root; the risk of `dso202` targeting `argocd`

**Platform by hand.** The root Application declares `project: platform`, and Argo CD does not accept an Application whose project does not exist yet. The root cannot create the project it needs before it can run, so `platform` and the root are the only objects applied with `kubectl apply -f bootstrap/root`. There is also a security reason: `platform` is administrator-level (it may target `argocd` and any cluster-scoped kind), so it should not change just because a file under `argocd/` is merged.

**`dso202` by the root.** `dso202` is an ordinary, restricted project, so it is a file in Git like every other Argo CD object. Because the root delivers it, a change to its limits is a reviewed commit, it appears in the root's resource list (tracking id `root:argoproj.io/AppProject:argocd/dso202`), and the root's self-heal reverts any edit made in the cluster. Wave −3 makes it exist before any Application that refers to it.

**Risk.** The `argocd` namespace holds `argocd-cm`, `argocd-rbac-cm`, `argocd-secret`, every Application and AppProject, and Deployments whose ServiceAccounts hold cluster-wide rights. If `dso202` could deploy there, a chart commit could render a ConfigMap named `argocd-rbac-cm` with `g, reviewer, role:admin`, or replace `argocd-server`, and so take control of Argo CD and the cluster. A workload project with that destination is effectively administrator; only `platform` may target `argocd`.

### Q2 — What strict scope prevents, and losing the sealing key

**Strict scope** binds the Secret's name and namespace into the encryption. `platform/dev/tasktracker-credentials.sealed.yaml` decrypts only as `tasktracker-credentials` in `dso202-dev`. Copying it into `dso202-staging`, or renaming it, gives `no key could decrypt secret` instead of the dev password. Because the repository is public, this also stops someone who can create SealedSecrets in a namespace where they can read Secrets from copying the ciphertext there and reading the result. That is why each environment was sealed separately.

**If the key is lost.** It is the one piece of state not in Git and not regenerable. Every SealedSecret in Git becomes permanently unreadable; nothing leaks, but the ability to decrypt is gone. A running cluster keeps its Secrets, but after a rebuild a new controller makes a new key: the platform apps go Degraded with `no key could decrypt secret`, `tasktracker-credentials` is never created, and the database and backend cannot start. To recover: take the values from the password manager (or choose new ones, changing the database user's password if a data volume survives), re-seal both environments against the new certificate, commit and push, and back up the new key at once. Prevention: back up before sealing, after every 30-day key renewal and after every rebuild, and restore the key before the controller starts.

### Q3 — Synced versus Healthy

*Sync status* compares Git with the cluster: is every rendered object present with the same spec? *Health* describes the running objects: is the rollout complete, are Pods ready, did the hook succeed? They are independent.

During the first dev sync (evidence 5.4):

```
22:50:43  tasktracker-dev   Synced   Progressing
22:50:43  root              Synced   Progressing
22:50:55  tasktracker-dev   Synced   Healthy
```

At 22:50:43 the last wave (the frontend Deployment) had been applied, so everything matched Git (`Synced`), but the frontend Pod became ready only at 22:50:54, so health was `Progressing`; the restored Application health check passed the same state up to `root`. A lasting case is Task 7's faulty backend: the Deployment matched Git (`Synced`) but the new Pod never became ready, and after `progressDeadlineSeconds: 120` the Application was `Synced` + `Degraded`.

### Q4 — Argo CD RBAC versus Kubernetes RBAC, and SSO

**Argo CD RBAC** controls what users of Argo CD's API, UI and CLI may do: subjects are Argo CD accounts or SSO groups, objects are Argo CD resources (`applications`, `projects`, `logs`, ...) scoped like `dso202/*`, actions are `get`, `sync`, `delete` and so on. It is enforced by `argocd-server` and configured in `argocd-cm` (accounts) and `argocd-rbac-cm` (`policy.default`, `policy.csv`), both in the hand-applied bootstrap layer, which is why the logs rule needed a re-apply.

**Kubernetes RBAC** (Assignment 2) controls what identities of the Kubernetes API (users, groups, ServiceAccounts) may do to API objects, enforced by `kube-apiserver` and configured with Role/ClusterRole and their bindings; here `platform/<env>/rbac.yaml`. The two are separate: `reviewer` has no Kubernetes identity, and when admin syncs, the change is made by the `argocd-application-controller` ServiceAccount, so Argo CD RBAC is what stands between an Argo CD user and those rights. The AppProject is a third layer, limiting what an Application may deploy and, as Task 6 showed, what Argo CD displays.

**With SSO** the identity provider authenticates users and supplies groups; `policy.csv` grants rights to roles and binds IdP groups to them, for example `p, role:dso202-reviewer, applications, get, dso202/*, allow` and `g, <org>:dso202-reviewers, role:dso202-reviewer`, with `scopes: '[groups]'` and `policy.default: ""` kept. The local `reviewer` account would be removed, and access would change through group membership.

### Q5 — Why rollback is refused, the GitOps equivalent, and why revert

`argocd app rollback tasktracker-dev` was refused with `rollback cannot be initiated when auto-sync is enabled`. A rollback re-deploys an older revision, but Git would still say `main` = bbadb35; with automated sync Argo CD would immediately re-sync the faulty commit, so the rollback would fight the source of truth. The GitOps equivalent is a commit that restores the previous desired state: `git revert bbadb35`, reviewed and merged as PR #6, which Argo CD deployed like any other change; the real fix then went forward as PR #7 and was promoted as `v1.2.0`.

`git revert` is preferred to deleting the commit because the history stays complete and true (release, revert and fix in order, principle 2); nothing that refers to the history breaks (deleting needs a force-push to shared `main`, which rewrites later commits and invalidates the SHAs in Argo CD history, PRs, tags and evidence); the revert is itself reviewed; it is reversible; and deleting would not undo the deployment anyway, since the cluster follows the new tip of `main`. One lesson from this task: recovery took about 6 minutes because the retrying sync of the bad commit had to finish first.

### Q6 — One repository, and what is not under GitOps

**(a) Advantages of one repository here.** (1) One commit and one tag describe a complete, consistent release: `v1.2.0` pins the chart and the staging values together, and each Task 7 change was one PR. (2) One place to secure, review and rebuild from: one `sourceRepos` entry, one history, and Task 9 rebuilt everything from a single clone.

**Disadvantages.** (1) Unrelated commits (documentation, evidence, drill predictions) are new revisions every Application following `main` must fetch and compare, and tags carry whatever docs were on `main`. (2) Write access cannot be split: anyone who can merge a chart change can also change the staging Application, the project whitelist or the platform layer, so the gate rests only on PR review.

**(b) Not under GitOps control after the rebuild.**

| Item | Here | Usual production practice |
| --- | --- | --- |
| Bootstrap layer (Argo CD and its ConfigMap patches) | Applied by hand; changes need a re-apply | Self-managed Argo CD after a one-off install by the provisioning pipeline |
| Root Application and `platform` project | Applied by hand | Created by cluster-provisioning automation or from a management cluster |
| Sealing key | Backed up and restored by hand | Stored encrypted in a vault and restored by automation, or replaced by External Secrets / SOPS with a cloud KMS |
| Database contents | Lost | Scheduled backups with point-in-time recovery, restored by a tested procedure |
| Images in the node | `kind load` by hand (`imagePullPolicy: Never`) | Pulled from a registry or pull-through mirror by the cluster |
| Argo CD passwords | Read or set by hand | Local accounts disabled; SSO with group-based RBAC |
| The cluster and access to it | kind and port-forwards by hand | Clusters as code (Terraform, Cluster API); UIs behind an ingress with TLS |

## 16. GitOps principles, reflection and AI-use statement

Each of the four OpenGitOps principles is demonstrated by evidence from the running system, not only claimed.

| Principle | Evidence |
| --- | --- |
| 1. Declarative | Every object after bootstrap is a file: projects, Applications, platform objects, chart and values (Tasks 3–5). Task 9 rebuilt everything from these files plus the key. |
| 2. Versioned and immutable | Argo CD, chart and image versions pinned; staging follows tags `v1.0.0` → `v1.1.0` → `v1.2.0`; each release is a commit; recovery was `git revert` (Task 7). |
| 3. Pulled automatically | Argo CD polls GitHub every 60 s; after bootstrap no person or pipeline pushed into the cluster (Tasks 5, 7). |
| 4. Continuously reconciled | Manual drift in dev reverted in under 1 s; drift in staging reported as OutOfSync; a removed file pruned; a forbidden kind refused (Task 8). |

**Reflection.**

- The rolling update and the readiness probe were what kept the application available during the faulty release: the old backend Pod served every request while the new one crash-looped.
- Automated sync with retry slowed recovery: the revert waited about 6 minutes for the failing sync to finish. In production, a shorter retry limit or an explicit sync termination would shorten this.
- The project whitelist controls not only what Argo CD may deploy but also what it shows; being exact about kinds hid Pods and logs until ReplicaSet and Pod were added.
- The pieces outside GitOps (bootstrap layer, sealing key, side-loaded images, passwords, database contents) are exactly what the rebuild had to handle by hand, which is why a production team automates or externalises each of them (Q6b).

**AI-use statement.** An AI coding assistant (Claude Code) was used under my direction to run commands, write files, take screenshots and draft the written answers and Task 8 predictions from the repository's evidence. I reviewed, corrected and take responsibility for all submitted work.