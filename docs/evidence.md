<!--
=============================================================================
File        : docs/evidence.md
Assignment  : DSO202 Assignment 4
Purpose     : Command output for every task, one section per task (brief
              section 9, evidence convention). Credential values are never
              recorded here; only key names, sizes and command results.
=============================================================================
-->
# Evidence — DSO202 Assignment 4

## Task 1

Recorded 2026-11-27.

### 1.1 Tool check (brief section 3.2)

Re-run after the cluster was created; every command exits 0.

```console
$ docker version --format '{{.Server.Version}}'
27.4.0
```

```console
$ kind version
kind v0.32.0 go1.26.3 linux/amd64
```

```console
$ kubectl version --client
Client Version: v1.37.1
Kustomize Version: v5.8.1
```

```console
$ helm version --short
v4.3.0+gbec5b06
```

```console
$ git --version
git version 2.34.1
```

```console
$ argocd version --client
argocd: v3.5.6+c2b1e30
  BuildDate: 2026-10-20T19:01:52Z
  GitCommit: c2b1e3017e2cec86b122172e861dcd026453ae44
  GitTreeState: clean
  GoVersion: go1.26.10
  Compiler: gc
  Platform: linux/amd64
```

```console
$ kubeseal --version
kubeseal version: 0.40.0
```

```console
$ helm repo add sealed-secrets https://bitnami.github.io/sealed-secrets
"sealed-secrets" already exists with the same configuration, skipping
```

```console
$ helm repo update
Hang tight while we grab the latest from your chart repositories...
...Successfully got an update from the "podinfo" chart repository
...Successfully got an update from the "kong" chart repository
...Successfully got an update from the "sealed-secrets" chart repository
...Successfully got an update from the "hashicorp" chart repository
Update Complete. ⎈Happy Helming!⎈
```

```console
$ helm search repo sealed-secrets/sealed-secrets --versions | head -5
NAME                         	CHART VERSION	APP VERSION	DESCRIPTION                                  
sealed-secrets/sealed-secrets	2.22.0       	0.41.2     	Helm chart for the sealed-secrets controller.
sealed-secrets/sealed-secrets	2.21.0       	0.41.2     	Helm chart for the sealed-secrets controller.
sealed-secrets/sealed-secrets	2.20.0       	0.40.0     	Helm chart for the sealed-secrets controller.
sealed-secrets/sealed-secrets	2.19.3       	0.39.1     	Helm chart for the sealed-secrets controller.
```

Chart 2.20.0 (controller 0.40.0) is in the list.

### 1.2 Chart contract

`charts/tasktracker` is the Assignment 3 chart, renamed from `task-tracker`
so that release `tasktracker` renders `tasktracker-db`, `tasktracker-backend`
and `tasktracker-frontend`.

| # | Requirement | Where it is satisfied (file : key) |
|---|---|---|
| C1 | Image repository and tag are values; no tag in a template | `values.yaml : images.<tier>.repository`; `environments/<env>/values.yaml : images.<tier>.tag` = `"1.0"`; `templates/_helpers.tpl : tasktracker.image` uses `required` with no `.Chart.AppVersion` fallback; `values.schema.json : $defs.image.tag` rejects latest/stable/master/HEAD |
| C2 | Per-tier configuration rendered from values | `values.yaml : backend.extraEnv`, `frontend.extraEnv` (EnvVar lists) rendered as `env:` in `templates/backend-deployment.yaml` and `templates/frontend-deployment.yaml`; ConfigMap from `database.name`, `backend.port`, `backend.corsOrigin`, `frontend.backendUrl` |
| C3 | Chart never renders a Secret; Pods use `existingSecret` | `templates/secret.yaml` not copied; `templates/_helpers.tpl : tasktracker.secretName` = `required .Values.existingSecret`; `environments/<env>/values.yaml : existingSecret: tasktracker-credentials`; `database.user/password` removed; `values.schema.json : database.additionalProperties: false`; `checksum/secret` removed |
| C4 | Readiness probes on all three tiers | `templates/db-statefulset.yaml : readinessProbe` (pg_isready); `templates/backend-deployment.yaml : readinessProbe` (GET /api/status); `templates/frontend-deployment.yaml : readinessProbe` (GET /) |
| C5 | Sync waves db "0", backend "1", frontend "2" | `metadata.annotations.argocd.argoproj.io/sync-wave` in `templates/db-statefulset.yaml`, `templates/backend-deployment.yaml`, `templates/frontend-deployment.yaml` |
| C6 | `progressDeadlineSeconds: 120` on both Deployments | `spec.progressDeadlineSeconds` in `templates/backend-deployment.yaml` and `templates/frontend-deployment.yaml` |
| C7 | Requests and limits on every container | `values.yaml : database.resources`, `backend.resources`, `frontend.resources`, rendered by each workload template |
| C8 | No Namespace, ResourceQuota, LimitRange, Role, RoleBinding | `templates/quota.yaml` and `templates/rbac.yaml` deleted with their values; equivalents in `platform/<env>/quota-and-limits.yaml` and `platform/<env>/rbac.yaml` |
| C9 | Ingress disabled by default | `templates/ingress.yaml` deleted, `ingress` removed from values and schema; `/api/` now proxied by `templates/frontend-nginx-configmap.yaml` (Assignment 1 nginx.conf, target from `tasktracker.backendName` : `backend.port`) mounted by subPath |
| C10 | Frontend Service NodePort; port is a value | `templates/frontend-service.yaml : spec.type: NodePort`, `nodePort: required .Values.frontend.nodePort`; `environments/dev/values.yaml : frontend.nodePort: 30080`; `environments/staging/values.yaml : frontend.nodePort: 30081` |
| C11 | helm lint clean, helm template succeeds for both | section 1.3 below |

