<!--
=============================================================================
File        : README.md
Assignment  : DSO202 Assignment 4
Purpose     : Entry point of the repository: what it is, the pinned versions,
              how to build and clean up the environment, how credentials are
              handled, and the written answers Q1-Q6 (brief section 11).
=============================================================================
-->
# dso202-gitops

GitOps delivery of the DSO202 Task Tracker (frontend, backend, PostgreSQL) to
two environments, `dso202-dev` and `dso202-staging`, on a local kind cluster.
Argo CD runs inside the cluster, reads this repository, and makes the cluster
match it. After the bootstrap step, nothing is applied to the cluster by hand.

Repository: https://github.com/NamgyelHuk708/dso202-gitops.git

## Pinned versions

| Component | Version |
|---|---|
| Argo CD (server and `argocd` CLI) | v3.5.6 |
| Sealed Secrets Helm chart | 2.20.0 |
| Sealed Secrets controller | 0.40.0 |
| `kubeseal` CLI | v0.40.0 |
| kind node image | `kindest/node:v1.36.1` (pinned by digest in `cluster/kind-cluster.yaml`) |
| Task Tracker images | `sarojsanyasi/dso202-{frontend,backend,db}:1.0`; release `1.1`: `namgyelhuk708/dso202-{frontend,backend}:1.1` (see [Release images](#release-images)) |

## Layout

| Path | Concern |
|---|---|
| `cluster/` | kind cluster definition |
| `bootstrap/` | applied by hand once per cluster: Argo CD itself, the platform project, the root Application |
| `argocd/` | AppProjects and Applications, delivered by the root Application |
| `platform/<env>/` | namespace, quota, limits, RBAC and sealed credentials per environment |
| `charts/tasktracker/` | the Task Tracker Helm chart, identical in every environment |
| `environments/<env>/values.yaml` | the only per-environment differences |
| `release-images/` | Dockerfiles of the self-built 1.1 release images (see Release images) |
| `docs/evidence.md` | command output for every task |

## Local port note

The Argo CD UI and API are reached with `kubectl port-forward svc/argocd-server -n argocd 8443:443` (https://localhost:8443) instead of the brief's 8080, because host port 8080 is taken by a Jenkins service on this machine.

## Release images

The tutor-issued 1.1 tags (`sarojsanyasi/dso202-frontend:1.1`,
`sarojsanyasi/dso202-backend:1.1`) were not available: Docker Hub lists only
`1.0` for all three repositories (`docs/evidence.md`, Task 5, section 5.0).
So I built the 1.1 release images myself, on top of the tutor's 1.0 images,
and published them as **`namgyelhuk708/dso202-frontend:1.1`** and
**`namgyelhuk708/dso202-backend:1.1`** (linux/arm64, like 1.0). The database
stays at `sarojsanyasi/dso202-db:1.0`.

| Image | Built from | Change from 1.0 | Dockerfile |
|---|---|---|---|
| `namgyelhuk708/dso202-frontend:1.1` | `sarojsanyasi/dso202-frontend:1.0` (pinned by digest) | The page header reads `Field Log v1.1`, so a browser shows which release runs. Nothing else. | `release-images/frontend-1.1/` |
| `namgyelhuk708/dso202-backend:1.1` | `sarojsanyasi/dso202-backend:1.0` (pinned by digest) | Release note: *"internal refactoring of configuration loading; API unchanged"*. An entrypoint wrapper refuses to start unless `CONFIG_LOADER_VERSION=2`, logging one line that names the variable and value; otherwise it runs the 1.0 command unchanged. The application code is not modified. | `release-images/backend-1.1/` |

The backend failure is **designed** to match the release note: deployed
without the new setting, backend 1.1 exits at start-up. In Task 7 that
failure is observed, diagnosed from the log line, reverted through Git, and
fixed forward by supplying `CONFIG_LOADER_VERSION=2` as a value
(`backend.extraEnv`, contract C2). Because the images live in a different
repository, a 1.1 release changes **both** `images.<tier>.repository` and
`images.<tier>.tag` in `environments/<env>/values.yaml`. Build, push and test
output: `docs/evidence.md`, "Task 7 preparation".

## Build from an empty machine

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

# 5. Sign in. Port 8443, not the brief's 8080 (see "Local port note"); the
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

## Clean-up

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

## How credentials are handled

- The chart never renders a Secret (contract C3). Every Pod reads the Secret
  `tasktracker-credentials`, named by `existingSecret` in
  `environments/<env>/values.yaml`.
- That Secret is created in the cluster by the Sealed Secrets controller from
  `platform/<env>/tasktracker-credentials.sealed.yaml`, which is encrypted
  with the controller's public key and safe to commit. Each environment is
  sealed separately, in strict scope, and dev and staging use different
  passwords.
- Plaintext exists only briefly, in `secrets-plain/<env>.env` (git-ignored,
  mode 600). It is turned into a SealedSecret by
  `kubectl create secret ... --dry-run=client -o yaml | kubeseal`, so no
  plaintext Secret is written to disk. The `.env` files are deleted after
  sealing, and the values are kept in a password manager.
- The controller's private key is backed up outside the repository, in
  `../dso202-keys/sealing-key.backup.yaml` (mode 600). It is never
  committed (`.gitignore` also matches `*sealing-key*` and `*.backup.yaml`)
  and must be backed up again after every key renewal (every 30 days) and
  after a rebuild.
- Proof that no credential reached Git: `docs/evidence.md`, section 4.6. Every
  value was searched for, as plain text and as base64, across all history,
  with zero matches.

## Written answers

> Answers marked `<!-- DRAFT: student to review -->` were drafted with an AI
> coding assistant from this repository's evidence, and are reviewed and
> corrected by the student before submission.

### Q1 — Platform project by hand, dso202 by the root (Task 3)

<!-- DRAFT: student to review -->

**Why the platform project is applied by hand.** The root Application
declares `project: platform` (`bootstrap/root/root-app.yaml`), and Argo CD
does not accept an Application whose project does not exist yet. The root
cannot create the project it needs before it can run, so `platform` and the
root are the only two objects applied with `kubectl apply -f bootstrap/root`
(evidence 3.3). Keeping `platform` out of `argocd/` also has a security
reason. It is administrator-level: its destinations include `argocd` and
`clusterResourceWhitelist` is `*/*`. Whoever can change it can give
themselves those rights, so it should not change just because a file under
`argocd/` is merged.

**Why dso202 is created by the root.** `dso202` is an ordinary, restricted
project, so it is a file in Git like every other Argo CD object
(`argocd/projects/dso202.yaml`). Because the root delivers it, a change to
its limits is a reviewed commit, it appears in the root's resource list, and
the root's `selfHeal: true` reverts any edit made in the cluster. Evidence 3.4
shows this: `dso202` is a row in `argocd app get root` and carries the
tracking id `root:argoproj.io/AppProject:argocd/dso202`. Its sync wave `-3`
makes it exist before any Application that refers to it.

**Risk if dso202 could deploy into `argocd`.** The `argocd` namespace holds
the objects that control Argo CD itself: `argocd-cm`, `argocd-rbac-cm`,
`argocd-secret` (admin password hash and token signing key), every
Application and AppProject, and the Deployments whose ServiceAccounts are
bound to ClusterRoles. Even with the current whitelist, a chart change could
then:

- render a ConfigMap named `argocd-rbac-cm` with `g, reviewer, role:admin`,
  making the read-only reviewer an administrator; or
- render a Deployment that replaces `argocd-server` or runs under the
  `argocd-application-controller` ServiceAccount, and with it act on the whole
  cluster.

This is why the upstream documentation treats such a project as having
administrator rights. A workload commit would escape its project and gain
control of the cluster. In this repo `dso202` is limited to `dso202-dev` and
`dso202-staging` with no cluster-scoped kinds (`argocd proj get dso202`,
evidence 3.4), and only `platform` may target `argocd`.

### Q2 — Strict scope and loss of the sealing key (Task 4)

<!-- DRAFT: student to review -->

**What strict scope prevents.** In strict scope, the Secret's name and
namespace are bound into the encryption. The controller decrypts
`platform/dev/tasktracker-credentials.sealed.yaml` only as a Secret named
`tasktracker-credentials` in `dso202-dev`. This stops the ciphertext being
reused somewhere it was not meant for:

- Copying the dev file into `dso202-staging`, or renaming it, does not give
  staging the dev password. The controller reports `no key could decrypt
  secret` instead.
- Someone who may create SealedSecrets in a namespace where they can also read
  Secrets cannot copy this public ciphertext from GitHub into that namespace
  and read the result. The repository is public, so anyone can copy the
  ciphertext; strict scope means only its intended name and namespace can
  decrypt it.

That is why the two environments were sealed separately (evidence 4.3): each
file carries its own namespace, and each environment ends up with its own
Secret (evidence 4.5: 24-byte passwords in dev, 23-byte in staging).

**If the sealing key is lost.** The private key exists only in the cluster
(`secret/sealed-secrets-keydkwpk` in `sealed-secrets`) and in the backup
(evidence 4.2). It is the one piece of state that is not in Git and cannot be
regenerated.

- *What is lost:* every SealedSecret in Git becomes unreadable for good. The
  ciphertext stays in the repository, but no controller can decrypt it. A
  running cluster keeps the Secrets it already created. After a rebuild
  (Task 9), however, a new controller makes a new key: `platform-dev` and
  `platform-staging` go Degraded with `no key could decrypt secret`,
  `tasktracker-credentials` is never created, and the database and backend
  Pods cannot start because the Secret they reference does not exist.
  Nothing has leaked, because a lost key is not a stolen key; only the
  ability to decrypt is gone.
- *What must be done:*
  1. Take the plaintext values from the password manager (the `.env` files
     were deleted), or choose new ones. A Postgres data volume that survives
     keeps the password it was initialised with, so new values also mean
     changing the database user's password or re-initialising the database.
  2. Re-seal both environments against the new controller's certificate, with
     the same pipeline.
  3. Commit and push, and let Argo CD sync.
  4. Back up the new key straight away.

  To prevent this, the backup is taken before anything is sealed and again
  after every key renewal (every 30 days) and every rebuild. During a
  rebuild the backup is restored before the controller starts, so the
  committed files decrypt unchanged.

### Q3 — Synced versus Healthy (Task 5)

<!-- DRAFT: student to review -->

**The difference.** *Sync status* compares Git with the cluster: is every
object that the source renders present, with the same spec? *Health*
describes the running objects: is a Deployment's rollout complete with Pods
ready, is the StatefulSet's Pod ready, did the hook Job succeed? Sync answers
"was the desired state applied?". Health answers "does the applied state
work?". The two are independent: an Application can be OutOfSync and
Healthy, or Synced and Progressing or Degraded.

**Example from this task (evidence 5.4).** The timestamped
`kubectl get applications -n argocd -w` during the first dev sync shows:

```console
22:50:43  tasktracker-dev       Synced        Progressing
22:50:43  root                  Synced        Progressing
22:50:45  tasktracker-dev       Synced        Progressing
22:50:55  tasktracker-dev       Synced        Healthy
```

At 22:50:43 Argo CD had applied the last wave, the frontend Deployment, so
every object matched Git and the Application was `Synced`. The frontend Pod
had only just been created, though (`ADDED tasktracker-frontend-… 22:50:43`)
and became ready at 22:50:54. Until then the Deployment's rollout was
incomplete, so health was `Progressing`. The parent `root` showed the same
`Synced`/`Progressing` pair, because the restored Application health check
(Listing 4) passes a child's health upward. A second example is in evidence
5.7: before its first sync, the `root` resource list showed the child
`tasktracker-staging` as `Synced` (the Application object matches `argocd/`)
but with health `Missing` (nothing deployed yet).

**How to provoke a lasting case.** Commit a values change that Argo CD can
apply but that cannot run, for example `images.backend.tag: "9.9"`, a tag
that was never loaded into the node (`imagePullPolicy: Never`). The new
Deployment spec matches Git, so the Application is `Synced`. The new Pod
stays in `ErrImageNeverPull`, and after `progressDeadlineSeconds: 120`
(contract C6) the Deployment reports `ProgressDeadlineExceeded`. The
Application then becomes `Synced` + `Degraded`, and the PostSync smoke test
does not run. Task 7's faulty backend release is this situation.

### Q4 — Argo CD RBAC versus Kubernetes RBAC, and SSO (Task 6)

<!-- DRAFT: student to review -->

**Argo CD RBAC** decides what a user of Argo CD may do through Argo CD's API,
UI and CLI. Its subjects are Argo CD accounts (`admin`, `reviewer`) or SSO
users and groups. Its objects are Argo CD resources (`applications`,
`projects`, `logs`, `exec`, `repositories`, `clusters`, ...) scoped by
project and application, for example `dso202/*`. Its actions include `get`,
`sync`, `create`, `delete` and `override`. It is enforced by `argocd-server`
and configured in two ConfigMaps in the `argocd` namespace:

- `argocd-cm`: which local accounts exist and what they may do
  (`accounts.reviewer: login`, `bootstrap/argocd/argocd-cm-patch.yaml`);
- `argocd-rbac-cm`: the policy (`policy.default: ""` and `policy.csv`, in
  `bootstrap/argocd/argocd-rbac-cm-patch.yaml`).

Both are part of the hand-applied bootstrap layer. That is why enabling the
logs rule needed `kubectl apply -k bootstrap/argocd`: `can-i get logs` was
still `no` 75 s after the push and `yes` after the re-apply (evidence 6.4).

**Kubernetes RBAC** (Assignment 2) decides what an identity of the Kubernetes
API server may do: a user, group or ServiceAccount acting on API objects
(`pods`, `deployments`, `secrets`, ...) with verbs (`get`, `list`, `create`,
...), through kubectl or a controller. It is enforced by `kube-apiserver` and
configured with Role/ClusterRole and RoleBinding/ClusterRoleBinding objects.
In this repo that is `platform/<env>/rbac.yaml`: the ServiceAccount
`readonly-viewer` may get, list and watch Pods, Services, ConfigMaps, PVCs,
Deployments and ReplicaSets in its own namespace, and since Task 1 not
Secrets.

**The two are separate.** `reviewer` has no Kubernetes identity at all: it
cannot run kubectl against the cluster, and `readonly-viewer` cannot sign in
to Argo CD. When `admin` syncs, the changes are made by the
`argocd-application-controller` ServiceAccount, whose ClusterRole allows
almost everything. Argo CD RBAC is therefore the only thing standing between
an Argo CD user and those cluster-wide rights. Evidence 6.3 shows Argo CD
RBAC alone refusing `reviewer`: `can-i sync` is `no`, `app sync` and
`proj get platform` return `PermissionDenied`, and `app list` shows only the
two `dso202` Applications. A third layer, the AppProject, limits what an
Application may deploy, and (evidence 6.5) also what Argo CD shows. The
`dso202` whitelist hid every Pod, even from admin, until ReplicaSet and Pod
were added.

**With SSO.** The identity provider (connected through Dex or directly
through OIDC) would authenticate users, and its groups claim would say who
they are. `policy.csv` would then grant rights to roles and bind IdP groups
to them, in place of the local account:

```csv
p, role:dso202-reviewer, applications, get, dso202/*, allow
p, role:dso202-reviewer, projects,     get, dso202,   allow
p, role:dso202-reviewer, logs,         get, dso202/*, allow
g, <org>:dso202-reviewers, role:dso202-reviewer
```

`argocd-rbac-cm` would also set `scopes: '[groups]'` so the groups claim is
used, and `policy.default: ""` would stay, so unknown users still see
nothing. `accounts.reviewer` and its password would be removed from
`argocd-cm`. Adding or removing a reviewer would then be a group-membership
change in the IdP, not an edit to a ConfigMap and a re-apply.

### Q5 — Rollback, revert, and keeping history (Task 7)

<!-- DRAFT: student to review -->

**Why `argocd app rollback` is refused.** `tasktracker-dev` has automated
sync with `selfHeal: true`, and Argo CD refuses with (evidence 7B.4):

```console
$ argocd app rollback tasktracker-dev
{"level":"fatal","msg":"rpc error: code = FailedPrecondition desc = rollback cannot be initiated when auto-sync is enabled", ...}
```

A rollback re-deploys an older revision from the app's history, but Git
would still say `main` = `bbadb35` (backend 1.1). With automated sync, Argo
CD would see the cluster differing from Git and immediately sync `bbadb35`
again, so the rollback would fight the source of truth and lose. Argo CD
therefore allows rollback only when automated sync is off. Here `bbadb35`
was not even in the history (`argocd app history` showed only `bc90220` and
`cdb08cc`), because its sync never succeeded.

**The GitOps equivalent** is a commit that restores the previous desired
state: `git revert bbadb35` on a branch, reviewed and merged as PR #6
(`6428311`). Argo CD then deployed it like any other change: dev went back
to `sarojsanyasi/dso202-backend:1.0`, became Healthy, and the smoke test
passed (evidence 7B.5). The real fix then went forward as another commit, PR #7
(`ae71687`, `CONFIG_LOADER_VERSION=2` via `backend.extraEnv`). That was
promoted to staging as `v1.2.0`, and staging's history never contains
`bbadb35` (evidence 7B.8).

**Why revert rather than delete the bad commit.**

- *The history stays complete and true.* `git log --graph` shows the release
  (#5), its revert (#6) and the fix (#7) in order, with author, time and
  review. This is principle 2 (versioned and immutable): the record shows
  what was actually deployed, including the mistake.
- *Nothing that refers to the history breaks.* Removing `bbadb35` means
  `git reset` and a force-push to the shared `main`. That rewrites every later
  commit, breaks other clones and open branches, invalidates the SHAs
  recorded in `argocd app history`, the PR pages and `docs/evidence.md`, and
  can move what a tag means. Force-pushing `main` is normally blocked by
  branch protection for exactly this reason.
- *The revert is itself a reviewed change.* It went through a PR, so the
  recovery left the same audit trail as the release.
- *It is reversible.* A revert can be reverted, or followed by a fix, as PR
  #7 did. A deleted commit has to be rewritten by hand.
- *Deleting would not undo the deployment anyway.* The cluster follows the
  new tip of `main`, so a revert commit restores the old state just as well,
  without destroying the evidence.

### Q6 — One repository, and what is not under GitOps (Task 9)

<!-- DRAFT: student to review -->

**(a) Chart and environment configuration in one repository.**

Advantages for this project:

1. *One commit and one tag describe a complete, consistent release.* A tag
   such as `v1.2.0` (`ae71687`) pins the chart templates and
   `environments/staging/values.yaml` together, so staging can never pick up
   values written for a different chart version. Each Task 7 release, the
   revert and the fix-forward was a single PR (#2, #5, #6, #7) that changed
   images, values and, if needed, templates at once.
2. *One place to secure, review and rebuild from.* Every AppProject has a
   single `sourceRepos` entry, there is one set of credentials and one
   history to audit, and Task 9 rebuilt everything from one
   `git clone`. For one person and one application, a second repository
   would add coordination without adding safety.

Disadvantages for this project:

1. *Unrelated commits wake up every Application.* `tasktracker-dev` and the
   platform Applications follow `main`, so every documentation or evidence
   commit (for example PR #4 or the Task 8 prediction commits) is a new
   revision they must fetch and compare. Tags such as `v1.2.0` also carry
   whatever docs and drill state happened to be on `main`. With the
   configuration in its own repository, only configuration changes would
   move the environments.
2. *Write access cannot be split.* Anyone who can merge a chart change can
   also change `argocd/applications/tasktracker-staging.yaml`, the AppProject
   whitelist or the platform layer. The promotion gate and the guardrails
   rest only on PR review, not on separate permissions. The best-practices
   guidance also points out that a configuration change (such as replicas)
   in a shared repository triggers application CI it has nothing to do
   with, and the history mixes the two kinds of change.

**(b) What is not under GitOps control after the rebuild, and how
production teams usually handle each:**

| Not under GitOps | Here | Usual production practice |
|---|---|---|
| Bootstrap layer: Argo CD itself and its `argocd-cm` / `argocd-rbac-cm` patches | `kubectl apply -k bootstrap/argocd` by hand. A change (Task 6 logs rule) needs a re-apply. | Argo CD manages its own installation through an Application ("self-managed Argo CD"), after a one-off install by the cluster-provisioning pipeline (Terraform or Helm). |
| The root Application and the `platform` AppProject | `kubectl apply -f bootstrap/root` by hand | Created by the same cluster-provisioning automation, or from a central management cluster (for example an ApplicationSet), so a new cluster joins without manual steps. |
| The sealing key | Backed up by hand to `../dso202-keys/` and restored before the controller starts | Kept encrypted in a secrets manager or vault and restored by the provisioning pipeline, or avoided altogether by using External Secrets or SOPS with a cloud KMS. |
| Database contents | Lost in the rebuild | Scheduled backups with point-in-time recovery (`pg_dump`/WAL archiving, Velero for volumes, or a managed database service), restored as a separate, tested procedure. |
| Container images inside the node | `kind load docker-image` by hand, because of `imagePullPolicy: Never` (evidence 9.3) | Images are pulled from a registry (a private registry or pull-through mirror with pull credentials) by the cluster itself, so a new node needs nothing loaded by hand. |
| Argo CD credentials: the new random admin password and the `reviewer` password (lost in the rebuild, evidence 9.10) | Read or set by hand after install | Local accounts are disabled and users sign in through SSO, with group-based RBAC in `policy.csv` (Q4), so there are no passwords to restore. |
| The cluster itself and access to it (kind, port-forwards 8443/8081) | Created and started by hand | Clusters are provisioned as code (Terraform, Cluster API), and UIs are reached through an ingress or load balancer with TLS, not port-forwards. |

