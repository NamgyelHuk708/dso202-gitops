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

> TODO (Task 4).

## Written answers

> **STUDENT-WRITTEN.** The answers below are written by the student, not
> generated.

### Q1 — Platform project by hand, dso202 by the root (Task 3)

_TODO (student)_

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
