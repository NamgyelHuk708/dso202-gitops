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

## Task 2

Recorded 2026-11-27.

### 2.1 Render checks (step 2, nothing applied)

```console
$ kubectl kustomize bootstrap/argocd | grep -E '^kind: (Deployment|StatefulSet)$' | sort | uniq -c
      6 kind: Deployment
      1 kind: StatefulSet
```

```console
$ kubectl kustomize bootstrap/argocd | grep 'image:' | sort -u
        image: ghcr.io/dexidp/dex:v2.45.1
        image: public.ecr.aws/docker/library/redis:8.2.3-alpine
        image: quay.io/argoproj/argocd:v3.5.6
```

None of the three images comes from Docker Hub. Of the 60 rendered objects,
50 are namespaced and all 50 are in `argocd`. The other 10 are cluster-scoped
(the Namespace, 3 CRDs, 3 ClusterRoles, 3 ClusterRoleBindings), and the
subjects of all three ClusterRoleBindings name namespace `argocd`.

### 2.2 Server-side apply (step 3)

```console
$ kubectl apply -k bootstrap/argocd --server-side --force-conflicts
namespace/argocd serverside-applied
customresourcedefinition.apiextensions.k8s.io/applications.argoproj.io serverside-applied
customresourcedefinition.apiextensions.k8s.io/applicationsets.argoproj.io serverside-applied
customresourcedefinition.apiextensions.k8s.io/appprojects.argoproj.io serverside-applied
...
deployment.apps/argocd-server serverside-applied
statefulset.apps/argocd-application-controller serverside-applied
...
```

60 objects, all `serverside-applied` (full list shortened).

### 2.3 Readiness (step 4)

The first `kubectl wait` timed out on five Deployments while the images were
still being pulled (about 3 minutes per image on this network). Run again:

```console
$ kubectl wait --for=condition=Available deployment --all -n argocd --timeout=300s
deployment.apps/argocd-applicationset-controller condition met
deployment.apps/argocd-dex-server condition met
deployment.apps/argocd-notifications-controller condition met
deployment.apps/argocd-redis condition met
deployment.apps/argocd-repo-server condition met
deployment.apps/argocd-server condition met
```

```console
$ kubectl rollout status statefulset/argocd-application-controller -n argocd --timeout=300s
partitioned roll out complete: 1 new pods have been updated...
```

```console
$ kubectl get pods -n argocd
NAME                                                READY   STATUS    RESTARTS   AGE
argocd-application-controller-0                     1/1     Running   0          8m16s
argocd-applicationset-controller-58bb5c7479-xwg6b   1/1     Running   0          8m16s
argocd-dex-server-dd6b85d9c-wpxpj                   1/1     Running   0          8m16s
argocd-notifications-controller-6b85c65458-x4mz5    1/1     Running   0          8m16s
argocd-redis-869b85489d-cqrlz                       1/1     Running   0          8m16s
argocd-repo-server-5bf66565cd-xrwb9                 1/1     Running   0          8m16s
argocd-server-7474bb8f76-vlsrl                      1/1     Running   0          8m16s
```

Seven Pods Running, no restarts.

```console
$ kubectl get crd | grep argoproj.io
applications.argoproj.io      2026-11-27T15:53:12Z
applicationsets.argoproj.io   2026-11-27T15:53:12Z
appprojects.argoproj.io       2026-11-27T15:53:12Z
```

### 2.4 Port-forward and sign-in (step 5)

Host port 8080 is taken on this machine by a local Jenkins service
(`jenkins.war --httpPort=8080`), so `kubectl port-forward ... 8080:443` fails
with `bind: address already in use`. Only the local port is changed:

```console
$ kubectl port-forward svc/argocd-server -n argocd 8443:443
Forwarding from 127.0.0.1:8443 -> 8080
Forwarding from [::1]:8443 -> 8080
```

```console
$ argocd login localhost:8443 --username admin --insecure   # password from 'argocd admin initial-password', not recorded
'admin:login' logged in successfully
Context 'localhost:8443' updated
```

