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
| Task Tracker images | `sarojsanyasi/dso202-{frontend,backend,db}:1.0`; release `1.1` (frontend, backend) |

## Layout

| Path | Concern |
|---|---|
| `cluster/` | kind cluster definition |
| `bootstrap/` | applied by hand once per cluster: Argo CD itself, the platform project, the root Application |
| `argocd/` | AppProjects and Applications, delivered by the root Application |
| `platform/<env>/` | namespace, quota, limits, RBAC and sealed credentials per environment |
| `charts/tasktracker/` | the Task Tracker Helm chart, identical in every environment |
| `environments/<env>/values.yaml` | the only per-environment differences |
| `docs/evidence.md` | command output for every task |

## Local port note

The Argo CD UI and API are reached with `kubectl port-forward svc/argocd-server -n argocd 8443:443` (https://localhost:8443) instead of the brief's 8080, because host port 8080 is taken by a Jenkins service on this machine.

## Build from an empty machine

> TODO (Task 9): the exact command sequence practised in the rebuild.

```bash
kind create cluster --name dso202-gitops --config cluster/kind-cluster.yaml
# ... completed in Task 9
```

## Clean-up

> TODO (Task 9).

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

_TODO (student)_

### Q3 (Task 5)

_TODO (student)_

### Q4 (Task 6)

_TODO (student)_

### Q5 (Task 7)

_TODO (student)_

### Q6 (Task 9, two parts)

_TODO (student)_