Also removed: `templates/tests/` (a `helm test` Pod that called the
ingress-nginx controller). The smoke-test Job (Listing 13) is added in Task 5.

### 1.3 helm lint and helm template (contract C11)

```console
$ helm lint charts/tasktracker -f environments/dev/values.yaml
==> Linting charts/tasktracker
[INFO] Chart.yaml: icon is recommended

1 chart(s) linted, 0 chart(s) failed
```

```console
$ helm lint charts/tasktracker -f environments/staging/values.yaml
==> Linting charts/tasktracker
[INFO] Chart.yaml: icon is recommended

1 chart(s) linted, 0 chart(s) failed
```

```console
$ helm template tasktracker charts/tasktracker -f environments/dev/values.yaml > /dev/null && echo dev: render OK
dev: render OK
```

```console
$ helm template tasktracker charts/tasktracker -f environments/staging/values.yaml > /dev/null && echo staging: render OK
staging: render OK
```

### 1.4 Kinds rendered by the chart (needed again in Task 3)

```console
$ helm template tasktracker charts/tasktracker -f environments/dev/values.yaml | grep '^kind:' | sort | uniq -c
      2 kind: ConfigMap
      2 kind: Deployment
      3 kind: Service
      1 kind: StatefulSet
```

No Secret, Ingress, ResourceQuota, LimitRange, Role, RoleBinding or
ServiceAccount is rendered. `Job` joins this list in Task 5 (smoke test), so
the Task 3 whitelist is expected to be ConfigMap, Service, Deployment,
StatefulSet and Job, and `ServiceAccount` can be dropped from Listing 8.

### 1.5 kind cluster

The earlier cluster (`dso202-p4`) had already been deleted, so nothing was
holding host port 30080:

```console
$ kind get clusters
No kind clusters found.
```

`cluster/kind-cluster.yaml` uses the single-node fallback (brief section 3.3):
one control-plane node runs everything, and host port 30080 maps to NodePort
30080 on it.

```console
$ kind create cluster --name dso202-gitops --config cluster/kind-cluster.yaml
Creating cluster "dso202-gitops" ...
 ✓ Ensuring node image (kindest/node:v1.36.1) 🖼
 ✓ Preparing nodes 📦
 ✓ Writing configuration 📜
 ✓ Starting control-plane 🕹️
 ✓ Installing CNI 🔌
 ✓ Installing StorageClass 💾
Set kubectl context to "kind-dso202-gitops"
```

```console
$ kind get clusters
dso202-gitops
```

```console
$ kubectl config current-context
kind-dso202-gitops
```

```console
$ kubectl get nodes
NAME            STATUS   ROLES           AGE   VERSION
control-plane   Ready    control-plane   22s   v1.36.1
```

```console
$ docker ps --filter name=dso202-gitops --format '{{.Names}}   {{.Ports}}'
dso202-gitops-control-plane   127.0.0.1:30080->30080/tcp, 127.0.0.1:35761->6443/tcp
```

Host port 30080 is mapped on `dso202-gitops-control-plane`.

### 1.6 Platform RBAC change

The Assignment 2 viewer Role (`namespace-viewer`) granted get/list/watch on
`secrets`. It was removed in `platform/dev/rbac.yaml` and
`platform/staging/rbac.yaml`: in these namespaces it would let a read-only
identity read `tasktracker-credentials` back in plain text.