### 2.5 Local settings applied (step 6)

```console
$ kubectl get configmap argocd-cm -n argocd -o yaml | grep -E 'timeout.reconciliation|accounts.reviewer'
  accounts.reviewer: login
  timeout.reconciliation: 60s
  timeout.reconciliation.jitter: 10s
```

```console
$ argocd version
argocd: v3.5.6+c2b1e30
  BuildDate: 2026-10-20T19:01:52Z
  GitCommit: c2b1e3017e2cec86b122172e861dcd026453ae44
  GitTreeState: clean
  GoVersion: go1.26.10
  Compiler: gc
  Platform: linux/amd64
argocd-server: v3.5.6
  BuildDate: 2026-10-20T18:33:20Z
  GitCommit: c2b1e3017e2cec86b122172e861dcd026453ae44
  GitTreeState: clean
  GitTag: v3.5.6
  GoVersion: go1.26.10
  Compiler: gc
  Platform: linux/amd64
  Kustomize Version: v5.8.1 2026-02-09T16:15:27Z
  Helm Version: v4.2.1+gd591a19
  Kubectl Version: v0.36.1
  Jsonnet Version: v0.22.0
```

### 2.6 Argo CD UI after sign-in as admin

![Argo CD UI, signed in as admin](screenshots/task2-argocd-ui.png)

The Applications page, empty until Task 3 creates the root Application.

## Task 3

Recorded 2026-11-27.

### 3.1 Whitelist compared with the chart's kinds (step 1)

Kinds rendered by the chart, unchanged since Task 1 (section 1.4), same for
both environments:

```console
$ helm template tasktracker charts/tasktracker -f environments/dev/values.yaml | grep '^kind:' | sort | uniq -c
      2 kind: ConfigMap
      2 kind: Deployment
      3 kind: Service
      1 kind: StatefulSet
$ helm template tasktracker charts/tasktracker -f environments/staging/values.yaml | grep '^kind:' | sort | uniq -c
      2 kind: ConfigMap
      2 kind: Deployment
      3 kind: Service
      1 kind: StatefulSet
```

| Kind | Rendered by the chart | Listing 8 (original) | `argocd/projects/dso202.yaml` (final) |
|---|---|---|---|
| `apps/Deployment` | yes (backend, frontend) | yes | yes |
| `apps/StatefulSet` | yes (db) | yes | yes |
| `/Service` | yes (db, backend, frontend) | yes | yes |
| `/ConfigMap` | yes (app config, nginx proxy) | yes | yes |
| `batch/Job` | from Task 5 (smoke-test hook) | yes | yes |
| `/ServiceAccount` | **no** | yes | **removed** |

The chart renders no ServiceAccount, so it was removed. The
`readonly-viewer` ServiceAccount is in `platform/<env>/rbac.yaml` and
belongs to the platform project. Nothing was added: the database PVC comes
from `volumeClaimTemplates` and is created by the StatefulSet controller, not
by Argo CD. Namespace, ResourceQuota, LimitRange, Role, RoleBinding and
SealedSecret are absent. The whitelist as it is in the cluster:

```console
$ kubectl get appproject dso202 -n argocd -o jsonpath='{range .spec.namespaceResourceWhitelist[*]}{.group}/{.kind}{"\n"}{end}'
apps/Deployment
apps/StatefulSet
/Service
/ConfigMap
batch/Job
$ kubectl get appproject dso202 -n argocd -o jsonpath='{.spec.clusterResourceWhitelist}'
[]
```

### 3.2 Pushed before the root was applied (step 3)

```console
$ git push origin main
   d295ae7..7ce3b4b  main -> main
$ git ls-remote origin refs/heads/main
7ce3b4bed6aab2753f6408f2d3a5b721cc349842	refs/heads/main
```

### 3.3 Bootstrap (step 4)

```console
$ kubectl apply -f bootstrap/root
appproject.argoproj.io/platform created
Warning: metadata.finalizers: "resources-finalizer.argocd.argoproj.io": prefer a domain-qualified finalizer name including a path (/) to avoid accidental conflicts with other finalizer writers
application.argoproj.io/root created
```

The warning is about the name of Argo CD's own finalizer, which Listing 7
uses as written. This is the last Argo CD object created by hand.

### 3.4 Result (step 5)

```console
$ kubectl get appproject,application -n argocd
NAME                              AGE
appproject.argoproj.io/default    25m
appproject.argoproj.io/dso202     6s
appproject.argoproj.io/platform   10s

NAME                           SYNC STATUS   HEALTH STATUS
application.argoproj.io/root   Synced        Healthy
```

```console
$ argocd app get root
Name:               argocd/root
Project:            platform
Server:             https://kubernetes.default.svc
Namespace:          argocd
URL:                https://localhost:8443/applications/root
Source:
- Repo:             https://github.com/NamgyelHuk708/dso202-gitops.git
  Target:           main
  Path:             argocd
SyncWindow:         Sync Allowed
Sync Policy:        Automated (Prune)
Sync Status:        Synced to main (7ce3b4b)
Health Status:      Healthy

GROUP        KIND        NAMESPACE  NAME    STATUS  HEALTH  HOOK  MESSAGE
argoproj.io  AppProject  argocd     dso202  Synced                appproject.argoproj.io/dso202 unchanged
```

```console
$ argocd proj get dso202
Name:                        dso202
Description:                 Task Tracker workloads for the dev and staging environments
Destinations:                https://kubernetes.default.svc,dso202-dev
                             https://kubernetes.default.svc,dso202-staging
Repositories:                https://github.com/NamgyelHuk708/dso202-gitops.git
Source Namespaces:           <none>
Scoped Repositories:         <none>
Allowed Cluster Resources:   <none>
Scoped Clusters:             <none>
Denied Namespaced Resources: <none>
Signature keys:              <none>
Orphaned Resources:          disabled
```

`dso202` was created by the root, not by hand: it is a row in the resource
list of `argocd app get root`, and Argo CD's tracking annotation names the
root as its owner:

```console
$ kubectl get appproject dso202 -n argocd -o jsonpath='{.metadata.annotations.argocd\.argoproj\.io/tracking-id}'
root:argoproj.io/AppProject:argocd/dso202
```

### 3.5 Root Application resource tree

![Root Application resource tree: root, Healthy and Synced to main (7ce3b4b), with one child, the dso202 AppProject](screenshots/task3-root-tree.png)

Written answer Q1 is in README.md (draft).


## Task 4

Recorded 2026-11-27.

### 4.1 Controller installed through Git (step 1)

`argocd/applications/sealed-secrets.yaml` (Listing 9) was pushed in
`ff3afac`, and the root created the child Application:

```console
$ kubectl get applications -n argocd
NAME             SYNC STATUS   HEALTH STATUS
root             Synced        Healthy
sealed-secrets   Synced        Healthy
```

```console
$ kubectl get pods -n sealed-secrets
NAME                                        READY   STATUS    RESTARTS   AGE
sealed-secrets-controller-8b5ffdf69-dcstx   1/1     Running   0          42s
```

```console
$ kubectl get crd sealedsecrets.bitnami.com
NAME                        CREATED AT
sealedsecrets.bitnami.com   2026-11-27T16:29:59Z
```

```console
$ kubectl get deploy -n sealed-secrets -o jsonpath='{.items[*].spec.template.spec.containers[*].image}{"\n"}'
docker.io/bitnami/sealed-secrets-controller:0.40.0
```

### 4.2 Sealing-key backup (step 2)

Taken before anything was sealed, outside the repository, with the brief's
command (`kubectl get secret -n sealed-secrets -l
sealedsecrets.bitnami.com/sealed-secrets-key -o yaml >
../dso202-keys/sealing-key.backup.yaml`, then `chmod 600`). The file was
written with `umask 077`, so it was never readable by other users. Its
contents were never displayed.

```console
$ kubectl get secret -n sealed-secrets -l sealedsecrets.bitnami.com/sealed-secrets-key -o name
secret/sealed-secrets-keydkwpk
$ ls -l ../dso202-keys/
total 12
-rw------- 1 namgyel namgyel   43 Nov 27 20:35 a4-env.sh
-rw------- 1 namgyel namgyel 7087 Nov 27 22:30 sealing-key.backup.yaml
```

### 4.3 Sealing (step 3)

Input files checked before sealing (only true/false printed, never a
value): each holds exactly `DB_USER`, `DB_PASSWORD`, `POSTGRES_USER` and
`POSTGRES_PASSWORD`; `DB_USER` = `POSTGRES_USER`; `DB_PASSWORD` =
`POSTGRES_PASSWORD`; there are no quotes, CR characters or stray spaces; and
the dev and staging passwords differ. (A first attempt was abandoned
before any commit because the passwords did not meet these rules. The inputs
were corrected and sealed again.)

```console
$ export SEALED_SECRETS_CONTROLLER_NAMESPACE=sealed-secrets
$ kubectl create secret generic tasktracker-credentials --namespace dso202-dev \
    --from-env-file=secrets-plain/dev.env --dry-run=client -o yaml \
    | kubeseal --format yaml > platform/dev/tasktracker-credentials.sealed.yaml
$ kubectl create secret generic tasktracker-credentials --namespace dso202-staging \
    --from-env-file=secrets-plain/staging.env --dry-run=client -o yaml \
    | kubeseal --format yaml > platform/staging/tasktracker-credentials.sealed.yaml
```

Result (parsed from the generated files, ciphertext not shown):

```text
dev     SealedSecret tasktracker-credentials dso202-dev     keys: DB_PASSWORD DB_USER POSTGRES_PASSWORD POSTGRES_USER  template ns: dso202-dev      scope annotation: none (strict)
staging SealedSecret tasktracker-credentials dso202-staging keys: DB_PASSWORD DB_USER POSTGRES_PASSWORD POSTGRES_USER  template ns: dso202-staging  scope annotation: none (strict)
```

A comment header was added above the generated YAML (comments do not
affect the ciphertext).

### 4.4 Platform Applications and namespaces (steps 4-5)

Pushed in four commits (`332d89d` namespaces, `aede89d` sealed credentials,
`e367cca` platform-dev, `a0cf4ba` platform-staging).
`argocd/applications/platform-staging.yaml` and
`platform/staging/namespace.yaml` differ from the dev files only in the
header, name, path, namespace and environment label.

### 4.5 Result (step 6)

```console
$ kubectl get applications -n argocd
NAME               SYNC STATUS   HEALTH STATUS
platform-dev       Synced        Healthy
platform-staging   Synced        Healthy
root               Synced        Healthy
sealed-secrets     Synced        Healthy
```

```console
$ kubectl get namespaces | grep dso202
dso202-dev           Active   16s
dso202-staging       Active   16s
```

```console
$ kubectl get sealedsecret -n dso202-dev
NAME                      STATUS   SYNCED   AGE
tasktracker-credentials            True     15s
```

```console
$ kubectl get sealedsecret -n dso202-staging
NAME                      STATUS   SYNCED   AGE
tasktracker-credentials            True     15s
```

```console
$ kubectl describe secret tasktracker-credentials -n dso202-dev
Name:         tasktracker-credentials
Namespace:    dso202-dev
Labels:       <none>
Annotations:  <none>

Type:  Opaque

Data
====
DB_PASSWORD:        24 bytes
DB_USER:            12 bytes
POSTGRES_PASSWORD:  24 bytes
POSTGRES_USER:      12 bytes
```

```console
$ kubectl describe secret tasktracker-credentials -n dso202-staging
Name:         tasktracker-credentials
Namespace:    dso202-staging
Labels:       <none>
Annotations:  <none>

Type:  Opaque

Data
====
DB_PASSWORD:        23 bytes
DB_USER:            12 bytes
POSTGRES_PASSWORD:  23 bytes
POSTGRES_USER:      12 bytes
```

```console
$ kubectl get secret tasktracker-credentials -n dso202-dev -o jsonpath='{.metadata.ownerReferences[0].kind}/{.metadata.ownerReferences[0].name}{"\n"}'
SealedSecret/tasktracker-credentials
```

```console
$ kubectl get resourcequota,limitrange -n dso202-dev
NAME                            REQUEST                                                                                                                   LIMIT                                   AGE
resourcequota/namespace-quota   count/configmaps: 1/10, count/secrets: 1/10, count/services: 0/5, pods: 0/10, requests.cpu: 0/1, requests.memory: 0/1Gi   limits.cpu: 0/2, limits.memory: 0/2Gi   16s

NAME                          CREATED AT
limitrange/namespace-limits   2026-11-27T16:41:12Z
```

```console
$ kubectl get resourcequota,limitrange -n dso202-staging
NAME                            REQUEST                                                                                                                   LIMIT                                   AGE
resourcequota/namespace-quota   count/configmaps: 1/10, count/secrets: 1/10, count/services: 0/5, pods: 0/10, requests.cpu: 0/1, requests.memory: 0/1Gi   limits.cpu: 0/2, limits.memory: 0/2Gi   17s

NAME                          CREATED AT
limitrange/namespace-limits   2026-11-27T16:41:12Z
```

```console
$ kubectl get role,rolebinding,serviceaccount -n dso202-dev -l dso202/managed-by=argocd
NAME                                              CREATED AT
role.rbac.authorization.k8s.io/namespace-viewer   2026-11-27T16:41:13Z

NAME                                                            ROLE                    AGE
rolebinding.rbac.authorization.k8s.io/readonly-viewer-binding   Role/namespace-viewer   16s

NAME                             AGE
serviceaccount/readonly-viewer   16s
```

The Secret in each namespace was created by the controller: its owner is
the SealedSecret. Each Secret has the four keys (`describe` prints sizes,
never values). Quota, limits and RBAC come from Git through the
platform Applications.

### 4.6 No plaintext in Git (step 7)

There are four distinct values. `POSTGRES_USER` and `POSTGRES_PASSWORD`
equal `DB_USER` and `DB_PASSWORD`, so searching for the `DB_*` value of each
environment covers every key. Each value was read from its file inside the
command and never printed. The base64 form was searched too, because a
base64-encoded value counts as plaintext (brief section 10). Run after the
push and before the `.env` files were deleted:

```console
$ git log -p --all -S"$(sed -n 's/^<KEY>=//p' secrets-plain/<env>.env)" | wc -l
commits searched: 35 (all refs), HEAD a0cf4ba
dev DB_USER: git log -p --all -S<value> | wc -l = 0 ; -S<base64(value)> = 0
dev DB_PASSWORD: git log -p --all -S<value> | wc -l = 0 ; -S<base64(value)> = 0
staging DB_USER: git log -p --all -S<value> | wc -l = 0 ; -S<base64(value)> = 0
staging DB_PASSWORD: git log -p --all -S<value> | wc -l = 0 ; -S<base64(value)> = 0
$ git status --short --ignored
!! secrets-plain/
```

Every search printed 0. The plaintext inputs were then deleted:

```console
$ rm secrets-plain/dev.env secrets-plain/staging.env
$ ls -la secrets-plain/
total 8
drwx------  2 namgyel namgyel 4096 Nov 27 22:41 .
drwxrwxr-x 11 namgyel namgyel 4096 Nov 27 22:24 ..
```

### 4.7 Platform Applications Healthy

![Argo CD Applications page: platform-dev, platform-staging, root and sealed-secrets all Healthy and Synced](screenshots/task4-platform-healthy.png)

Written answer Q2 is in README.md (draft).
