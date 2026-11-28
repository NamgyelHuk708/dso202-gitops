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
SealedSecret are absent. **Changed in Task 6 (section 6.5):** ReplicaSet and Pod were added so that
Argo CD shows the Pods and serves their logs. The whitelist as it is in the cluster:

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


## Task 5

Recorded 2026-11-27.

### 5.0 Images loaded into the cluster

The images are arm64-only (run through qemu-aarch64, registered on the host)
and use `imagePullPolicy: Never`, so they are side-loaded into the node.
`busybox:1.37` (the smoke test) was loaded too, so the node does not pull it
from Docker Hub (section 3.4).

```console
$ kind load docker-image sarojsanyasi/dso202-db:1.0 --name dso202-gitops
$ kind load docker-image sarojsanyasi/dso202-backend:1.0 --name dso202-gitops
$ kind load docker-image sarojsanyasi/dso202-frontend:1.0 --name dso202-gitops
$ kind load docker-image busybox:1.37 --name dso202-gitops
$ docker exec dso202-gitops-control-plane crictl images | grep -E "dso202|busybox"
docker.io/library/busybox                       1.37                 30ecbe1509090       4.66MB
docker.io/sarojsanyasi/dso202-backend           1.0                  f0dc44e65e5a2       167MB
docker.io/sarojsanyasi/dso202-db                1.0                  5c64c4cb287f5       294MB
docker.io/sarojsanyasi/dso202-frontend          1.0                  a66ea22384e99       81MB
```

**Tag 1.1 is not published yet.** Pulling it fails, and Docker Hub lists only
`1.0` for all three repositories. The 1.1 images are needed in Task 7, not
here.

```console
$ docker pull --platform linux/arm64 sarojsanyasi/dso202-backend:1.1
Error response from daemon: manifest for sarojsanyasi/dso202-backend:1.1 not found: manifest unknown: manifest unknown
$ docker pull --platform linux/arm64 sarojsanyasi/dso202-frontend:1.1
Error response from daemon: manifest for sarojsanyasi/dso202-frontend:1.1 not found: manifest unknown: manifest unknown
$ curl -s "https://hub.docker.com/v2/repositories/sarojsanyasi/dso202-<tier>/tags"   # names only
dso202-backend:  1.0
dso202-frontend: 1.0
dso202-db:       1.0
```

### 5.1 Smoke test (step 1)

`charts/tasktracker/templates/smoke-test-job.yaml` is Listing 13. The backend
URL is built from the chart's helper and value
(`{{ include "tasktracker.backendName" . }}:{{ .Values.backend.port }}`),
which render as `tasktracker-backend:8080`, the same as the Service. The chart
now renders exactly the kinds in the dso202 whitelist (Task 3):

```console
$ helm template tasktracker charts/tasktracker -f environments/dev/values.yaml | grep '^kind:' | sort | uniq -c
      2 kind: ConfigMap
      2 kind: Deployment
      1 kind: Job
      3 kind: Service
      1 kind: StatefulSet
$ helm lint charts/tasktracker -f environments/dev/values.yaml | tail -1
1 chart(s) linted, 0 chart(s) failed
$ helm lint charts/tasktracker -f environments/staging/values.yaml | tail -1
1 chart(s) linted, 0 chart(s) failed
```

Requests across all four Pods fit the namespace quota: requests cpu 0.26/1,
memory 336Mi/1Gi; limits cpu 1.05/2, memory 928Mi/2Gi.

### 5.2 Baseline tag (step 2)

```console
$ git push origin main
   20fed7b..c72c368  main -> main
$ git tag -a v1.0.0 -m "Baseline release: images 1.0"
$ git push origin v1.0.0
 * [new tag]         v1.0.0 -> v1.0.0
$ git ls-remote --tags origin
ec20e5dfbac5ebfc49d18e887bc35855f3d77140	refs/tags/v1.0.0
c72c3681904a98e0de8614f081f32bab1643cf93	refs/tags/v1.0.0^{}
```

`v1.0.0` points at `c72c368`, which contains the chart, the smoke test and
`environments/staging/values.yaml`.

### 5.3 Applications (step 3)

Listings 14 and 15, pushed in `bc90220`. Apart from comments, the two files
differ only in:

```console
$ diff <(grep -v '^ *#' argocd/applications/tasktracker-dev.yaml) <(grep -v '^ *#' argocd/applications/tasktracker-staging.yaml)
4c4
<   name: tasktracker-dev
---
>   name: tasktracker-staging
7c7
<     dso202/environment: dev
---
>     dso202/environment: staging
17c17
<     targetRevision: main
---
>     targetRevision: v1.0.0
22c22
<         - ../../environments/dev/values.yaml
---
>         - ../../environments/staging/values.yaml
26c26
<     namespace: dso202-dev
---
>     namespace: dso202-staging
29,31d28
<     automated:
<       prune: true
<       selfHeal: true
33c30
<       limit: 5
---
>       limit: 3
```

### 5.4 Dev deploys in wave order (step 4)

`kubectl get pods -n dso202-dev -w`, started before the push, with a
timestamp added to each line. Shown: each Pod's creation (`ADDED`) and the
moment it became ready (or `Succeeded`):

```console
22:49:54  EVENT   NAME               PHASE     READY    CREATED
22:49:54  ADDED   tasktracker-db-0   Pending   <none>   2026-11-27T16:49:54Z
22:50:20  MODIFIED   tasktracker-db-0   Running   true     2026-11-27T16:49:54Z
22:50:21  ADDED      tasktracker-backend-584654f6c8-jk6xv   Pending   <none>   2026-11-27T16:50:21Z
22:50:43  MODIFIED   tasktracker-backend-584654f6c8-jk6xv   Running   true     2026-11-27T16:50:21Z
22:50:43  ADDED      tasktracker-frontend-d5b8bf677-fzm5n   Pending   <none>   2026-11-27T16:50:43Z
22:50:54  MODIFIED   tasktracker-frontend-d5b8bf677-fzm5n   Running   true     2026-11-27T16:50:43Z
22:50:55  ADDED      tasktracker-smoke-test-skzzg           Pending   <none>   2026-11-27T16:50:55Z
22:50:59  MODIFIED   tasktracker-smoke-test-skzzg           Running   true     2026-11-27T16:50:55Z
22:51:01  MODIFIED   tasktracker-smoke-test-skzzg           Succeeded   false    2026-11-27T16:50:55Z
```

| Wave | Pod | Created | Ready |
|---|---|---|---|
| 0 | `tasktracker-db-0` | 22:49:54 | 22:50:20 |
| 1 | `tasktracker-backend-…` | 22:50:21 | 22:50:43 |
| 2 | `tasktracker-frontend-…` | 22:50:43 | 22:50:54 |
| PostSync | `tasktracker-smoke-test-…` | 22:50:55 | Succeeded 22:51:01 |

Each Pod is created only after the previous wave is ready, and the smoke
test runs once, after the frontend is ready.

`kubectl get applications -n argocd -w` during the same sync (timestamped):

```console
22:49:35  root               Synced        Healthy
22:49:42  root               Synced        Healthy
22:49:45  root               Synced        Healthy
22:49:45  root               Synced        Healthy
22:49:45  root               OutOfSync     Healthy
22:49:47  root               OutOfSync     Healthy
22:49:50  root               OutOfSync     Healthy
22:49:52  root               OutOfSync     Healthy
22:49:52  tasktracker-staging                 
22:49:52  tasktracker-dev                     
22:49:52  root                  OutOfSync     Healthy
22:49:52  root                  OutOfSync     Healthy
22:49:52  root                  Synced        Progressing
22:49:52  root                  Synced        Progressing
22:49:53  tasktracker-dev                     
22:49:53  tasktracker-dev                     
22:49:53  tasktracker-dev       OutOfSync     Missing
22:49:53  tasktracker-staging   OutOfSync     Missing
22:49:53  tasktracker-dev       OutOfSync     Healthy
22:49:53  root                  Synced        Healthy
22:49:54  tasktracker-dev       OutOfSync     Progressing
22:49:54  root                  Synced        Progressing
22:49:56  tasktracker-dev       OutOfSync     Progressing
22:49:56  tasktracker-dev       OutOfSync     Progressing
22:50:21  tasktracker-dev       OutOfSync     Healthy
22:50:21  root                  Synced        Healthy
22:50:21  tasktracker-dev       OutOfSync     Progressing
22:50:21  root                  Synced        Progressing
22:50:23  tasktracker-dev       OutOfSync     Progressing
22:50:43  tasktracker-dev       OutOfSync     Healthy
22:50:43  root                  Synced        Healthy
22:50:43  tasktracker-dev       Synced        Progressing
22:50:43  root                  Synced        Progressing
22:50:45  tasktracker-dev       Synced        Progressing
22:50:55  tasktracker-dev       Synced        Healthy
22:50:55  tasktracker-dev       Synced        Healthy
22:50:55  root                  Synced        Healthy
22:50:55  tasktracker-dev       Synced        Healthy
22:51:02  tasktracker-dev       Synced        Healthy
22:51:02  tasktracker-dev       Synced        Healthy
22:51:02  tasktracker-dev       Synced        Healthy
22:51:18  tasktracker-staging   OutOfSync     Missing
22:51:32  tasktracker-staging   OutOfSync     Missing
22:51:32  tasktracker-staging   OutOfSync     Missing
22:51:33  tasktracker-staging   OutOfSync     Healthy
22:51:33  tasktracker-staging   OutOfSync     Healthy
22:51:33  tasktracker-staging   OutOfSync     Progressing
22:51:33  root                  Synced        Progressing
22:51:35  tasktracker-staging   OutOfSync     Progressing
22:51:35  tasktracker-staging   OutOfSync     Progressing
22:51:59  tasktracker-staging   OutOfSync     Healthy
22:52:00  root                  Synced        Healthy
22:52:00  tasktracker-staging   OutOfSync     Progressing
22:52:00  root                  Synced        Progressing
22:52:01  tasktracker-staging   OutOfSync     Progressing
22:52:19  tasktracker-dev       Synced        Healthy
22:52:21  tasktracker-staging   OutOfSync     Progressing
22:52:31  tasktracker-staging   OutOfSync     Healthy
22:52:31  root                  Synced        Healthy
22:52:31  tasktracker-staging   Synced        Progressing
22:52:31  root                  Synced        Progressing
22:52:33  tasktracker-staging   Synced        Progressing
22:52:43  tasktracker-staging   Synced        Healthy
22:52:43  tasktracker-staging   Synced        Healthy
22:52:43  root                  Synced        Healthy
22:52:43  tasktracker-staging   Synced        Healthy
22:52:50  tasktracker-staging   Synced        Healthy
22:52:50  tasktracker-staging   Synced        Healthy
22:52:51  tasktracker-staging   Synced        Healthy
22:52:51  tasktracker-staging   Synced        Healthy
22:52:52  tasktracker-staging   Synced        Healthy
22:53:19  root                  Synced        Healthy
22:53:27  tasktracker-dev       Synced        Healthy
22:54:23  tasktracker-staging   Synced        Healthy
22:54:25  root                  Synced        Healthy
```

```console
$ kubectl get job -n dso202-dev
NAME                     STATUS     COMPLETIONS   DURATION   AGE
tasktracker-smoke-test   Complete   1/1           7s         25s
```

```console
$ kubectl logs job/tasktracker-smoke-test -n dso202-dev
[{"id":1,"title":"Set up kind cluster","description":"Bring up the local cluster from Practical 1","status":"done","created_at":"2026-11-27T16:50:22.853Z"},{"id":2,"title":"Write namespace manifest","description":"One namespace for all assignment resources","status":"in_progress","created_at":"2026-11-27T16:50:22.853Z"},{"id":3,"title":"Wire ConfigMap and Secret","description":"DB_* and POSTGRES_* must carry matching values","status":"pending","created_at":"2026-11-27T16:50:22.853Z"}]
```

The Job printed the backend's `GET /api/tasks` response (the three seed
rows from the database), then exited 0.

```console
$ argocd app get tasktracker-dev
Name:               argocd/tasktracker-dev
Project:            dso202
Server:             https://kubernetes.default.svc
Namespace:          dso202-dev
URL:                https://localhost:8443/applications/tasktracker-dev
Source:
- Repo:             https://github.com/NamgyelHuk708/dso202-gitops.git
  Target:           main
  Path:             charts/tasktracker
  Helm Values:      ../../environments/dev/values.yaml
SyncWindow:         Sync Allowed
Sync Policy:        Automated (Prune)
Sync Status:        Synced to main (bc90220)
Health Status:      Healthy

GROUP  KIND         NAMESPACE   NAME                        STATUS     HEALTH   HOOK      MESSAGE
       ConfigMap    dso202-dev  tasktracker-frontend-nginx  Synced                        configmap/tasktracker-frontend-nginx created
       ConfigMap    dso202-dev  tasktracker-config          Synced                        configmap/tasktracker-config created
       Service      dso202-dev  tasktracker-backend         Synced     Healthy            service/tasktracker-backend created
       Service      dso202-dev  tasktracker-db              Synced     Healthy            service/tasktracker-db created
       Service      dso202-dev  tasktracker-frontend        Synced     Healthy            service/tasktracker-frontend created
apps   StatefulSet  dso202-dev  tasktracker-db              Synced     Healthy            partitioned roll out complete: 1 new pods have been updated...
apps   Deployment   dso202-dev  tasktracker-backend         Synced     Healthy            deployment.apps/tasktracker-backend created
apps   Deployment   dso202-dev  tasktracker-frontend        Synced     Healthy            deployment.apps/tasktracker-frontend created
batch  Job          dso202-dev  tasktracker-smoke-test      Succeeded  Synced   PostSync  Reached expected number of succeeded pods
```

### 5.5 CRUD cycle in dev (http://localhost:30080)

Driven through the UI with Playwright (headless Chromium). After each step
the script waits for the API response and reads `/api/tasks` back:

```console
$ node crud.js http://localhost:30080
status pill: backend + db online
before: GET /api/tasks -> HTTP 200, matching "Task 5 CRUD check": []
CREATE: POST /api/tasks -> HTTP 201
after create: GET /api/tasks -> HTTP 200, matching "Task 5 CRUD check": [{"id":4,"title":"Task 5 CRUD check","description":"created by Playwright through the dev frontend","status":"pending","created_at":"2026-11-27T16:53:42.315Z"}]
READ: after reload the entry shows title="Task 5 CRUD check" desc="created by Playwright through the dev frontend" status="pending"
UPDATE: PUT /api/tasks/4 -> HTTP 200
after update: GET /api/tasks -> HTTP 200, matching "Task 5 CRUD check": [{"id":4,"title":"Task 5 CRUD check","description":"created by Playwright through the dev frontend","status":"done","created_at":"2026-11-27T16:53:42.315Z"}]
DELETE: DELETE /api/tasks/4 -> HTTP 204
after delete: GET /api/tasks -> HTTP 200, matching "Task 5 CRUD check": []
CRUD cycle complete
```

| Step | Screenshot |
|---|---|
| Create | ![create](screenshots/task5-crud-create.png) |
| Read (after a page reload, so the data comes from the database) | ![read](screenshots/task5-crud-read.png) |
| Update (status pending → done) | ![update](screenshots/task5-crud-update.png) |
| Delete | ![delete](screenshots/task5-crud-delete.png) |

### 5.6 tasktracker-dev resource tree

![tasktracker-dev resource tree: Healthy, Synced to main (bc90220); ConfigMaps, Services, Deployments, the StatefulSet and the PostSync smoke-test Job](screenshots/task5-dev-tree.png)

### 5.7 Staging, and the root before and after the first staging sync (step 5)

**Before the first staging sync:**

```console
$ kubectl get applications -n argocd
NAME                  SYNC STATUS   HEALTH STATUS
platform-dev          Synced        Healthy
platform-staging      Synced        Healthy
root                  Synced        Healthy
sealed-secrets        Synced        Healthy
tasktracker-dev       Synced        Healthy
tasktracker-staging   OutOfSync     Missing
```

```console
$ argocd app get tasktracker-staging
Name:               argocd/tasktracker-staging
Project:            dso202
Server:             https://kubernetes.default.svc
Namespace:          dso202-staging
URL:                https://localhost:8443/applications/tasktracker-staging
Source:
- Repo:             https://github.com/NamgyelHuk708/dso202-gitops.git
  Target:           v1.0.0
  Path:             charts/tasktracker
  Helm Values:      ../../environments/staging/values.yaml
SyncWindow:         Sync Allowed
Sync Policy:        Manual
Sync Status:        OutOfSync from v1.0.0 (c72c368)
Health Status:      Missing

GROUP  KIND         NAMESPACE       NAME                        STATUS     HEALTH   HOOK  MESSAGE
       ConfigMap    dso202-staging  tasktracker-config          OutOfSync  Missing        
       ConfigMap    dso202-staging  tasktracker-frontend-nginx  OutOfSync  Missing        
       Service      dso202-staging  tasktracker-backend         OutOfSync  Missing        
       Service      dso202-staging  tasktracker-db              OutOfSync  Missing        
       Service      dso202-staging  tasktracker-frontend        OutOfSync  Missing        
apps   Deployment   dso202-staging  tasktracker-backend         OutOfSync  Missing        
apps   Deployment   dso202-staging  tasktracker-frontend        OutOfSync  Missing        
apps   StatefulSet  dso202-staging  tasktracker-db              OutOfSync  Missing        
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
Sync Status:        Synced to main (bc90220)
Health Status:      Healthy

GROUP        KIND         NAMESPACE  NAME                 STATUS  HEALTH   HOOK  MESSAGE
argoproj.io  AppProject   argocd     dso202               Synced                 appproject.argoproj.io/dso202 unchanged
argoproj.io  Application  argocd     sealed-secrets       Synced  Healthy        application.argoproj.io/sealed-secrets unchanged
argoproj.io  Application  argocd     platform-dev         Synced  Healthy        application.argoproj.io/platform-dev unchanged
argoproj.io  Application  argocd     platform-staging     Synced  Healthy        application.argoproj.io/platform-staging unchanged
argoproj.io  Application  argocd     tasktracker-staging  Synced  Missing        application.argoproj.io/tasktracker-staging created
argoproj.io  Application  argocd     tasktracker-dev      Synced  Healthy        application.argoproj.io/tasktracker-dev created
```

The root is Synced and Healthy. Its child `tasktracker-staging` is listed as
`Synced` (the Application object matches `argocd/`), with health `Missing`
(nothing has been deployed). The brief expects the never-synced child to stop
the root being Healthy. On this cluster the root's own health stayed
`Healthy`: Argo CD did not let a child's `Missing` health lower the parent's
health. Only `Degraded` or `Progressing` children did that, as the watch in
5.4 shows (`root Synced Progressing` while `tasktracker-dev` was
Progressing).

**First staging sync (manual):**

```console
$ argocd app sync tasktracker-staging
Name:               argocd/tasktracker-staging
Project:            dso202
Server:             https://kubernetes.default.svc
Namespace:          dso202-staging
URL:                https://localhost:8443/applications/tasktracker-staging
Source:
- Repo:             https://github.com/NamgyelHuk708/dso202-gitops.git
  Target:           v1.0.0
  Path:             charts/tasktracker
  Helm Values:      ../../environments/staging/values.yaml
SyncWindow:         Sync Allowed
Sync Policy:        Manual
Sync Status:        Synced to v1.0.0 (c72c368)
Health Status:      Healthy

Operation:          Sync
Sync Revision:      c72c3681904a98e0de8614f081f32bab1643cf93
Phase:              Succeeded
Start:              2026-11-27 22:51:32 +0600 +06
Finished:           2026-11-27 22:52:50 +0600 +06
Duration:           1m18s
Message:            successfully synced (no more tasks)

GROUP  KIND         NAMESPACE       NAME                        STATUS     HEALTH   HOOK      MESSAGE
       ConfigMap    dso202-staging  tasktracker-frontend-nginx  Synced                        configmap/tasktracker-frontend-nginx created
       ConfigMap    dso202-staging  tasktracker-config          Synced                        configmap/tasktracker-config created
       Service      dso202-staging  tasktracker-frontend        Synced     Healthy            service/tasktracker-frontend created
       Service      dso202-staging  tasktracker-backend         Synced     Healthy            service/tasktracker-backend created
       Service      dso202-staging  tasktracker-db              Synced     Healthy            service/tasktracker-db created
apps   StatefulSet  dso202-staging  tasktracker-db              Synced     Healthy            partitioned roll out complete: 1 new pods have been updated...
apps   Deployment   dso202-staging  tasktracker-backend         Synced     Healthy            deployment.apps/tasktracker-backend created
apps   Deployment   dso202-staging  tasktracker-frontend        Synced     Healthy            deployment.apps/tasktracker-frontend created
batch  Job          dso202-staging  tasktracker-smoke-test      Succeeded  Synced   PostSync  Reached expected number of succeeded pods
```

**After the first staging sync:**

```console
$ kubectl get applications -n argocd
NAME                  SYNC STATUS   HEALTH STATUS
platform-dev          Synced        Healthy
platform-staging      Synced        Healthy
root                  Synced        Healthy
sealed-secrets        Synced        Healthy
tasktracker-dev       Synced        Healthy
tasktracker-staging   Synced        Healthy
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
Sync Status:        Synced to main (bc90220)
Health Status:      Healthy

GROUP        KIND         NAMESPACE  NAME                 STATUS  HEALTH   HOOK  MESSAGE
argoproj.io  AppProject   argocd     dso202               Synced                 appproject.argoproj.io/dso202 unchanged
argoproj.io  Application  argocd     sealed-secrets       Synced  Healthy        application.argoproj.io/sealed-secrets unchanged
argoproj.io  Application  argocd     platform-dev         Synced  Healthy        application.argoproj.io/platform-dev unchanged
argoproj.io  Application  argocd     platform-staging     Synced  Healthy        application.argoproj.io/platform-staging unchanged
argoproj.io  Application  argocd     tasktracker-staging  Synced  Healthy        application.argoproj.io/tasktracker-staging created
argoproj.io  Application  argocd     tasktracker-dev      Synced  Healthy        application.argoproj.io/tasktracker-dev created
```

```console
$ kubectl logs job/tasktracker-smoke-test -n dso202-staging
[{"id":1,"title":"Set up kind cluster","description":"Bring up the local cluster from Practical 1","status":"done","created_at":"2026-11-27T16:52:00.497Z"},{"id":2,"title":"Write namespace manifest","description":"One namespace for all assignment resources","status":"in_progress","created_at":"2026-11-27T16:52:00.497Z"},{"id":3,"title":"Wire ConfigMap and Secret","description":"DB_* and POSTGRES_* must carry matching values","status":"pending","created_at":"2026-11-27T16:52:00.497Z"}]
```

```console
$ kubectl get svc -n dso202-staging
NAME                   TYPE        CLUSTER-IP      EXTERNAL-IP   PORT(S)          AGE
tasktracker-backend    ClusterIP   10.96.173.57    <none>        8080/TCP         89s
tasktracker-db         ClusterIP   None            <none>        5432/TCP         89s
tasktracker-frontend   NodePort    10.96.204.226   <none>        8080:30081/TCP   89s
```

The root is Synced and Healthy, and now every child, including
`tasktracker-staging`, is Healthy. Staging is reached with a port-forward
(NodePort 30081 is deliberately not mapped to the host):

```console
$ kubectl port-forward -n dso202-staging svc/tasktracker-frontend 8081:8080
Forwarding from 127.0.0.1:8081 -> 8080
$ curl -s -o /dev/null -w '%{http_code}\n' http://localhost:8081/
200
$ curl -s http://localhost:8081/api/status
{"status":"ok","db":"connected"}
```

![tasktracker-staging resource tree after the first sync: Healthy, Synced to v1.0.0 (c72c368), auto sync not enabled](screenshots/task5-staging-after-sync.png)

![Applications page: all six Applications Synced and Healthy](screenshots/task5-apps-list.png)

Written answer Q3 is in README.md (draft).


## Task 6

Recorded 2026-11-28 (after the laptop restart: cluster, Argo CD and all six
Applications came back Synced and Healthy; the port-forwards on 8443 and 8081
were started again and admin signed in again).

### 6.1 The reviewer account exists (step 1)

`accounts.reviewer: login` (Listing 4) and the two read rules (Listing 5)
have been live since Task 2. Before step 2, `argocd-secret` had no
`accounts.reviewer.password` key (key names checked, never values), so the
account could not sign in yet.

### 6.2 Password set (step 2)

Set without a prompt; both passwords were supplied inside the command and
never printed:

```console
$ argocd account update-password --account reviewer --current-password <admin> --new-password <reviewer>
Password updated
```

### 6.3 Permission tests as reviewer (step 3)

Signed in under its own context (`--name reviewer`), so the admin context
`localhost:8443` was kept. Port 8443 instead of the brief's 8080 (see the
README's local port note).

```console
$ argocd account list
NAME      ENABLED  CAPABILITIES
admin     true     login
reviewer  true     login
```

```console
$ argocd login localhost:8443 --username reviewer --insecure --name reviewer   # password from $ARGOCD_REVIEWER_PW, not printed
'reviewer:login' logged in successfully
Context 'reviewer' updated
```

```console
$ argocd --argocd-context reviewer app list
NAME                        CLUSTER                         NAMESPACE       PROJECT  STATUS  HEALTH   SYNCPOLICY  CONDITIONS  REPO                                                PATH                TARGET
argocd/tasktracker-dev      https://kubernetes.default.svc  dso202-dev      dso202   Synced  Healthy  Auto-Prune  <none>      https://github.com/NamgyelHuk708/dso202-gitops.git  charts/tasktracker  main
argocd/tasktracker-staging  https://kubernetes.default.svc  dso202-staging  dso202   Synced  Healthy  Manual      <none>      https://github.com/NamgyelHuk708/dso202-gitops.git  charts/tasktracker  v1.0.0
```

```console
$ argocd --argocd-context reviewer account can-i get applications 'dso202/tasktracker-dev'
yes
```

```console
$ argocd --argocd-context reviewer account can-i sync applications 'dso202/tasktracker-dev'
no
```

```console
$ argocd --argocd-context reviewer account can-i get logs 'dso202/tasktracker-dev'
no
```

```console
$ argocd --argocd-context reviewer proj get platform
{"level":"fatal","msg":"rpc error: code = PermissionDenied desc = permission denied: projects, get, platform, sub: reviewer, iat: 2026-11-28T08:14:04Z","time":"2026-11-28T14:14:04+06:00"}
(exit code 20)
```

```console
$ argocd --argocd-context reviewer app sync tasktracker-dev
{"level":"fatal","msg":"rpc error: code = PermissionDenied desc = permission denied: applications, sync, dso202/tasktracker-dev, sub: reviewer, iat: 2026-11-28T08:14:04Z","time":"2026-11-28T14:14:04+06:00"}
(exit code 20)
```

```console
$ argocd context
CURRENT  NAME            SERVER
         localhost:8443  localhost:8443
*        reviewer        localhost:8443
```

| Test | Expected | Result |
|---|---|---|
| `app list` | only tasktracker-dev and tasktracker-staging | ✅ (root, sealed-secrets and platform-* not listed) |
| `can-i get applications` | yes | ✅ yes |
| `can-i sync applications` | no | ✅ no; a real `app sync` → `PermissionDenied` |
| `can-i get logs` | no | ✅ no |
| `proj get platform` | denied | ✅ `PermissionDenied` |

In the UI, signed in as reviewer, **Sync → Synchronize** is refused:

![Reviewer session: "Unable to sync: permission denied: applications, sync, dso202/tasktracker-dev, sub: reviewer"](screenshots/task6-reviewer-sync-denied.png)

### 6.4 Log access granted through a commit (step 4)

`p, reviewer, logs, get, dso202/*, allow` enabled in
`bootstrap/argocd/argocd-rbac-cm-patch.yaml`, committed and pushed in
`67cdd30`. Pushing alone changes nothing, because this ConfigMap belongs to
the hand-applied bootstrap layer, not to the root Application:

```console
$ git push origin main
   2c825b0..67cdd30  main -> main
$ argocd --argocd-context reviewer account can-i get logs 'dso202/tasktracker-dev'   # 75 s after the push
no
```

Then the bootstrap layer was applied again (the Task 6 exception):

```console
$ kubectl apply -k bootstrap/argocd --server-side --force-conflicts
(all other objects: serverside-applied, unchanged)
objects applied: 60

$ kubectl get configmap argocd-rbac-cm -n argocd -o jsonpath='{.data.policy\.csv}' | grep '^p,'
p, reviewer, applications, get, dso202/*, allow
p, reviewer, projects, get, dso202, allow
p, reviewer, logs, get, dso202/*, allow

$ argocd --argocd-context reviewer account can-i get logs 'dso202/tasktracker-dev'
yes
$ argocd --argocd-context reviewer account can-i sync applications 'dso202/tasktracker-dev'
no
```

The account passwords survived the re-apply (`argocd-secret` still has
`admin.password` and `accounts.reviewer.password`; both sessions still
report `Logged In: true`).

### 6.5 Finding: the dso202 whitelist hid every Pod

After step 4, `can-i get logs` answered `yes`, but no Pod could be opened in
the UI, **as admin either**. The application's resource tree held only the
nine objects the chart renders, with no ReplicaSets or Pods, and `argocd app
logs` returned nothing for admin or reviewer, although the backend does log:

```console
$ curl -sk -H "Authorization: Bearer <admin token>" https://localhost:8443/api/v1/applications/tasktracker-dev/resource-tree   # summarised
nodes: 9   (ConfigMap x2, Service x3, Deployment x2, StatefulSet, Job; no child nodes)
$ argocd --argocd-context localhost:8443 app logs tasktracker-dev --kind Deployment --name tasktracker-backend --tail 3
(no output)
$ kubectl logs -n dso202-dev deploy/tasktracker-backend --tail 3
[db] not reachable yet (EAI_AGAIN), retrying in 2000ms
[db] connected
[server] listening on :8080
```

Applications in the `platform` project, which has no namespaced whitelist,
did show their children (`sealed-secrets`: ReplicaSet and Pod;
`platform-dev`: the Secret under the SealedSecret). Argo CD filters an
Application's resource tree through its project's
`namespaceResourceWhitelist`. The Task 3 whitelist named exactly the chart's
kinds, so the ReplicaSets and Pods created by the Deployment, StatefulSet and
Job controllers were hidden. The logs API only serves Pods that are in the
tree.

Fix (commit `b25d078`): `apps/ReplicaSet` and `/Pod` added to
`argocd/projects/dso202.yaml`, with a comment explaining why. The chart still
renders neither kind. Afterwards:

```console
$ kubectl get appproject dso202 -n argocd -o jsonpath='{range .spec.namespaceResourceWhitelist[*]}{.group}/{.kind}{"\n"}{end}'
apps/Deployment
apps/StatefulSet
/Service
/ConfigMap
batch/Job
apps/ReplicaSet
/Pod
$ curl ... /api/v1/applications/tasktracker-dev/resource-tree   # summarised
nodes: 15
  child: Pod tasktracker-backend-584654f6c8-jk6xv <- ReplicaSet
  child: Pod tasktracker-db-0 <- StatefulSet
  child: Pod tasktracker-frontend-d5b8bf677-fzm5n <- ReplicaSet
  child: Pod tasktracker-smoke-test-skzzg <- Job
  child: ReplicaSet tasktracker-backend-584654f6c8 <- Deployment
  child: ReplicaSet tasktracker-frontend-d5b8bf677 <- Deployment
$ kubectl get applications -n argocd
NAME                  SYNC STATUS   HEALTH STATUS
platform-dev          Synced        Healthy
platform-staging      Synced        Healthy
root                  Synced        Healthy
sealed-secrets        Synced        Healthy
tasktracker-dev       Synced        Healthy
tasktracker-staging   Synced        Healthy
```

### 6.6 Reviewer reads Pod logs

```console
$ argocd --argocd-context reviewer app logs tasktracker-dev --kind Deployment --name tasktracker-backend --tail 3
[db] not reachable yet (EAI_AGAIN), retrying in 2000ms
[db] connected
[server] listening on :8080
```

In the UI, signed in as reviewer, the backend Pod's panel now has a **LOGS**
tab:

![Reviewer session: tasktracker-backend Pod, LOGS tab showing "[db] connected" and "[server] listening on :8080"](screenshots/task6-reviewer-logs.png)

### 6.7 CLI back to the admin session (step 5)

```console
$ argocd context localhost:8443
Switched to context 'localhost:8443'
$ argocd context
CURRENT  NAME            SERVER
*        localhost:8443  localhost:8443
         reviewer        localhost:8443
$ argocd account get-user-info | head -2
Logged In: true
Username: admin
```

Written answer Q4 is in README.md (draft).


## Task 7 preparation

Recorded 2026-11-28. The tutor-issued 1.1 images were not published (Task 5,
section 5.0), so the 1.1 release images were built from the 1.0 images, on
the branch `build/release-1.1-images`, merged by pull request. See the
README section "Release images".

### P.1 Inputs

```console
$ docker-credential-desktop list   # Docker Hub entry only (no secrets)
https://index.docker.io/v1/ -> namgyelhuk708
$ docker image inspect sarojsanyasi/dso202-backend:1.0   # summarised
Entrypoint=["docker-entrypoint.sh"] Cmd=["node","src/server.js"] User="app" WorkingDir="/app" Arch=arm64
$ docker image inspect sarojsanyasi/dso202-frontend:1.0   # summarised
Entrypoint=["/docker-entrypoint.sh"] Cmd=null User="nginx" WorkingDir="/" Arch=arm64
$ grep -rn '<h1' /usr/share/nginx/html/   # copied out of the 1.0 frontend image
index.html:23:        <h1>Field&nbsp;Log</h1>
$ grep -n -E "command:|args:" charts/tasktracker/templates/*-deployment.yaml
(none: the chart does not override the image's ENTRYPOINT/CMD)
```

Base images are pinned by digest in the Dockerfiles:
`sarojsanyasi/dso202-frontend@sha256:4edca4c0348606995a1421638711396eff68740cb55700d4ca5bbe38431d825f`,
`sarojsanyasi/dso202-backend@sha256:1fe3f34c8c2dacc9b97312eab10b67e5c44cd42370c0316cec49ee0aef136df4`.

### P.2 Build (linux/arm64)

```console
$ docker buildx build --platform linux/arm64 --load -t namgyelhuk708/dso202-frontend:1.1 release-images/frontend-1.1
#2 DONE 0.0s
#3 [internal] load .dockerignore
#3 DONE 0.1s
#4 [1/2] FROM docker.io/sarojsanyasi/dso202-frontend:1.0@sha256:4edca4c0348606995a1421638711396eff68740cb55700d4ca5bbe38431d825f
#4 DONE 1.0s
#5 [2/2] RUN f=/usr/share/nginx/html/index.html  && grep -q '<h1>Field&nbsp;Log</h1>' "$f"  && sed -i 's#<h1>Field&nbsp;Log</h1>#<h1>Field\&nbsp;Log\&nbsp;v1.1</h1>#' "$f"  && chown nginx:nginx "$f"  && grep -q '<h1>Field&nbsp;Log&nbsp;v1.1</h1>' "$f"
#5 DONE 0.5s
#6 exporting to image
#6 exporting layers 0.1s done
#6 writing image sha256:4a28d44e7ecf82a2912440fcf0b83621829270ecf1792f54631a2bcf1859a1f6 0.0s done
#6 naming to docker.io/namgyelhuk708/dso202-frontend:1.1 0.0s done
#6 DONE 0.2s
rc=0
$ docker buildx build --platform linux/arm64 --load -t namgyelhuk708/dso202-backend:1.1 release-images/backend-1.1
#5 [1/2] FROM docker.io/sarojsanyasi/dso202-backend:1.0@sha256:1fe3f34c8c2dacc9b97312eab10b67e5c44cd42370c0316cec49ee0aef136df4
#4 [internal] load build context
#4 DONE 0.3s
#5 [1/2] FROM docker.io/sarojsanyasi/dso202-backend:1.0@sha256:1fe3f34c8c2dacc9b97312eab10b67e5c44cd42370c0316cec49ee0aef136df4
#5 DONE 0.7s
#6 [2/2] COPY --chmod=0755 config-loader-check.sh /usr/local/bin/config-loader-check.sh
#6 DONE 0.2s
#7 exporting to image
#7 exporting layers 0.1s done
#7 writing image sha256:80d5ff269f9b996d5e8308092abc8a7c67170d42c6d0d94099419db165d9bc68 done
#7 naming to docker.io/namgyelhuk708/dso202-backend:1.1 0.0s done
#7 DONE 0.2s
rc=0
$ docker image inspect namgyelhuk708/dso202-frontend:1.1 namgyelhuk708/dso202-backend:1.1   # summarised
namgyelhuk708/dso202-frontend:1.1  linux/arm64  user="nginx" entrypoint=["/docker-entrypoint.sh"] cmd=null
namgyelhuk708/dso202-backend:1.1  linux/arm64  user="app" entrypoint=["config-loader-check.sh"] cmd=["node","src/server.js"]
```

### P.3 Local tests (Docker only, no cluster change)

Backend 1.1 without the variable, with a wrong value, and with
`CONFIG_LOADER_VERSION=2`. With `2` the application starts; it only waits for
a database, which this local test does not provide. PID 1 is the original
`node src/server.js` as user `app`, so the wrapper hands over with `exec`.

```console
$ docker run --rm --platform linux/arm64 namgyelhuk708/dso202-backend:1.1
[config] FATAL: backend 1.1 requires environment variable CONFIG_LOADER_VERSION=2 (got: '<unset>'); refusing to start
(exit code 1)

$ docker run --rm --platform linux/arm64 -e CONFIG_LOADER_VERSION=1 namgyelhuk708/dso202-backend:1.1
[config] FATAL: backend 1.1 requires environment variable CONFIG_LOADER_VERSION=2 (got: '1'); refusing to start
(exit code 1)

$ docker run -d --name be11-test --platform linux/arm64 -e CONFIG_LOADER_VERSION=2 namgyelhuk708/dso202-backend:1.1
$ docker ps --filter name=be11-test --format "{{.Names}}  {{.Status}}"
be11-test  Up 8 seconds
$ docker top be11-test -o user,args
Error response from daemon: Couldn't find PID field in ps output
$ docker logs be11-test
[db] not reachable yet (ECONNREFUSED), retrying in 2000ms
[db] not reachable yet (ECONNREFUSED), retrying in 2000ms
[db] not reachable yet (ECONNREFUSED), retrying in 2000ms
$ docker exec be11-test sh -c 'id; pwd; tr "\\0" " " < /proc/1/cmdline'
uid=100(app) gid=101(app) groups=101(app)
/app
/usr/bin/qemu-aarch64 /usr/local/bin/node node src/server.js
```

Frontend 1.1 and 1.0 served side by side. The whole page differs in exactly
one line, the header:

```console
$ docker run -d -p 127.0.0.1:18080:8080 namgyelhuk708/dso202-frontend:1.1   # and 1.0 on 18081
$ curl -s http://127.0.0.1:18080/ | grep "<h1>"     # 1.1
        <h1>Field&nbsp;Log&nbsp;v1.1</h1>
$ curl -s http://127.0.0.1:18081/ | grep "<h1>"     # 1.0
        <h1>Field&nbsp;Log</h1>
$ diff <(curl -s http://127.0.0.1:18081/) <(curl -s http://127.0.0.1:18080/)   # whole page, 1.0 vs 1.1
23c23
<         <h1>Field&nbsp;Log</h1>
---
>         <h1>Field&nbsp;Log&nbsp;v1.1</h1>
$ docker exec fe11-test ls -l /usr/share/nginx/html/index.html
-rw-r--r--    1 nginx    nginx         2649 Nov 28 08:31 /usr/share/nginx/html/index.html
```

### P.4 Push and side-load

```console
$ docker push namgyelhuk708/dso202-frontend:1.1
b2848c02ac6f: Mounted from sarojsanyasi/dso202-frontend
1.1: digest: sha256:47eacdcf6eaf1d96b68f1509cee5d6fd9e114b478c04233e4b11b8ddd3c7a4e9 size: 3238
$ docker push namgyelhuk708/dso202-backend:1.1
113c868d88ad: Mounted from sarojsanyasi/dso202-backend
1.1: digest: sha256:b4b26ee940e77a10406326fcaddd95ffd3d7f93a22ec75fd6ba754397a7ca4e8 size: 2403
$ kind load docker-image namgyelhuk708/dso202-frontend:1.1 --name dso202-gitops
Image: "namgyelhuk708/dso202-frontend:1.1" with ID "sha256:4a28d44e7ecf82a2912440fcf0b83621829270ecf1792f54631a2bcf1859a1f6" not yet present on node "dso202-gitops-control-plane", loading...
$ kind load docker-image namgyelhuk708/dso202-backend:1.1 --name dso202-gitops
Image: "namgyelhuk708/dso202-backend:1.1" with ID "sha256:80d5ff269f9b996d5e8308092abc8a7c67170d42c6d0d94099419db165d9bc68" not yet present on node "dso202-gitops-control-plane", loading...
$ docker exec dso202-gitops-control-plane crictl images | grep dso202
docker.io/namgyelhuk708/dso202-backend          1.1                  80d5ff269f9b9       167MB
docker.io/namgyelhuk708/dso202-frontend         1.1                  4a28d44e7ecf8       81MB
docker.io/sarojsanyasi/dso202-backend           1.0                  f0dc44e65e5a2       167MB
docker.io/sarojsanyasi/dso202-db                1.0                  5c64c4cb287f5       294MB
docker.io/sarojsanyasi/dso202-frontend          1.0                  a66ea22384e99       81MB
```


## Task 7 Part A

Recorded 2026-11-28. Every change went through a branch and a pull request,
squash-merged with `gh pr merge --squash --delete-branch`. Times are local
(+06:00); Kubernetes event times are UTC.

### 7A.1 Frontend 1.1 to dev (PR #2)

Branch `release/frontend-1.1`: `images.frontend` set to
`namgyelhuk708/dso202-frontend:1.1` (repository and tag, see README "Release
images") in both `environments/dev/values.yaml` and
`environments/staging/values.yaml`. `helm lint` was clean for both, and the
only rendered difference was the frontend image. Merged at 14:46:10 as
`cdb08cc`.

Dev rolled within a minute, without any manual step. (The timestamped Pod
watch that was running lost its columns to a formatting mistake, so the
sequence below comes from the Kubernetes events, which keep the same
times.)

```console
$ kubectl get events -n dso202-dev --sort-by=.lastTimestamp   # since the merge (14:46:10), frontend and smoke test
LAST SEEN              REASON              OBJECT         NAME                                    MESSAGE
2026-11-28T08:46:27Z   SuccessfulCreate    ReplicaSet     tasktracker-frontend-598ff64f97         Created pod: tasktracker-frontend-598ff64f97-l42zq
2026-11-28T08:46:27Z   ScalingReplicaSet   Deployment     tasktracker-frontend                    Scaled up replica set tasktracker-frontend-598ff64f97 from 0 to 1
2026-11-28T08:46:27Z   Scheduled           Pod            tasktracker-frontend-598ff64f97-l42zq   Successfully assigned dso202-dev/tasktracker-frontend-598ff64f97-l42zq to control-plane
2026-11-28T08:46:28Z   Pulled              Pod            tasktracker-frontend-598ff64f97-l42zq   Container image "namgyelhuk708/dso202-frontend:1.1" already present on machine and can be accessed by 
2026-11-28T08:46:28Z   Created             Pod            tasktracker-frontend-598ff64f97-l42zq   Container created
2026-11-28T08:46:28Z   Started             Pod            tasktracker-frontend-598ff64f97-l42zq   Container started
2026-11-28T08:46:40Z   Killing             Pod            tasktracker-frontend-d5b8bf677-fzm5n    Stopping container frontend
2026-11-28T08:46:40Z   SuccessfulDelete    ReplicaSet     tasktracker-frontend-d5b8bf677          Deleted pod: tasktracker-frontend-d5b8bf677-fzm5n
2026-11-28T08:46:40Z   ScalingReplicaSet   Deployment     tasktracker-frontend                    Scaled down replica set tasktracker-frontend-d5b8bf677 from 1 to 0
2026-11-28T08:46:40Z   Scheduled           Pod            tasktracker-smoke-test-2v87r            Successfully assigned dso202-dev/tasktracker-smoke-test-2v87r to control-plane
2026-11-28T08:46:40Z   SuccessfulCreate    Job            tasktracker-smoke-test                  Created pod: tasktracker-smoke-test-2v87r
2026-11-28T08:46:43Z   Pulled              Pod            tasktracker-smoke-test-2v87r            Container image "busybox:1.37" already present on machine and can be accessed by the pod
2026-11-28T08:46:43Z   Created             Pod            tasktracker-smoke-test-2v87r            Container created
2026-11-28T08:46:43Z   Started             Pod            tasktracker-smoke-test-2v87r            Container started
2026-11-28T08:46:46Z   Completed           Job            tasktracker-smoke-test                  Job completed
```

```console
$ kubectl get rs -n dso202-dev -l app.kubernetes.io/component=frontend -o custom-columns=NAME:.metadata.name,DESIRED:.spec.replicas,READY:.status.readyReplicas,IMAGE:.spec.template.spec.containers[0].image
NAME                              DESIRED   READY    IMAGE
tasktracker-frontend-598ff64f97   1         1        namgyelhuk708/dso202-frontend:1.1
tasktracker-frontend-d5b8bf677    0         <none>   sarojsanyasi/dso202-frontend:1.0
```

```console
$ kubectl get pods -n dso202-dev -o custom-columns=NAME:.metadata.name,STATUS:.status.phase,IMAGE:.spec.containers[0].image,CREATED:.metadata.creationTimestamp
NAME                                    STATUS      IMAGE                               CREATED
tasktracker-backend-584654f6c8-jk6xv    Running     sarojsanyasi/dso202-backend:1.0     2026-11-27T16:50:21Z
tasktracker-db-0                        Running     sarojsanyasi/dso202-db:1.0          2026-11-27T16:49:54Z
tasktracker-frontend-598ff64f97-l42zq   Running     namgyelhuk708/dso202-frontend:1.1   2026-11-28T08:46:27Z
tasktracker-smoke-test-2v87r            Succeeded   busybox:1.37                        2026-11-28T08:46:40Z
```

| Time (local) | Step |
|---|---|
| 14:46:10 | PR #2 merged (`cdb08cc`) |
| 14:46:27 | new frontend Pod created, image `namgyelhuk708/dso202-frontend:1.1` |
| 14:46:40 | new Pod ready; old 1.0 Pod stopped; PostSync smoke test starts |
| 14:46:46 | smoke-test Job completed; sync recorded in history |

```console
$ kubectl get job -n dso202-dev
NAME                     STATUS     COMPLETIONS   DURATION   AGE
tasktracker-smoke-test   Complete   1/1           6s         33s
```

```console
$ kubectl logs job/tasktracker-smoke-test -n dso202-dev
[{"id":1,"title":"Set up kind cluster","description":"Bring up the local cluster from Practical 1","status":"done","created_at":"2026-11-27T16:50:22.853Z"},{"id":2,"title":"Write namespace manifest","description":"One namespace for all assignment resources","status":"in_progress","created_at":"2026-11-27T16:50:22.853Z"},{"id":3,"title":"Wire ConfigMap and Secret","description":"DB_* and POSTGRES_* must carry matching values","status":"pending","created_at":"2026-11-27T16:50:22.853Z"}]
```

```console
$ argocd app get tasktracker-dev
Name:               argocd/tasktracker-dev
Project:            dso202
Server:             https://kubernetes.default.svc
Namespace:          dso202-dev
URL:                https://localhost:8443/applications/tasktracker-dev
Source:
- Repo:             https://github.com/NamgyelHuk708/dso202-gitops.git
  Target:           main
  Path:             charts/tasktracker
  Helm Values:      ../../environments/dev/values.yaml
SyncWindow:         Sync Allowed
Sync Policy:        Automated (Prune)
Sync Status:        Synced to main (cdb08cc)
Health Status:      Healthy

GROUP  KIND         NAMESPACE   NAME                        STATUS     HEALTH   HOOK      MESSAGE
       ConfigMap    dso202-dev  tasktracker-config          Synced                        configmap/tasktracker-config unchanged
       ConfigMap    dso202-dev  tasktracker-frontend-nginx  Synced                        configmap/tasktracker-frontend-nginx unchanged
       Service      dso202-dev  tasktracker-backend         Synced     Healthy            service/tasktracker-backend unchanged
       Service      dso202-dev  tasktracker-frontend        Synced     Healthy            service/tasktracker-frontend unchanged
       Service      dso202-dev  tasktracker-db              Synced     Healthy            service/tasktracker-db unchanged
apps   StatefulSet  dso202-dev  tasktracker-db              Synced     Healthy            partitioned roll out complete: 1 new pods have been updated...
apps   Deployment   dso202-dev  tasktracker-backend         Synced     Healthy            deployment.apps/tasktracker-backend unchanged
apps   Deployment   dso202-dev  tasktracker-frontend        Synced     Healthy            deployment.apps/tasktracker-frontend configured
batch  Job          dso202-dev  tasktracker-smoke-test      Succeeded  Synced   PostSync  Reached expected number of succeeded pods
```

```console
$ argocd app history tasktracker-dev
SOURCE  https://github.com/NamgyelHuk708/dso202-gitops.git
ID      DATE                           REVISION
0       2026-11-27 22:51:02 +0600 +06  main (bc90220)
1       2026-11-28 14:46:46 +0600 +06  main (cdb08cc)
```

```console
$ argocd app get tasktracker-staging
Name:               argocd/tasktracker-staging
Project:            dso202
Server:             https://kubernetes.default.svc
Namespace:          dso202-staging
URL:                https://localhost:8443/applications/tasktracker-staging
Source:
- Repo:             https://github.com/NamgyelHuk708/dso202-gitops.git
  Target:           v1.0.0
  Path:             charts/tasktracker
  Helm Values:      ../../environments/staging/values.yaml
SyncWindow:         Sync Allowed
Sync Policy:        Manual
Sync Status:        Synced to v1.0.0 (c72c368)
Health Status:      Healthy

GROUP  KIND         NAMESPACE       NAME                        STATUS     HEALTH   HOOK      MESSAGE
       ConfigMap    dso202-staging  tasktracker-frontend-nginx  Synced                        configmap/tasktracker-frontend-nginx created
       ConfigMap    dso202-staging  tasktracker-config          Synced                        configmap/tasktracker-config created
       Service      dso202-staging  tasktracker-frontend        Synced     Healthy            service/tasktracker-frontend created
       Service      dso202-staging  tasktracker-backend         Synced     Healthy            service/tasktracker-backend created
       Service      dso202-staging  tasktracker-db              Synced     Healthy            service/tasktracker-db created
apps   StatefulSet  dso202-staging  tasktracker-db              Synced     Healthy            partitioned roll out complete: 1 new pods have been updated...
apps   Deployment   dso202-staging  tasktracker-backend         Synced     Healthy            deployment.apps/tasktracker-backend created
apps   Deployment   dso202-staging  tasktracker-frontend        Synced     Healthy            deployment.apps/tasktracker-frontend created
batch  Job          dso202-staging  tasktracker-smoke-test      Succeeded  Synced   PostSync  Reached expected number of succeeded pods
```

```console
$ kubectl get deploy tasktracker-frontend -n dso202-staging -o jsonpath='{.spec.template.spec.containers[0].image}{"\n"}'
sarojsanyasi/dso202-frontend:1.0
```

The dev history has a new entry, `1  main (cdb08cc)`. Staging's values file
changed in Git, but staging still runs `sarojsanyasi/dso202-frontend:1.0`
because it reads the tag `v1.0.0`.

Headers, by Playwright:

```console
http://localhost:30080/ -> h1 = "Field Log v1.1", status pill = "BACKEND + DB ONLINE"
http://localhost:8081/ -> h1 = "Field Log", status pill = "BACKEND + DB ONLINE"
```

![Dev at http://localhost:30080 after PR #2: header "Field Log v1.1"](screenshots/task7-dev-frontend-1.1.png)

![Staging at http://localhost:8081 after PR #2: header still "Field Log" (1.0)](screenshots/task7-staging-still-1.0.png)

### 7A.2 Tag v1.1.0

```console
$ git checkout main && git pull
cdb08cc Release frontend 1.1 to dev (staging stays on v1.0.0) (#2)
$ git tag -a v1.1.0 -m "Release: frontend 1.1"
$ git push origin v1.1.0
 * [new tag]         v1.1.0 -> v1.1.0
$ git ls-remote --tags origin
ec20e5dfbac5ebfc49d18e887bc35855f3d77140	refs/tags/v1.0.0
c72c3681904a98e0de8614f081f32bab1643cf93	refs/tags/v1.0.0^{}
ff561ed15af20cec43ed09d94995c3789102f32f	refs/tags/v1.1.0
cdb08cc64fad52066f92eb6886051911eda8898f	refs/tags/v1.1.0^{}
$ git show v1.1.0:environments/staging/values.yaml | grep -A6 "  frontend:"
    # Release 1.1 (Task 7, Part A). The tutor-issued 1.1 tag was never
    # images"): the repository changes together with the tag.
    repository: namgyelhuk708/dso202-frontend
    tag: "1.1"
```

`v1.1.0` points at `cdb08cc`, the commit dev has been running since 14:46.

### 7A.3 Promotion PR (#3) and staging OutOfSync

Branch `promote/staging-v1.1.0`: `targetRevision: v1.0.0` → `v1.1.0` in
`argocd/applications/tasktracker-staging.yaml`. Merged at 14:47:52 as
`dbec60f`. The root applied it to the staging Application by 14:48:18. Staging
became **OutOfSync** (only the frontend Deployment differs) but deployed
nothing, because it has no automated sync:

```console
$ kubectl get applications -n argocd
NAME                  SYNC STATUS   HEALTH STATUS
platform-dev          Synced        Healthy
platform-staging      Synced        Healthy
root                  Synced        Healthy
sealed-secrets        Synced        Healthy
tasktracker-dev       Synced        Healthy
tasktracker-staging   OutOfSync     Healthy
```

```console
$ argocd app get tasktracker-staging
Name:               argocd/tasktracker-staging
Project:            dso202
Server:             https://kubernetes.default.svc
Namespace:          dso202-staging
URL:                https://localhost:8443/applications/tasktracker-staging
Source:
- Repo:             https://github.com/NamgyelHuk708/dso202-gitops.git
  Target:           v1.1.0
  Path:             charts/tasktracker
  Helm Values:      ../../environments/staging/values.yaml
SyncWindow:         Sync Allowed
Sync Policy:        Manual
Sync Status:        OutOfSync from v1.1.0 (cdb08cc)
Health Status:      Healthy

GROUP  KIND         NAMESPACE       NAME                        STATUS     HEALTH   HOOK      MESSAGE
       ConfigMap    dso202-staging  tasktracker-frontend-nginx  Synced                        configmap/tasktracker-frontend-nginx created
       ConfigMap    dso202-staging  tasktracker-config          Synced                        configmap/tasktracker-config created
       Service      dso202-staging  tasktracker-frontend        Synced     Healthy            service/tasktracker-frontend created
       Service      dso202-staging  tasktracker-backend         Synced     Healthy            service/tasktracker-backend created
       Service      dso202-staging  tasktracker-db              Synced     Healthy            service/tasktracker-db created
apps   StatefulSet  dso202-staging  tasktracker-db              Synced     Healthy            partitioned roll out complete: 1 new pods have been updated...
apps   Deployment   dso202-staging  tasktracker-backend         Synced     Healthy            deployment.apps/tasktracker-backend created
apps   Deployment   dso202-staging  tasktracker-frontend        OutOfSync  Healthy            deployment.apps/tasktracker-frontend created
batch  Job          dso202-staging  tasktracker-smoke-test      Succeeded  Synced   PostSync  Reached expected number of succeeded pods
```

```console
$ kubectl get deploy tasktracker-frontend -n dso202-staging -o jsonpath='{.spec.template.spec.containers[0].image}{"\n"}'
sarojsanyasi/dso202-frontend:1.0
```

```console
$ curl -s http://localhost:8081/ | grep '<h1>'
        <h1>Field&nbsp;Log</h1>
```

![Argo CD: tasktracker-staging OutOfSync from v1.1.0 (cdb08cc), auto sync not enabled, last sync still c72c368](screenshots/task7-staging-outofsync.png)

![Staging at http://localhost:8081 while OutOfSync: header still "Field Log"](screenshots/task7-staging-outofsync-still-1.0.png)

### 7A.4 Manual sync of staging

```console
$ argocd app sync tasktracker-staging
Name:               argocd/tasktracker-staging
Project:            dso202
Server:             https://kubernetes.default.svc
Namespace:          dso202-staging
URL:                https://localhost:8443/applications/tasktracker-staging
Source:
- Repo:             https://github.com/NamgyelHuk708/dso202-gitops.git
  Target:           v1.1.0
  Path:             charts/tasktracker
  Helm Values:      ../../environments/staging/values.yaml
SyncWindow:         Sync Allowed
Sync Policy:        Manual
Sync Status:        Synced to v1.1.0 (cdb08cc)
Health Status:      Healthy

Operation:          Sync
Sync Revision:      cdb08cc64fad52066f92eb6886051911eda8898f
Phase:              Succeeded
Start:              2026-11-28 14:48:55 +0600 +06
Finished:           2026-11-28 14:49:17 +0600 +06
Duration:           22s
Message:            successfully synced (no more tasks)

GROUP  KIND         NAMESPACE       NAME                        STATUS     HEALTH   HOOK      MESSAGE
       ConfigMap    dso202-staging  tasktracker-config          Synced                        configmap/tasktracker-config unchanged
       ConfigMap    dso202-staging  tasktracker-frontend-nginx  Synced                        configmap/tasktracker-frontend-nginx unchanged
       Service      dso202-staging  tasktracker-frontend        Synced     Healthy            service/tasktracker-frontend unchanged
       Service      dso202-staging  tasktracker-db              Synced     Healthy            service/tasktracker-db unchanged
       Service      dso202-staging  tasktracker-backend         Synced     Healthy            service/tasktracker-backend unchanged
apps   StatefulSet  dso202-staging  tasktracker-db              Synced     Healthy            partitioned roll out complete: 1 new pods have been updated...
apps   Deployment   dso202-staging  tasktracker-backend         Synced     Healthy            deployment.apps/tasktracker-backend unchanged
apps   Deployment   dso202-staging  tasktracker-frontend        Synced     Healthy            deployment.apps/tasktracker-frontend configured
batch  Job          dso202-staging  tasktracker-smoke-test      Succeeded  Synced   PostSync  Reached expected number of succeeded pods
```

The staging port-forward (`kubectl port-forward svc/tasktracker-frontend
8081:8080`) dropped when the old Pod was replaced (`error: lost connection
to pod`). A port-forward to a Service attaches to one Pod, so it was started
again. Afterwards:

```console
$ kubectl get applications -n argocd
NAME                  SYNC STATUS   HEALTH STATUS
platform-dev          Synced        Healthy
platform-staging      Synced        Healthy
root                  Synced        Healthy
sealed-secrets        Synced        Healthy
tasktracker-dev       Synced        Healthy
tasktracker-staging   Synced        Healthy
```

```console
$ argocd app get tasktracker-staging
Name:               argocd/tasktracker-staging
Project:            dso202
Server:             https://kubernetes.default.svc
Namespace:          dso202-staging
URL:                https://localhost:8443/applications/tasktracker-staging
Source:
- Repo:             https://github.com/NamgyelHuk708/dso202-gitops.git
  Target:           v1.1.0
  Path:             charts/tasktracker
  Helm Values:      ../../environments/staging/values.yaml
SyncWindow:         Sync Allowed
Sync Policy:        Manual
Sync Status:        Synced to v1.1.0 (cdb08cc)
Health Status:      Healthy

GROUP  KIND         NAMESPACE       NAME                        STATUS     HEALTH   HOOK      MESSAGE
       ConfigMap    dso202-staging  tasktracker-config          Synced                        configmap/tasktracker-config unchanged
       ConfigMap    dso202-staging  tasktracker-frontend-nginx  Synced                        configmap/tasktracker-frontend-nginx unchanged
       Service      dso202-staging  tasktracker-frontend        Synced     Healthy            service/tasktracker-frontend unchanged
       Service      dso202-staging  tasktracker-db              Synced     Healthy            service/tasktracker-db unchanged
       Service      dso202-staging  tasktracker-backend         Synced     Healthy            service/tasktracker-backend unchanged
apps   StatefulSet  dso202-staging  tasktracker-db              Synced     Healthy            partitioned roll out complete: 1 new pods have been updated...
apps   Deployment   dso202-staging  tasktracker-backend         Synced     Healthy            deployment.apps/tasktracker-backend unchanged
apps   Deployment   dso202-staging  tasktracker-frontend        Synced     Healthy            deployment.apps/tasktracker-frontend configured
batch  Job          dso202-staging  tasktracker-smoke-test      Succeeded  Synced   PostSync  Reached expected number of succeeded pods
```

```console
$ argocd app history tasktracker-staging
SOURCE  https://github.com/NamgyelHuk708/dso202-gitops.git
ID      DATE                           REVISION
0       2026-11-27 22:52:50 +0600 +06  v1.0.0 (c72c368)
1       2026-11-28 14:49:17 +0600 +06  v1.1.0 (cdb08cc)
```

```console
$ kubectl logs job/tasktracker-smoke-test -n dso202-staging
[{"id":1,"title":"Set up kind cluster","description":"Bring up the local cluster from Practical 1","status":"done","created_at":"2026-11-27T16:52:00.497Z"},{"id":2,"title":"Write namespace manifest","description":"One namespace for all assignment resources","status":"in_progress","created_at":"2026-11-27T16:52:00.497Z"},{"id":3,"title":"Wire ConfigMap and Secret","description":"DB_* and POSTGRES_* must carry matching values","status":"pending","created_at":"2026-11-27T16:52:00.497Z"}]
```

```console
$ kubectl get deploy -n dso202-staging -o custom-columns=NAME:.metadata.name,IMAGE:.spec.template.spec.containers[0].image
NAME                   IMAGE
tasktracker-backend    sarojsanyasi/dso202-backend:1.0
tasktracker-frontend   namgyelhuk708/dso202-frontend:1.1
```

```console
$ curl -s http://localhost:8081/ | grep '<h1>'
        <h1>Field&nbsp;Log&nbsp;v1.1</h1>
```

```console
$ curl -s http://localhost:30080/ | grep '<h1>'
        <h1>Field&nbsp;Log&nbsp;v1.1</h1>
```

```console
http://localhost:8081/ -> h1 = "Field Log v1.1", status pill = "BACKEND + DB ONLINE"
```

![Staging at http://localhost:8081 after the sync: header "Field Log v1.1"](screenshots/task7-staging-frontend-1.1.png)

### 7A.5 Pull requests so far

```console
$ gh pr list --state all
#3  MERGED  promote: staging to v1.1.0  [promote/staging-v1.1.0]  merged 2026-11-28T08:47:54Z  -> dbec60f
#2  MERGED  release: frontend 1.1  [release/frontend-1.1]  merged 2026-11-28T08:46:12Z  -> cdb08cc
#1  MERGED  build: add release 1.1 images  [build/release-1.1-images]  merged 2026-11-28T08:34:54Z  -> c99df98
```


## Task 7 Part B

Recorded 2026-11-28. Every change went through a branch and a pull request,
squash-merged with `gh pr merge --squash --delete-branch`. Times are local
(+06:00). A timestamped `kubectl get pods -n dso202-dev -w` and
`kubectl get applications -n argocd -w` ran for the whole of Part B.

### 7B.1 Backend 1.1 released (PR #5), the bad commit

Branch `release/backend-1.1`: `images.backend` set to
`namgyelhuk708/dso202-backend:1.1` (repository and tag) in both values files.
`helm lint` was clean. Merged at 14:53:10.

**Bad commit: `bbadb35` (`bbadb35c731d96026c273a121c3746f6998975e9`)**, the squash commit of PR #5 on
`main`. Staging was unaffected: it reads the tag `v1.1.0`.

### 7B.2 Observation, without intervening (14:53:10 to 14:56:30)

Pods (watch, backend and smoke test only, repeated lines removed):

```console
14:52:55  EVENT   NAME                                    PHASE       READY   RESTARTS   WAITING   IMAGE
14:52:55  ADDED   tasktracker-backend-584654f6c8-jk6xv    Running     true    1          <none>    sarojsanyasi/dso202-backend:1.0
14:52:55  ADDED   tasktracker-smoke-test-2v87r            Succeeded   false   0          <none>    busybox:1.37
14:53:25  ADDED   tasktracker-backend-557f7d994-xwh24     Pending     <none>   <none>     <none>    namgyelhuk708/dso202-backend:1.1
14:53:25  MODIFIED   tasktracker-backend-557f7d994-xwh24     Pending     false    0          ContainerCreating   namgyelhuk708/dso202-backend:1.1
14:53:25  MODIFIED   tasktracker-backend-557f7d994-xwh24     Running     false    0          <none>              namgyelhuk708/dso202-backend:1.1
14:53:26  MODIFIED   tasktracker-backend-557f7d994-xwh24     Running     false    1          <none>              namgyelhuk708/dso202-backend:1.1
14:53:28  MODIFIED   tasktracker-backend-557f7d994-xwh24     Running     false    1          CrashLoopBackOff    namgyelhuk708/dso202-backend:1.1
14:53:39  MODIFIED   tasktracker-backend-557f7d994-xwh24     Running     false    2          <none>              namgyelhuk708/dso202-backend:1.1
14:53:41  MODIFIED   tasktracker-backend-557f7d994-xwh24     Running     false    2          CrashLoopBackOff    namgyelhuk708/dso202-backend:1.1
14:54:02  MODIFIED   tasktracker-backend-557f7d994-xwh24     Running     false    3          <none>              namgyelhuk708/dso202-backend:1.1
14:54:04  MODIFIED   tasktracker-backend-557f7d994-xwh24     Running     false    3          CrashLoopBackOff    namgyelhuk708/dso202-backend:1.1
14:54:43  MODIFIED   tasktracker-backend-557f7d994-xwh24     Running     false    4          <none>              namgyelhuk708/dso202-backend:1.1
14:54:44  MODIFIED   tasktracker-backend-557f7d994-xwh24     Running     false    4          CrashLoopBackOff    namgyelhuk708/dso202-backend:1.1
14:56:10  MODIFIED   tasktracker-backend-557f7d994-xwh24     Running     false    5          <none>              namgyelhuk708/dso202-backend:1.1
14:56:12  MODIFIED   tasktracker-backend-557f7d994-xwh24     Running     false    5          CrashLoopBackOff    namgyelhuk708/dso202-backend:1.1
```

Applications (watch):

```console
14:52:55  root                  Synced        Healthy
14:52:55  tasktracker-dev       Synced        Healthy
14:53:22  tasktracker-dev       OutOfSync     Healthy
14:53:25  tasktracker-dev       Synced        Progressing
14:53:25  root                  Synced        Progressing
14:55:26  tasktracker-dev       Synced        Degraded
14:55:26  root                  Synced        Degraded
```

The frontend was probed every 10 s during the incident:

```console
14:53:33  page=200  api/status={"status":"ok","db":"connected"}
...
14:57:14  page=200  api/status={"status":"ok","db":"connected"}
14:57:24  page=200  api/status={"status":"ok","db":"connected"}
```

(all 24 probes: `page=200`, `{"status":"ok","db":"connected"}`)

State at 14:56:30, after more than 3 minutes:

```console
$ kubectl get pods -n dso202-dev
NAME                                    READY   STATUS             RESTARTS      AGE
tasktracker-backend-557f7d994-xwh24     0/1     CrashLoopBackOff   5 (38s ago)   3m23s
tasktracker-backend-584654f6c8-jk6xv    1/1     Running            1 (48m ago)   16h
tasktracker-db-0                        1/1     Running            1 (48m ago)   16h
tasktracker-frontend-598ff64f97-l42zq   1/1     Running            0             10m
tasktracker-smoke-test-2v87r            0/1     Completed          0             10m
```

```console
$ kubectl get applications -n argocd
NAME                  SYNC STATUS   HEALTH STATUS
platform-dev          Synced        Healthy
platform-staging      Synced        Healthy
root                  Synced        Degraded
sealed-secrets        Synced        Healthy
tasktracker-dev       Synced        Degraded
tasktracker-staging   Synced        Healthy
```

```console
$ argocd app get tasktracker-dev
Name:               argocd/tasktracker-dev
Project:            dso202
Server:             https://kubernetes.default.svc
Namespace:          dso202-dev
URL:                https://localhost:8443/applications/tasktracker-dev
Source:
- Repo:             https://github.com/NamgyelHuk708/dso202-gitops.git
  Target:           main
  Path:             charts/tasktracker
  Helm Values:      ../../environments/dev/values.yaml
SyncWindow:         Sync Allowed
Sync Policy:        Automated (Prune)
Sync Status:        Synced to main (bbadb35)
Health Status:      Degraded

GROUP  KIND         NAMESPACE   NAME                        STATUS  HEALTH    HOOK  MESSAGE
       ConfigMap    dso202-dev  tasktracker-config          Synced                  configmap/tasktracker-config unchanged
       ConfigMap    dso202-dev  tasktracker-frontend-nginx  Synced                  configmap/tasktracker-frontend-nginx unchanged
       Service      dso202-dev  tasktracker-backend         Synced  Healthy         service/tasktracker-backend unchanged
       Service      dso202-dev  tasktracker-frontend        Synced  Healthy         service/tasktracker-frontend unchanged
       Service      dso202-dev  tasktracker-db              Synced  Healthy         service/tasktracker-db unchanged
apps   StatefulSet  dso202-dev  tasktracker-db              Synced  Healthy         partitioned roll out complete: 1 new pods have been updated...
apps   Deployment   dso202-dev  tasktracker-backend         Synced  Degraded        Deployment "tasktracker-backend" exceeded its progress deadline
apps   Deployment   dso202-dev  tasktracker-frontend        Synced  Healthy         
batch  Job          dso202-dev  tasktracker-smoke-test              Healthy         
```

```console
$ kubectl get deploy tasktracker-backend -n dso202-dev -o jsonpath='{range .status.conditions[*]}{.type}={.status} {.reason}: {.message}{"\n"}{end}'
Available=True MinimumReplicasAvailable: Deployment has minimum availability.
Progressing=False ProgressDeadlineExceeded: ReplicaSet "tasktracker-backend-557f7d994" has timed out progressing.
```

```console
$ kubectl get job tasktracker-smoke-test -n dso202-dev -o jsonpath='{.metadata.creationTimestamp}{"  "}{.status.completionTime}{"\n"}'
2026-11-28T08:46:40Z  2026-11-28T08:46:46Z
```

```console
$ curl -s -o /dev/null -w '%{http_code}\n' http://localhost:30080/
200
```

```console
$ curl -s http://localhost:30080/api/tasks | head -c 120; echo
[{"id":1,"title":"Set up kind cluster","description":"Bring up the local cluster from Practical 1","status":"done","crea
```

| Question | Observation |
|---|---|
| New backend Pod | `tasktracker-backend-557f7d994-xwh24` (1.1): CrashLoopBackOff, never Ready, 5 restarts in 3 min |
| Old backend Pod | `tasktracker-backend-584654f6c8-jk6xv` (1.0): Running and Ready throughout; the rolling update never removes it, because the new Pod never becomes Ready |
| Sync status / health | `Synced` to `bbadb35` from 14:53:25; `Progressing` until 14:55:26, then **`Degraded`** (121 s, `progressDeadlineSeconds: 120`, `ProgressDeadlineExceeded`). The root reports `Degraded` too (Listing 4 health check). |
| Smoke test | **Did not run.** The Job is still the one from 14:46:40 (Part A). The sync waits for wave 1 (backend) to become Healthy, so wave 2 and the PostSync hook are never reached, and the sync operation retries ("one or more synchronization tasks completed unsuccessfully. Retrying attempt #3"). |
| localhost:30080 | **Still responds**: HTTP 200 and `db: connected` on every probe, because the old 1.0 backend Pod keeps serving behind the Service |

![tasktracker-dev Degraded, Synced to main (bbadb35); backend Deployment Degraded; last sync still retrying](screenshots/task7-dev-degraded.png)

### 7B.3 Diagnosis with kubectl

```console
$ kubectl get pods -n dso202-dev
NAME                                    READY   STATUS             RESTARTS      AGE
tasktracker-backend-557f7d994-xwh24     0/1     CrashLoopBackOff   5 (55s ago)   3m40s
tasktracker-backend-584654f6c8-jk6xv    1/1     Running            1 (48m ago)   16h
tasktracker-db-0                        1/1     Running            1 (48m ago)   16h
tasktracker-frontend-598ff64f97-l42zq   1/1     Running            0             10m
tasktracker-smoke-test-2v87r            0/1     Completed          0             10m
```

```console
$ kubectl describe pod tasktracker-backend-557f7d994-xwh24 -n dso202-dev
Name:             tasktracker-backend-557f7d994-xwh24
Namespace:        dso202-dev
Priority:         0
Service Account:  default
Node:             control-plane/172.26.0.2
Start Time:       Sat, 28 Nov 2026 14:53:25 +0600
Labels:           app.kubernetes.io/component=backend
                  app.kubernetes.io/environment=dev
                  app.kubernetes.io/instance=tasktracker
                  app.kubernetes.io/managed-by=Helm
                  app.kubernetes.io/name=tasktracker
                  app.kubernetes.io/part-of=tasktracker
                  app.kubernetes.io/version=1.0
                  helm.sh/chart=tasktracker-0.2.0
                  pod-template-hash=557f7d994
Annotations:      checksum/config: 5d878f4377332586edb1814dbb87831d1b98b8a7b3773727711918391841f57d
Status:           Running
IP:               10.244.0.23
IPs:
  IP:           10.244.0.23
Controlled By:  ReplicaSet/tasktracker-backend-557f7d994
Containers:
  backend:
    Container ID:   containerd://5e7ed9f8ba2d91ba5683362195ed96e9a6a63724295746f7ec715178e24250bd
    Image:          namgyelhuk708/dso202-backend:1.1
    Image ID:       sha256:80d5ff269f9b996d5e8308092abc8a7c67170d42c6d0d94099419db165d9bc68
    Port:           8080/TCP (http)
    Host Port:      0/TCP (http)
    State:          Waiting
      Reason:       CrashLoopBackOff
    Last State:     Terminated
      Reason:       Error
      Exit Code:    1
      Started:      Sat, 28 Nov 2026 14:56:10 +0600
      Finished:     Sat, 28 Nov 2026 14:56:10 +0600
    Ready:          False
    Restart Count:  5
    Limits:
      cpu:     300m
      memory:  256Mi
    Requests:
      cpu:      100m
      memory:   128Mi
    Readiness:  http-get http://:http/api/status delay=10s timeout=5s period=10s successThreshold=1 failureThreshold=3
    Environment Variables from:
      tasktracker-config       ConfigMap  Optional: false
      tasktracker-credentials  Secret     Optional: false
    Environment:               <none>
    Mounts:
      /var/run/secrets/kubernetes.io/serviceaccount from kube-api-access-94zwd (ro)
Conditions:
  Type                        Status
  PodReadyToStartContainers   True 
  Initialized                 True 
  Ready                       False 
  ContainersReady             False 
  PodScheduled                True 
Volumes:
  kube-api-access-94zwd:
    Type:                    Projected (a volume that contains injected data from multiple sources)
    TokenExpirationSeconds:  3607
    ConfigMapName:           kube-root-ca.crt
    Optional:                false
    DownwardAPI:             true
QoS Class:                   Burstable
Node-Selectors:              <none>
Tolerations:                 node.kubernetes.io/not-ready:NoExecute op=Exists for 300s
                             node.kubernetes.io/unreachable:NoExecute op=Exists for 300s
Events:
  Type     Reason     Age                   From               Message
  ----     ------     ----                  ----               -------
  Normal   Scheduled  3m40s                 default-scheduler  Successfully assigned dso202-dev/tasktracker-backend-557f7d994-xwh24 to control-plane
  Normal   Pulled     55s (x6 over 3m40s)   kubelet            spec.containers{backend}: Container image "namgyelhuk708/dso202-backend:1.1" already present on machine and can be accessed by the pod
  Normal   Created    55s (x6 over 3m40s)   kubelet            spec.containers{backend}: Container created
  Normal   Started    55s (x6 over 3m40s)   kubelet            spec.containers{backend}: Container started
  Warning  BackOff    53s (x10 over 3m38s)  kubelet            spec.containers{backend}: Back-off restarting failed container backend in pod tasktracker-backend-557f7d994-xwh24_dso202-dev(8c1028a0-d6d7-453f-bb29-ae9cec5fc4c3)
```

```console
$ kubectl logs tasktracker-backend-557f7d994-xwh24 -n dso202-dev
[config] FATAL: backend 1.1 requires environment variable CONFIG_LOADER_VERSION=2 (got: '<unset>'); refusing to start

$ kubectl logs tasktracker-backend-557f7d994-xwh24 -n dso202-dev --previous
[config] FATAL: backend 1.1 requires environment variable CONFIG_LOADER_VERSION=2 (got: '<unset>'); refusing to start
```

**The log line:**

```text
[config] FATAL: backend 1.1 requires environment variable CONFIG_LOADER_VERSION=2 (got: '<unset>'); refusing to start
```

The container exits with code 1 at start-up. `Environment: <none>` in the
describe output confirms that no such variable is set (only the ConfigMap and
Secret are loaded through `envFrom`).

### 7B.4 Argo CD rollback is refused

```console
$ argocd app history tasktracker-dev
SOURCE  https://github.com/NamgyelHuk708/dso202-gitops.git
ID      DATE                           REVISION
0       2026-11-27 22:51:02 +0600 +06  main (bc90220)
1       2026-11-28 14:46:46 +0600 +06  main (cdb08cc)

$ argocd app rollback tasktracker-dev
{"level":"fatal","msg":"rpc error: code = FailedPrecondition desc = rollback cannot be initiated when auto-sync is enabled","time":"2026-11-28T14:57:12+06:00"}
(exit code 20)
```

`bbadb35` has no history entry, because that sync never succeeded. Nothing
changed in the cluster.

### 7B.5 Recovery through Git: revert (PR #6)

```console
$ git checkout -b revert/backend-1.1
$ git revert --no-edit bbadb35
[revert/backend-1.1 4a31dc5] Revert "Release backend 1.1 to dev (staging stays on v1.1.0) (#5)"
 Date: Sat Nov 28 14:57:20 2026 +0600
 2 files changed, 2 insertions(+), 8 deletions(-)
$ git show --stat HEAD
4a31dc5 Revert "Release backend 1.1 to dev (staging stays on v1.1.0) (#5)"

This reverts commit bbadb35c731d96026c273a121c3746f6998975e9.


 environments/dev/values.yaml     | 5 +----
 environments/staging/values.yaml | 5 +----
 2 files changed, 2 insertions(+), 8 deletions(-)
$ git push -u origin revert/backend-1.1
remote:
```

PR #6 was squash-merged at 14:57:36 as **`6428311`**. Dev saw the new commit
at once (`OutOfSync` from 14:57:52), but recovery completed only at
15:03:51. Argo CD first lets the running sync operation finish, and that
operation (for `bbadb35`) was still retrying with backoff. Then it synced
`6428311`, and the 1.1 Pod was removed:

```console
14:57:52  tasktracker-dev       OutOfSync     Degraded
```

```console
$ kubectl get pods -n dso202-dev -o custom-columns=NAME:.metadata.name,STATUS:.status.phase,READY:.status.containerStatuses[0].ready,IMAGE:.spec.containers[0].image
NAME                                    STATUS      READY   IMAGE
tasktracker-backend-584654f6c8-jk6xv    Running     true    sarojsanyasi/dso202-backend:1.0
tasktracker-db-0                        Running     true    sarojsanyasi/dso202-db:1.0
tasktracker-frontend-598ff64f97-l42zq   Running     true    namgyelhuk708/dso202-frontend:1.1
tasktracker-smoke-test-p58hw            Succeeded   false   busybox:1.37
```

```console
$ argocd app get tasktracker-dev
Name:               argocd/tasktracker-dev
Project:            dso202
Server:             https://kubernetes.default.svc
Namespace:          dso202-dev
URL:                https://localhost:8443/applications/tasktracker-dev
Source:
- Repo:             https://github.com/NamgyelHuk708/dso202-gitops.git
  Target:           main
  Path:             charts/tasktracker
  Helm Values:      ../../environments/dev/values.yaml
SyncWindow:         Sync Allowed
Sync Policy:        Automated (Prune)
Sync Status:        Synced to main (6428311)
Health Status:      Healthy

GROUP  KIND         NAMESPACE   NAME                        STATUS     HEALTH   HOOK      MESSAGE
       ConfigMap    dso202-dev  tasktracker-frontend-nginx  Synced                        configmap/tasktracker-frontend-nginx unchanged
       ConfigMap    dso202-dev  tasktracker-config          Synced                        configmap/tasktracker-config unchanged
       Service      dso202-dev  tasktracker-db              Synced     Healthy            service/tasktracker-db unchanged
       Service      dso202-dev  tasktracker-backend         Synced     Healthy            service/tasktracker-backend unchanged
       Service      dso202-dev  tasktracker-frontend        Synced     Healthy            service/tasktracker-frontend unchanged
apps   StatefulSet  dso202-dev  tasktracker-db              Synced     Healthy            partitioned roll out complete: 1 new pods have been updated...
apps   Deployment   dso202-dev  tasktracker-backend         Synced     Healthy            deployment.apps/tasktracker-backend configured
apps   Deployment   dso202-dev  tasktracker-frontend        Synced     Healthy            deployment.apps/tasktracker-frontend unchanged
batch  Job          dso202-dev  tasktracker-smoke-test      Succeeded  Synced   PostSync  Reached expected number of succeeded pods
```

```console
$ argocd app history tasktracker-dev
SOURCE  https://github.com/NamgyelHuk708/dso202-gitops.git
ID      DATE                           REVISION
0       2026-11-27 22:51:02 +0600 +06  main (bc90220)
1       2026-11-28 14:46:46 +0600 +06  main (cdb08cc)
2       2026-11-28 15:04:00 +0600 +06  main (6428311)
```

```console
$ kubectl get job tasktracker-smoke-test -n dso202-dev
NAME                     STATUS     COMPLETIONS   DURATION   AGE
tasktracker-smoke-test   Complete   1/1           5s         11s
```

```console
$ curl -s http://localhost:30080/api/status
{"status":"ok","db":"connected"}
```

![tasktracker-dev Healthy again, Synced to main (6428311); backend back on ReplicaSet 584654f6c8 (1.0); smoke test ran](screenshots/task7-dev-healthy-after-revert.png)

The history now holds both the bad commit and its revert:
`bbadb35` (#5) followed by `6428311` (#6).

### 7B.6 Fix forward (PR #7)

Branch `fix/backend-1.1-config-loader`, both values files:
`images.backend` = `namgyelhuk708/dso202-backend:1.1` again, and

```yaml
backend:
  extraEnv:
    - name: CONFIG_LOADER_VERSION
      value: "2"
```

A values change only (contract C2): `git diff main -- charts/` was empty.
Squash-merged at 15:04:44 → **`ae71687`**.

```console
14:52:55  EVENT   NAME                                    PHASE       READY   RESTARTS   WAITING   IMAGE
15:05:01  ADDED      tasktracker-backend-8497749955-lx7zj    Pending     <none>   <none>     <none>              namgyelhuk708/dso202-backend:1.1
15:05:01  MODIFIED   tasktracker-backend-8497749955-lx7zj    Pending     false    0          ContainerCreating   namgyelhuk708/dso202-backend:1.1
15:05:01  MODIFIED   tasktracker-backend-8497749955-lx7zj    Running     false    0          <none>              namgyelhuk708/dso202-backend:1.1
15:05:23  MODIFIED   tasktracker-backend-8497749955-lx7zj    Running     true     0          <none>              namgyelhuk708/dso202-backend:1.1
15:05:23  MODIFIED   tasktracker-backend-584654f6c8-jk6xv    Failed      false    1          <none>              sarojsanyasi/dso202-backend:1.0
15:05:25  ADDED      tasktracker-smoke-test-8htrc            Pending     <none>   <none>     <none>              busybox:1.37
15:05:25  MODIFIED   tasktracker-smoke-test-8htrc            Pending     false    0          ContainerCreating   busybox:1.37
15:05:28  MODIFIED   tasktracker-smoke-test-8htrc            Running     true     0          <none>              busybox:1.37
15:05:28  MODIFIED   tasktracker-smoke-test-8htrc            Running     false    0          <none>              busybox:1.37
15:05:29  MODIFIED   tasktracker-smoke-test-8htrc            Succeeded   false    0          <none>              busybox:1.37
```

```console
$ kubectl get pods -n dso202-dev -o custom-columns=NAME:.metadata.name,STATUS:.status.phase,READY:.status.containerStatuses[0].ready,RESTARTS:.status.containerStatuses[0].restartCount,IMAGE:.spec.containers[0].image
NAME                                    STATUS      READY   RESTARTS   IMAGE
tasktracker-backend-8497749955-lx7zj    Running     true    0          namgyelhuk708/dso202-backend:1.1
tasktracker-db-0                        Running     true    1          sarojsanyasi/dso202-db:1.0
tasktracker-frontend-598ff64f97-l42zq   Running     true    0          namgyelhuk708/dso202-frontend:1.1
tasktracker-smoke-test-8htrc            Succeeded   false   0          busybox:1.37
```

```console
$ argocd app get tasktracker-dev
Name:               argocd/tasktracker-dev
Project:            dso202
Server:             https://kubernetes.default.svc
Namespace:          dso202-dev
URL:                https://localhost:8443/applications/tasktracker-dev
Source:
- Repo:             https://github.com/NamgyelHuk708/dso202-gitops.git
  Target:           main
  Path:             charts/tasktracker
  Helm Values:      ../../environments/dev/values.yaml
SyncWindow:         Sync Allowed
Sync Policy:        Automated (Prune)
Sync Status:        Synced to main (ae71687)
Health Status:      Healthy

GROUP  KIND         NAMESPACE   NAME                        STATUS     HEALTH   HOOK      MESSAGE
       ConfigMap    dso202-dev  tasktracker-config          Synced                        configmap/tasktracker-config unchanged
       ConfigMap    dso202-dev  tasktracker-frontend-nginx  Synced                        configmap/tasktracker-frontend-nginx unchanged
       Service      dso202-dev  tasktracker-frontend        Synced     Healthy            service/tasktracker-frontend unchanged
       Service      dso202-dev  tasktracker-db              Synced     Healthy            service/tasktracker-db unchanged
       Service      dso202-dev  tasktracker-backend         Synced     Healthy            service/tasktracker-backend unchanged
apps   StatefulSet  dso202-dev  tasktracker-db              Synced     Healthy            partitioned roll out complete: 1 new pods have been updated...
apps   Deployment   dso202-dev  tasktracker-backend         Synced     Healthy            deployment.apps/tasktracker-backend configured
apps   Deployment   dso202-dev  tasktracker-frontend        Synced     Healthy            deployment.apps/tasktracker-frontend unchanged
batch  Job          dso202-dev  tasktracker-smoke-test      Succeeded  Synced   PostSync  Reached expected number of succeeded pods
```

```console
$ argocd app history tasktracker-dev
SOURCE  https://github.com/NamgyelHuk708/dso202-gitops.git
ID      DATE                           REVISION
0       2026-11-27 22:51:02 +0600 +06  main (bc90220)
1       2026-11-28 14:46:46 +0600 +06  main (cdb08cc)
2       2026-11-28 15:04:00 +0600 +06  main (6428311)
3       2026-11-28 15:05:30 +0600 +06  main (ae71687)
```

```console
$ kubectl get job -n dso202-dev
NAME                     STATUS     COMPLETIONS   DURATION   AGE
tasktracker-smoke-test   Complete   1/1           5s         14s
```

```console
$ kubectl logs job/tasktracker-smoke-test -n dso202-dev | head -c 200; echo
[{"id":1,"title":"Set up kind cluster","description":"Bring up the local cluster from Practical 1","status":"done","created_at":"2026-11-27T16:50:22.853Z"},{"id":2,"title":"Write namespace manifest","
```

```console
$ kubectl logs -n dso202-dev deploy/tasktracker-backend
[db] connected
[server] listening on :8080
```

```console
$ curl -s http://localhost:30080/api/status
{"status":"ok","db":"connected"}
```

The new 1.1 Pod became Ready at 15:05:23 with 0 restarts. Only then was the
old 1.0 Pod stopped, and the smoke test ran and succeeded (15:05:25–15:05:29).

### 7B.7 Promotion of the fixed release: tag v1.2.0 and PR #8

```console
$ git checkout main && git pull
ae71687 Fix forward: backend 1.1 with CONFIG_LOADER_VERSION=2 (#7)
$ git tag -a v1.2.0 -m "Release: backend 1.1 with CONFIG_LOADER_VERSION=2"
$ git push origin v1.2.0
 * [new tag]         v1.2.0 -> v1.2.0
$ git ls-remote --tags origin
ec20e5dfbac5ebfc49d18e887bc35855f3d77140	refs/tags/v1.0.0
c72c3681904a98e0de8614f081f32bab1643cf93	refs/tags/v1.0.0^{}
ff561ed15af20cec43ed09d94995c3789102f32f	refs/tags/v1.1.0
cdb08cc64fad52066f92eb6886051911eda8898f	refs/tags/v1.1.0^{}
82deb8fdb8b4d9128453e64800be67e0f3d053ca	refs/tags/v1.2.0
ae71687f05782b75713b7fdd7de6988872dfcdd0	refs/tags/v1.2.0^{}
$ helm template ... -f <v1.2.0>:environments/staging/values.yaml | grep -E "dso202-backend|CONFIG_LOADER|value: \"2\""
image: "namgyelhuk708/dso202-backend:1.1"
- name: CONFIG_LOADER_VERSION
value: "2"
```

Branch `promote/staging-v1.2.0`: `targetRevision` `v1.1.0` → `v1.2.0`.
Squash-merged at 15:06:12 → `05b51fa`. The root applied it, and staging became
`OutOfSync from v1.2.0 (ae71687)` (only the backend Deployment) without
deploying anything. Then the manual sync:

```console
$ argocd app get tasktracker-staging   # before the sync
Sync Status:        OutOfSync from v1.2.0 (ae71687)
Health Status:      Healthy

$ argocd app sync tasktracker-staging
Name:               argocd/tasktracker-staging
Project:            dso202
Server:             https://kubernetes.default.svc
Namespace:          dso202-staging
URL:                https://localhost:8443/applications/tasktracker-staging
Source:
- Repo:             https://github.com/NamgyelHuk708/dso202-gitops.git
  Target:           v1.2.0
  Path:             charts/tasktracker
  Helm Values:      ../../environments/staging/values.yaml
SyncWindow:         Sync Allowed
Sync Policy:        Manual
Sync Status:        Synced to v1.2.0 (ae71687)
Health Status:      Healthy

Operation:          Sync
Sync Revision:      ae71687f05782b75713b7fdd7de6988872dfcdd0
Phase:              Succeeded
Start:              2026-11-28 15:06:41 +0600 +06
Finished:           2026-11-28 15:07:13 +0600 +06
Duration:           32s
Message:            successfully synced (no more tasks)

GROUP  KIND         NAMESPACE       NAME                        STATUS     HEALTH   HOOK      MESSAGE
       ConfigMap    dso202-staging  tasktracker-config          Synced                        configmap/tasktracker-config unchanged
       ConfigMap    dso202-staging  tasktracker-frontend-nginx  Synced                        configmap/tasktracker-frontend-nginx unchanged
       Service      dso202-staging  tasktracker-db              Synced     Healthy            service/tasktracker-db unchanged
       Service      dso202-staging  tasktracker-frontend        Synced     Healthy            service/tasktracker-frontend unchanged
       Service      dso202-staging  tasktracker-backend         Synced     Healthy            service/tasktracker-backend unchanged
apps   StatefulSet  dso202-staging  tasktracker-db              Synced     Healthy            partitioned roll out complete: 1 new pods have been updated...
apps   Deployment   dso202-staging  tasktracker-backend         Synced     Healthy            deployment.apps/tasktracker-backend configured
apps   Deployment   dso202-staging  tasktracker-frontend        Synced     Healthy            deployment.apps/tasktracker-frontend unchanged
batch  Job          dso202-staging  tasktracker-smoke-test      Succeeded  Synced   PostSync  Reached expected number of succeeded pods
```

The staging port-forward on 8081 was restarted after the sync.

### 7B.8 Final state

```console
$ curl -s -o /dev/null -w '%{http_code}\n' http://localhost:8081/
200
```

```console
$ curl -s http://localhost:8081/api/status
{"status":"ok","db":"connected"}
```

```console
$ curl -s http://localhost:8081/ | grep '<h1>'
        <h1>Field&nbsp;Log&nbsp;v1.1</h1>
```

```console
$ kubectl get pods -n dso202-staging -o custom-columns=NAME:.metadata.name,STATUS:.status.phase,READY:.status.containerStatuses[0].ready,IMAGE:.spec.containers[0].image
NAME                                    STATUS      READY   IMAGE
tasktracker-backend-78d86dccbf-rbclg    Running     true    namgyelhuk708/dso202-backend:1.1
tasktracker-db-0                        Running     true    sarojsanyasi/dso202-db:1.0
tasktracker-frontend-7fd8bf5c78-t2tks   Running     true    namgyelhuk708/dso202-frontend:1.1
tasktracker-smoke-test-k55qw            Succeeded   false   busybox:1.37
```

```console
$ kubectl logs job/tasktracker-smoke-test -n dso202-staging | head -c 160; echo
[{"id":1,"title":"Set up kind cluster","description":"Bring up the local cluster from Practical 1","status":"done","created_at":"2026-11-27T16:52:00.497Z"},{"id
```

```console
$ kubectl get applications -n argocd
NAME                  SYNC STATUS   HEALTH STATUS
platform-dev          Synced        Healthy
platform-staging      Synced        Healthy
root                  Synced        Healthy
sealed-secrets        Synced        Healthy
tasktracker-dev       Synced        Healthy
tasktracker-staging   Synced        Healthy
```

```console
$ argocd app history tasktracker-dev
SOURCE  https://github.com/NamgyelHuk708/dso202-gitops.git
ID      DATE                           REVISION
0       2026-11-27 22:51:02 +0600 +06  main (bc90220)
1       2026-11-28 14:46:46 +0600 +06  main (cdb08cc)
2       2026-11-28 15:04:00 +0600 +06  main (6428311)
3       2026-11-28 15:05:30 +0600 +06  main (ae71687)
```

```console
$ argocd app history tasktracker-staging
SOURCE  https://github.com/NamgyelHuk708/dso202-gitops.git
ID      DATE                           REVISION
0       2026-11-27 22:52:50 +0600 +06  v1.0.0 (c72c368)
1       2026-11-28 14:49:17 +0600 +06  v1.1.0 (cdb08cc)
2       2026-11-28 15:07:13 +0600 +06  v1.2.0 (ae71687)
```

```console
$ gh pr list --state all
8	promote: staging to v1.2.0	promote/staging-v1.2.0	MERGED	2026-11-28T09:06:10Z
7	fix: backend 1.1 with CONFIG_LOADER_VERSION=2	fix/backend-1.1-config-loader	MERGED	2026-11-28T09:04:43Z
6	revert: backend 1.1 (bbadb35)	revert/backend-1.1	MERGED	2026-11-28T08:57:35Z
5	release: backend 1.1	release/backend-1.1	MERGED	2026-11-28T08:53:09Z
4	docs: Task 7 Part A evidence	docs/task7-part-a-evidence	MERGED	2026-11-28T08:50:17Z
3	promote: staging to v1.1.0	promote/staging-v1.1.0	MERGED	2026-11-28T08:47:46Z
2	release: frontend 1.1	release/frontend-1.1	MERGED	2026-11-28T08:46:05Z
1	build: add release 1.1 images	build/release-1.1-images	MERGED	2026-11-28T08:34:45Z
```

```console
$ git log --oneline --graph --decorate -n 15
* 05b51fa (HEAD -> main, origin/main) Promote staging to v1.2.0 (backend 1.1, fixed) (#8)
* ae71687 (tag: v1.2.0) Fix forward: backend 1.1 with CONFIG_LOADER_VERSION=2 (#7)
* 6428311 Revert "Release backend 1.1 to dev (staging stays on v1.1.0) (#5)" (#6)
* bbadb35 Release backend 1.1 to dev (staging stays on v1.1.0) (#5)
* 234e74c Record Task 7 Part A evidence: frontend 1.1 through dev, tag and staging gate (#4)
* dbec60f Promote staging to v1.1.0 (frontend 1.1) (#3)
* cdb08cc (tag: v1.1.0) Release frontend 1.1 to dev (staging stays on v1.0.0) (#2)
* c99df98 build: add release 1.1 images
* db75c20 Draft written answer Q4 for student review
* d28e56f Record Task 6 evidence: reviewer permissions, logs rule, Pod visibility
* b25d078 Let the dso202 project show ReplicaSets and Pods
* 67cdd30 Grant the reviewer account read access to logs in dso202
* 2c825b0 Draft written answer Q3 for student review
* e999bf0 Record Task 5 evidence: wave order, smoke test, CRUD, staging sync
* bc90220 Deliver the Task Tracker to staging, pinned to v1.0.0 with manual sync
```

**Staging never ran the faulty backend.** `argocd app history
tasktracker-staging` lists only `v1.0.0 (c72c368)`, `v1.1.0 (cdb08cc)` and
`v1.2.0 (ae71687)`. Neither `bbadb35` nor `6428311` appears in it (`grep -c`
→ 0), and no tag points at either commit.

## Task 8

Recorded 2026-11-28. Each prediction was written and committed (and pushed)
**before** its drill was run; the commit time of each prediction precedes the
drill's timestamps. The predictions were drafted by the AI coding assistant
(see the README's note on DRAFT answers) and are left exactly as committed,
right or wrong. Times are local (+06:00).

### Drill 1 — Drift in dev is reverted

**Prediction (committed before the drill):** Within a few seconds of
`kubectl scale --replicas=3`, Argo CD's self-heal on `tasktracker-dev` will
set the backend Deployment back to 1 replica (the value rendered from Git),
so the two extra Pods appear only briefly and are then terminated.

**Commands and observation.** The watches started at 15:10:33, before the
change (prediction committed at 15:10:23 as `f57d18d`).

```console
$ kubectl get deployment -n dso202-dev
NAME                   READY   UP-TO-DATE   AVAILABLE   AGE
tasktracker-backend    1/1     1            1           16h
tasktracker-frontend   1/1     1            1           16h
$ kubectl scale deployment/tasktracker-backend -n dso202-dev --replicas=3     # at 15:10:37
deployment.apps/tasktracker-backend scaled
```

`kubectl get deployment/tasktracker-backend -n dso202-dev -w` (timestamped):

```console
15:10:33  NAME                  READY   UP-TO-DATE   AVAILABLE   AGE
15:10:33  tasktracker-backend   1/1     1            1           16h
15:10:37  tasktracker-backend   1/3     1            1           16h
15:10:37  tasktracker-backend   1/3     1            1           16h
15:10:37  tasktracker-backend   1/3     1            1           16h
15:10:37  tasktracker-backend   1/3     3            1           16h
15:10:37  tasktracker-backend   1/1     3            1           16h
15:10:37  tasktracker-backend   1/1     3            1           16h
15:10:37  tasktracker-backend   1/1     3            1           16h
15:10:37  tasktracker-backend   1/1     1            1           16h
15:11:08  tasktracker-backend   1/1     1            1           16h
15:11:08  tasktracker-backend   1/1     1            1           16h
```

`kubectl get pods -n dso202-dev -l app.kubernetes.io/component=backend -w --output-watch-events` (timestamped, repeated lines removed):

```console
15:10:33  EVENT      NAME                                   READY   STATUS    RESTARTS   AGE
15:10:33  ADDED      tasktracker-backend-8497749955-lx7zj   1/1     Running   0          5m32s
15:10:37  ADDED      tasktracker-backend-8497749955-nmdqd   0/1     Pending   0          0s
15:10:37  MODIFIED   tasktracker-backend-8497749955-nmdqd   0/1     Pending   0          0s
15:10:37  ADDED      tasktracker-backend-8497749955-5js8m   0/1     Pending   0          0s
15:10:37  MODIFIED   tasktracker-backend-8497749955-5js8m   0/1     Pending   0          0s
15:10:37  MODIFIED   tasktracker-backend-8497749955-nmdqd   0/1     ContainerCreating   0          0s
15:10:37  MODIFIED   tasktracker-backend-8497749955-5js8m   0/1     ContainerCreating   0          0s
15:10:37  MODIFIED   tasktracker-backend-8497749955-5js8m   0/1     Terminating         0          0s
15:10:37  MODIFIED   tasktracker-backend-8497749955-nmdqd   0/1     Terminating         0          0s
15:10:58  MODIFIED   tasktracker-backend-8497749955-nmdqd   1/1     Terminating         0          21s
15:10:58  MODIFIED   tasktracker-backend-8497749955-5js8m   1/1     Terminating         0          21s
15:11:08  MODIFIED   tasktracker-backend-8497749955-nmdqd   0/1     Error               0          31s
15:11:08  MODIFIED   tasktracker-backend-8497749955-5js8m   0/1     Error               0          31s
15:11:08  DELETED    tasktracker-backend-8497749955-5js8m   0/1     Error               0          31s
15:11:08  DELETED    tasktracker-backend-8497749955-nmdqd   0/1     Error               0          31s
```

```console
$ kubectl get application tasktracker-dev -n argocd -o jsonpath='{.status.sync.status}/{.status.health.status}  lastOp: {.status.operationState.operation.initiatedBy} {.status.operationState.phase} {.status.operationState.message} at {.status.operationState.finishedAt}'
Synced/Healthy  lastOp: {"automated":true} Succeeded successfully synced (all tasks run) at 2026-11-28T09:10:37Z
$ kubectl get deployment -n dso202-dev
NAME                   READY   UP-TO-DATE   AVAILABLE   AGE
tasktracker-backend    1/1     1            1           16h
tasktracker-frontend   1/1     1            1           16h
```

The desired replica count went 1 → 3 → 1 within the same second (15:10:37).
Argo CD's automated sync (09:10:37Z) wrote `replicas: 1` back. The two extra
Pods were stopped while still `ContainerCreating` and deleted at 15:11:08,
when their grace period ended.

**Conclusion:** The prediction held, and the revert came even faster than
"a few seconds". `syncPolicy.automated.selfHeal: true` on `tasktracker-dev`
(Listing 14) makes Argo CD treat any difference between the live Deployment
and Git as drift and re-apply Git at once (principle 4, continuously
reconciled; Git, principle 1, stays the desired state).

**Restore:** nothing to do. Self-heal had already restored 1/1, and
`tasktracker-dev` is Synced and Healthy.

### Drill 2 — Drift in staging is reported, not reverted

**Prediction (committed before the drill):** Staging has no automated sync,
so after `kubectl scale --replicas=3` the backend stays at 3 replicas, and
`argocd app get` shows `tasktracker-staging` as OutOfSync with
`argocd app diff` showing `replicas: 1` (Git) against `3` (live), until
`argocd app sync` restores 1.

**Commands and observation.** The watch started at 15:13:05, before the
change (prediction committed at 15:12:54 as `bae1a59`).

```console
$ kubectl scale deployment/tasktracker-backend -n dso202-staging --replicas=3     # at 15:13:07
deployment.apps/tasktracker-backend scaled
```

`kubectl get deployment/tasktracker-backend -n dso202-staging -w` (timestamped, repeated lines removed):

```console
15:13:05  NAME                  READY   UP-TO-DATE   AVAILABLE   AGE
15:13:05  tasktracker-backend   1/1     1            1           16h
15:13:07  tasktracker-backend   1/3     1            1           16h
15:13:07  tasktracker-backend   1/3     3            1           16h
15:13:28  tasktracker-backend   2/3     3            2           16h
15:13:29  tasktracker-backend   3/3     3            3           16h
15:14:49  tasktracker-backend   3/1     3            3           16h
15:14:50  tasktracker-backend   1/1     1            1           16h
```

```console
# at 15:13:36
$ kubectl get deployment -n dso202-staging
NAME                   READY   UP-TO-DATE   AVAILABLE   AGE
tasktracker-backend    3/3     3            3           16h
tasktracker-frontend   1/1     1            1           16h
(exit code 0)

$ argocd app get tasktracker-staging
Name:               argocd/tasktracker-staging
Project:            dso202
Server:             https://kubernetes.default.svc
Namespace:          dso202-staging
URL:                https://localhost:8443/applications/tasktracker-staging
Source:
- Repo:             https://github.com/NamgyelHuk708/dso202-gitops.git
  Target:           v1.2.0
  Path:             charts/tasktracker
  Helm Values:      ../../environments/staging/values.yaml
SyncWindow:         Sync Allowed
Sync Policy:        Manual
Sync Status:        OutOfSync from v1.2.0 (ae71687)
Health Status:      Healthy

GROUP  KIND         NAMESPACE       NAME                        STATUS     HEALTH   HOOK      MESSAGE
       ConfigMap    dso202-staging  tasktracker-config          Synced                        configmap/tasktracker-config unchanged
       ConfigMap    dso202-staging  tasktracker-frontend-nginx  Synced                        configmap/tasktracker-frontend-nginx unchanged
       Service      dso202-staging  tasktracker-db              Synced     Healthy            service/tasktracker-db unchanged
       Service      dso202-staging  tasktracker-frontend        Synced     Healthy            service/tasktracker-frontend unchanged
       Service      dso202-staging  tasktracker-backend         Synced     Healthy            service/tasktracker-backend unchanged
apps   StatefulSet  dso202-staging  tasktracker-db              Synced     Healthy            partitioned roll out complete: 1 new pods have been updated...
apps   Deployment   dso202-staging  tasktracker-backend         OutOfSync  Healthy            deployment.apps/tasktracker-backend configured
apps   Deployment   dso202-staging  tasktracker-frontend        Synced     Healthy            deployment.apps/tasktracker-frontend unchanged
batch  Job          dso202-staging  tasktracker-smoke-test      Succeeded  Synced   PostSync  Reached expected number of succeeded pods
(exit code 0)

$ argocd app diff tasktracker-staging

===== apps/Deployment dso202-staging/tasktracker-backend ======
167c167
<   replicas: 3
---
>   replicas: 1
(exit code 1)
```

(`argocd app diff` exits 1 when it finds a difference.)

![tasktracker-staging OutOfSync from v1.2.0, auto sync not enabled; backend Deployment OutOfSync with three Pods](screenshots/task8-drill2-outofsync.png)

Still drifted 93 s after the change, with nothing reverting it:

```console
# at 15:14:41, 93 s after the scale
$ kubectl get deployment tasktracker-backend -n dso202-staging
NAME                  READY   UP-TO-DATE   AVAILABLE   AGE
tasktracker-backend   3/3     3            3           16h
$ kubectl get application tasktracker-staging -n argocd
NAME                  SYNC STATUS   HEALTH STATUS
tasktracker-staging   OutOfSync     Healthy
```

**Conclusion:** The prediction held. `tasktracker-staging` has no
`syncPolicy.automated` block (Listing 15), so Argo CD still compares the live
state with Git continuously and reports the drift: OutOfSync, with
`argocd app diff` showing exactly `replicas: 3` against `1`. It never writes
anything until a person syncs. Detection is continuous (principle 4);
correction in staging is a deliberate human step, the same gate that
promotions go through.

**Restore:**

```console
$ argocd app sync tasktracker-staging     # at 15:14:46
Sync Status:        Synced to v1.2.0 (ae71687)
Health Status:      Healthy
Phase:              Succeeded
Duration:           12s
Message:            successfully synced (no more tasks)
       Service      dso202-staging  tasktracker-backend         Synced     Healthy            service/tasktracker-backend unchanged
apps   Deployment   dso202-staging  tasktracker-backend         Synced     Healthy            deployment.apps/tasktracker-backend configured
batch  Job          dso202-staging  tasktracker-smoke-test      Succeeded  Synced   PostSync  Reached expected number of succeeded pods
$ kubectl get deployment -n dso202-staging
NAME                   READY   UP-TO-DATE   AVAILABLE   AGE
tasktracker-backend    1/1     1            1           16h
tasktracker-frontend   1/1     1            1           16h
$ kubectl get application tasktracker-staging -n argocd
NAME                  SYNC STATUS   HEALTH STATUS
tasktracker-staging   Synced        Healthy
$ curl -s -o /dev/null -w "%{http_code}" http://localhost:8081/   # after restarting the port-forward
200
```

The 8081 port-forward was restarted after the sync.

### Drill 3 — Removing a file prunes the object

**Prediction (committed before the drill):** About a minute after
`platform/dev/prune-drill.yaml` is pushed, `platform-dev` will create the
ConfigMap `prune-drill` in `dso202-dev`; about a minute after the file is
removed with `git rm` and pushed, `platform-dev` (which has `prune: true`) will
delete the ConfigMap from the cluster.

**Commands and observation.** The ConfigMap watch started at 15:15:37, before
the first push (prediction committed at 15:15:24 as `c0d0936`).

Add: `platform/dev/prune-drill.yaml` (Listing 16, unchanged) committed and
pushed as `c1a81b9` at 15:15:37. After the push I ran
`argocd app get platform-dev --refresh`, so this half did not wait for the
60 s poll. The removal half below was left to normal polling.

```console
$ kubectl get configmap prune-drill -n dso202-dev
NAME          DATA   AGE
prune-drill   1      7s
$ kubectl get configmap prune-drill -n dso202-dev -o jsonpath='{.data.purpose}{"\n"}{.metadata.annotations.argocd\.argoproj\.io/tracking-id}'
Added to Git, then removed from Git; expected to disappear from the cluster
platform-dev:/ConfigMap:dso202-dev/prune-drill
$ argocd app get platform-dev   # resources
Sync Status:        Synced to main (c1a81b9)
Health Status:      Healthy
GROUP                      KIND            NAMESPACE   NAME                     STATUS  HEALTH   HOOK  MESSAGE
                           ConfigMap       dso202-dev  prune-drill              Synced                 configmap/prune-drill unchanged
                           LimitRange      dso202-dev  namespace-limits         Synced                 
                           Namespace                   dso202-dev               Synced                 
                           ResourceQuota   dso202-dev  namespace-quota          Synced                 
                           ServiceAccount  dso202-dev  readonly-viewer          Synced                 
bitnami.com                SealedSecret    dso202-dev  tasktracker-credentials  Synced  Healthy        
rbac.authorization.k8s.io  Role            dso202-dev  namespace-viewer         Synced                 
rbac.authorization.k8s.io  RoleBinding     dso202-dev  readonly-viewer-binding  Synced                 
```

Remove:

```console
$ git rm platform/dev/prune-drill.yaml
rm 'platform/dev/prune-drill.yaml'
D  platform/dev/prune-drill.yaml
$ git push origin main
   c1a81b9..3636d6e  main -> main
3636d6e 15:15:57 Task 8, drill 3: remove the throwaway ConfigMap from Git
```

`kubectl get configmap -n dso202-dev -w --output-watch-events` (timestamped, whole drill):

```console
15:15:37  EVENT      NAME                         DATA   AGE
15:15:37  ADDED      kube-root-ca.crt             1      16h
15:15:37  ADDED      tasktracker-config           7      16h
15:15:37  ADDED      tasktracker-frontend-nginx   1      16h
15:15:44  ADDED      prune-drill                  1      0s
15:17:29  MODIFIED   prune-drill                  1      105s
15:17:29  DELETED    prune-drill                  1      105s
```

```console
$ kubectl get configmap prune-drill -n dso202-dev
Error from server (NotFound): configmaps "prune-drill" not found
$ argocd app get platform-dev
Sync Status:        Synced to main (3636d6e)
Health Status:      Healthy
last operation: {"automated":true} Succeeded prune=true finished 2026-11-28T09:17:30Z
$ kubectl get namespace dso202-dev -o jsonpath="{.metadata.annotations.argocd\.argoproj\.io/sync-options}"
Prune=false
$ argocd app get platform-dev | grep -E 'GROUP|prune-drill'   # the only remaining row is the last sync's result
GROUP                      KIND            NAMESPACE   NAME                     STATUS     HEALTH   HOOK  MESSAGE
                           ConfigMap       dso202-dev  prune-drill              Succeeded  Pruned         pruned
$ kubectl get application platform-dev -n argocd -o jsonpath='{range .status.resources[*]}{.kind}/{.name} {end}'   # live resources
LimitRange/namespace-limits Namespace/dso202-dev ResourceQuota/namespace-quota ServiceAccount/readonly-viewer SealedSecret/tasktracker-credentials Role/namespace-viewer RoleBinding/readonly-viewer-binding
```

| Time | Event |
|---|---|
| 15:15:37 | file pushed (`c1a81b9`), followed by a manual refresh |
| 15:15:44 | ConfigMap `prune-drill` created by `platform-dev` (tracking id `platform-dev:/ConfigMap:dso202-dev/prune-drill`) |
| 15:15:57 | file removed with `git rm`, pushed (`3636d6e`), no refresh |
| 15:17:29 | ConfigMap deleted by an automated sync with `prune=true`, 92 s after the push (60 s poll plus 10 s jitter, then the sync) |

**Conclusion:** The prediction held. Adding the file created the object,
and removing it from Git deleted it, because `platform-dev` has
`syncPolicy.automated.prune: true` (Listing 10). Git is the complete
desired state (principle 1), and reconciliation removes what Git no longer
declares (principle 4), not only what it adds or changes.

**Why the namespace would survive (explained, not tested):**
`platform/dev/namespace.yaml` (Listing 11) carries the annotation
`argocd.argoproj.io/sync-options: Prune=false`, live on the namespace above.
If that file were deleted from Git, Argo CD would mark the Namespace as
OutOfSync, an extra live object no longer in Git, but would skip it when
pruning. Pruning a namespace deletes everything inside it: the workloads,
the database PVC, the Secret decrypted from the SealedSecret, and the quota.
A deleted line in Git must not be able to cause that, so removing the
namespace stays a deliberate manual step.

**Restore:** done by the second commit. `platform-dev` is Synced and
Healthy at `3636d6e`, and the namespace and its contents are untouched.

### Drill 4 — The project rejects a resource it does not permit

**Prediction (committed before the drill):** After the chart commit with a
ResourceQuota reaches `main`, the next sync of `tasktracker-dev` will fail
with a "resource :ResourceQuota is not permitted in project dso202" error and
create nothing, while the running dev workloads stay Healthy and
`tasktracker-staging` is not affected at all (it renders the chart from tag
`v1.2.0`); reverting the commit returns dev to Synced and Healthy.

**Commands and observation.** The Applications watch started at 15:18:16,
before the push (prediction committed at 15:18:03 as `91504a4`).
`charts/tasktracker/templates/drill-quota.yaml` (Listing 17, unchanged) was
committed and pushed straight to `main` as `6f61dd1` at 15:18:16, with no manual
refresh. `helm template` now rendered `1 kind: ResourceQuota` as well as the
usual kinds.

`kubectl get applications -n argocd -w` (timestamped, state changes only):

```console
15:18:16  NAME                  SYNC STATUS   HEALTH STATUS
15:18:16  root                  Synced        Healthy
15:18:16  tasktracker-dev       Synced        Healthy
15:18:16  tasktracker-staging   Synced        Healthy
15:18:30  tasktracker-dev       OutOfSync     Healthy
15:19:32  tasktracker-dev       Synced        Healthy
```

```console
# at 15:18:42
$ argocd app get tasktracker-dev
Name:               argocd/tasktracker-dev
Project:            dso202
Server:             https://kubernetes.default.svc
Namespace:          dso202-dev
URL:                https://localhost:8443/applications/tasktracker-dev
Source:
- Repo:             https://github.com/NamgyelHuk708/dso202-gitops.git
  Target:           main
  Path:             charts/tasktracker
  Helm Values:      ../../environments/dev/values.yaml
SyncWindow:         Sync Allowed
Sync Policy:        Automated (Prune)
Sync Status:        OutOfSync from main (6f61dd1)
Health Status:      Healthy

GROUP  KIND           NAMESPACE   NAME                        STATUS   HEALTH   HOOK  MESSAGE
       ResourceQuota  dso202-dev  drill-quota                 Unknown  Missing        resource :ResourceQuota is not permitted in project dso202
       ConfigMap      dso202-dev  tasktracker-config          Synced                  
       ConfigMap      dso202-dev  tasktracker-frontend-nginx  Synced                  
       Service        dso202-dev  tasktracker-backend         Synced   Healthy        
       Service        dso202-dev  tasktracker-db              Synced   Healthy        
       Service        dso202-dev  tasktracker-frontend        Synced   Healthy        
apps   Deployment     dso202-dev  tasktracker-backend         Synced   Healthy        
apps   Deployment     dso202-dev  tasktracker-frontend        Synced   Healthy        
apps   StatefulSet    dso202-dev  tasktracker-db              Synced   Healthy        
batch  Job            dso202-dev  tasktracker-smoke-test               Healthy        

$ kubectl get applications -n argocd
NAME                  SYNC STATUS   HEALTH STATUS
platform-dev          Synced        Healthy
platform-staging      Synced        Healthy
root                  Synced        Healthy
sealed-secrets        Synced        Healthy
tasktracker-dev       OutOfSync     Healthy
tasktracker-staging   Synced        Healthy

$ kubectl get application tasktracker-dev -n argocd -o jsonpath='{range .status.conditions[*]}{.type}: {.message}{"\n"}{end}'

$ kubectl get application tasktracker-dev -n argocd -o jsonpath='{.status.operationState.phase}: {.status.operationState.message}{"\n"}'
Running: one or more synchronization tasks are not valid: resource :ResourceQuota is not permitted in project dso202. Retrying attempt #1 at 9:18AM.

$ kubectl get resourcequota -n dso202-dev
NAME              REQUEST                                                                                                                          LIMIT                                       AGE
namespace-quota   count/configmaps: 3/10, count/secrets: 1/10, count/services: 3/5, pods: 3/10, requests.cpu: 250m/1, requests.memory: 320Mi/1Gi   limits.cpu: 1/2, limits.memory: 896Mi/2Gi   16h

$ kubectl get deploy,sts -n dso202-dev
NAME                                   READY   UP-TO-DATE   AVAILABLE   AGE
deployment.apps/tasktracker-backend    1/1     1            1           16h
deployment.apps/tasktracker-frontend   1/1     1            1           16h

NAME                              READY   AGE
statefulset.apps/tasktracker-db   1/1     16h

$ curl -s http://localhost:30080/api/status
{"status":"ok","db":"connected"}
```

**The exact message:**

```text
resource :ResourceQuota is not permitted in project dso202
```

The sync operation reported it as `one or more synchronization tasks are not
valid: resource :ResourceQuota is not permitted in project dso202. Retrying
attempt #1`. The whole sync was refused, not just the quota: nothing was
applied, `drill-quota` shows as `Missing`, and only the platform's own
`namespace-quota` exists. The running workloads were untouched, so dev
stayed `Healthy` and kept serving (`db: connected`) while `OutOfSync`.

![tasktracker-dev OutOfSync from main (6f61dd1): drill-quota Missing; sync "not valid: resource :ResourceQuota is not permitted in project dso202"](screenshots/task8-drill4-not-permitted.png)

**Staging is unaffected:**

```console
$ argocd app get tasktracker-staging | sed -n '/^Sync Status/,/^Health/p'
Sync Status:        Synced to v1.2.0 (ae71687)
Health Status:      Healthy

$ kubectl get application tasktracker-staging -n argocd -o jsonpath='{.spec.source.targetRevision} -> {.status.sync.revision}{"\n"}'
v1.2.0 -> ae71687f05782b75713b7fdd7de6988872dfcdd0

$ git ls-tree --name-only v1.2.0 charts/tasktracker/templates/
charts/tasktracker/templates/NOTES.txt
charts/tasktracker/templates/_helpers.tpl
charts/tasktracker/templates/backend-deployment.yaml
charts/tasktracker/templates/backend-service.yaml
charts/tasktracker/templates/configmap.yaml
charts/tasktracker/templates/db-service.yaml
charts/tasktracker/templates/db-statefulset.yaml
charts/tasktracker/templates/frontend-deployment.yaml
charts/tasktracker/templates/frontend-nginx-configmap.yaml
charts/tasktracker/templates/frontend-service.yaml
charts/tasktracker/templates/smoke-test-job.yaml

$ git ls-tree --name-only main charts/tasktracker/templates/ | grep drill
charts/tasktracker/templates/drill-quota.yaml

$ kubectl get resourcequota -n dso202-staging -o name
resourcequota/namespace-quota
```

`tasktracker-staging` renders the chart from the tag `v1.2.0` (`ae71687`),
which does not contain `drill-quota.yaml`; the file exists only on `main`.
A tag never moves, so a commit to `main` cannot change what staging deploys
until someone promotes it. Staging also has no automated sync. It stayed
`Synced`/`Healthy` throughout the watch.

**Conclusion:** The prediction held. The `dso202` AppProject's
`namespaceResourceWhitelist` (Listing 8, Task 3) does not list
ResourceQuota, so Argo CD refuses the sync of any Application in that project
that renders one, whoever committed it. The workload chart cannot loosen its
own namespace limits (chart contract C8: quotas belong to the platform
layer). Staging was protected twice: by tracking an immutable tag, and by
having no automated sync.

**Restore:**

```console
$ git revert --no-edit 6f61dd1
[main fcf7cc0] Revert "Task 8, drill 4: add a ResourceQuota to the workload chart"
 Date: Sat Nov 28 15:19:05 2026 +0600
$ git push origin main
   6f61dd1..fcf7cc0  main -> main
fcf7cc0 15:19:05 Revert "Task 8, drill 4: add a ResourceQuota to the workload chart"
```

Dev returned to `Synced`/`Healthy` at 15:19:32, 27 s after the revert was
pushed:

```console
# at 15:28:40
$ kubectl get applications -n argocd
NAME                  SYNC STATUS   HEALTH STATUS
platform-dev          Synced        Healthy
platform-staging      Synced        Healthy
root                  Synced        Healthy
sealed-secrets        Synced        Healthy
tasktracker-dev       Synced        Healthy
tasktracker-staging   Synced        Healthy

$ argocd app get tasktracker-dev | sed -n '/^Sync Status/,/^Health/p'
Sync Status:        Synced to main (fcf7cc0)
Health Status:      Healthy

$ kubectl get application tasktracker-dev -n argocd -o jsonpath='last operation: {.status.operationState.phase} (finished {.status.operationState.finishedAt}): {.status.operationState.message}{"\n"}'
last operation: Failed (finished 2026-11-28T09:26:32Z): one or more synchronization tasks are not valid: resource :ResourceQuota is not permitted in project dso202 (retried 5 times).

$ kubectl get resourcequota -n dso202-dev -o name
resourcequota/namespace-quota

$ git ls-tree --name-only main charts/tasktracker/templates/ | grep -c drill
0

$ git log --oneline -3
fcf7cc0 Revert "Task 8, drill 4: add a ResourceQuota to the workload chart"
6f61dd1 Task 8, drill 4: add a ResourceQuota to the workload chart
91504a4 Task 8, drill 4: prediction (committed before the drill)
```

The revert brought Git back in line with the live state, which had never
changed, so no new sync was needed. The last operation shown is still the
rejected one, which gave up after 5 retries at 09:26:32Z (15:26:32 local).

### Task 8 summary

| Drill | Prediction committed | Held? | Setting that explains it |
|---|---|---|---|
| 1. Scale dev backend to 3 | `f57d18d` 15:10:23 | Yes (reverted in < 1 s) | `tasktracker-dev`: `automated.selfHeal: true` |
| 2. Scale staging backend to 3 | `bae1a59` 15:12:54 | Yes (OutOfSync, diff `3` vs `1`, not reverted) | `tasktracker-staging`: no `automated` block |
| 3. Add then `git rm` a ConfigMap | `c0d0936` 15:15:24 | Yes (created, then pruned 92 s after the push) | `platform-dev`: `automated.prune: true`; namespace protected by `Prune=false` |
| 4. ResourceQuota in the chart | `91504a4` 15:18:03 | Yes (sync refused; staging untouched) | `dso202` project whitelist; staging pinned to `v1.2.0` |


## Task 9

Rebuild from Git, 2026-11-28. Start `Sat Nov 28 03:49:37 PM +06 2026`
(step 1); end `Sat Nov 28 04:01:55 PM +06 2026` (step 8).

| Milestone | Time | Since `kind create cluster` |
|---|---|---|
| `kind create cluster` starts | 15:49:53 | 0 s |
| node Ready, images side-loaded | 15:51:21 | 1 min 28 s |
| sealing key restored | 15:51:28 | 1 min 35 s |
| Argo CD installed and Available (its images pulled again) | 15:56:33 | 6 min 40 s |
| `kubectl apply -f bootstrap/root` (last hand-applied object) | 15:56:42 | 6 min 49 s |
| `tasktracker-dev` Healthy | 15:59:27 | 9 min 34 s |
| **dev frontend working** (`db: connected`, header `Field Log v1.1`) | **15:59:28** | **575 s = 9 min 35 s** |
| staging synced by hand, Healthy | 16:01:07 | 11 min 14 s |
| fresh key backup taken (end) | 16:01:55 | 12 min 2 s |

About 5 of the 9.5 minutes were Argo CD pulling its own images again into the
new node.

### 9.1 Fresh key backup and baseline (step 1)

The backup is written with `umask 077` and `chmod 600`, outside the
repository. It was never displayed. Before the old cluster was deleted, it
was checked with a client-side dry run that prints object names only.

```console
$ date
Sat Nov 28 03:49:37 PM +06 2026
```

```console
$ kubectl get secret -n sealed-secrets -l sealedsecrets.bitnami.com/sealed-secrets-key -o name
secret/sealed-secrets-keydkwpk
```

```console
$ kubectl get secret -n sealed-secrets -l sealedsecrets.bitnami.com/sealed-secrets-key -o yaml > ../dso202-keys/sealing-key.backup.yaml
(written)
```

```console
$ chmod 600 ../dso202-keys/sealing-key.backup.yaml
```

```console
$ ls -l ../dso202-keys/
total 12
-rw------- 1 namgyel namgyel   43 Nov 27 20:35 a4-env.sh
-rw------- 1 namgyel namgyel 7087 Nov 28 15:49 sealing-key.backup.yaml
```

```console
$ kubectl apply --dry-run=client -f ../dso202-keys/sealing-key.backup.yaml -o name   # restorability check, names only
Warning: resource secrets/sealed-secrets-keydkwpk is missing the kubectl.kubernetes.io/last-applied-configuration annotation which is required by kubectl apply. kubectl apply should only be used on resources created declaratively by either kubectl create --save-config or kubectl apply. The missing annotation will be patched automatically.
secret/sealed-secrets-keydkwpk
```

```console
$ git rev-parse HEAD
ccce6e2ad69cbe82ed51a997603a6c91bafcda5d
```

```console
$ git status -sb | head -1
## main...origin/main
```

```console
$ kubectl get applications -n argocd
NAME                  SYNC STATUS   HEALTH STATUS
platform-dev          Synced        Healthy
platform-staging      Synced        Healthy
root                  Synced        Healthy
sealed-secrets        Synced        Healthy
tasktracker-dev       Synced        Healthy
tasktracker-staging   Synced        Healthy
```

```console
$ argocd app get tasktracker-staging | grep -E "Target|Sync Status"
  Target:           v1.2.0
Sync Status:        Synced to v1.2.0 (ae71687)
```

### 9.2 Delete and recreate the cluster (step 2)

The port-forwards on 8443 and 8081 were stopped first.

```console
$ date
Sat Nov 28 03:49:51 PM +06 2026
```

```console
$ kind delete cluster --name dso202-gitops
Deleting cluster "dso202-gitops" ...
Deleted nodes: ["dso202-gitops-control-plane"]
```

```console
$ date   # kind create cluster starts
Sat Nov 28 03:49:53 PM +06 2026
```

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
You can now use your cluster with:

kubectl cluster-info --context kind-dso202-gitops

Have a question, bug, or feature request? Let us know! https://kind.sigs.k8s.io/#community 🙂
```

```console
$ kubectl config current-context
kind-dso202-gitops
```

```console
$ kubectl get nodes
NAME            STATUS   ROLES           AGE   VERSION
control-plane   Ready    control-plane   23s   v1.36.1
```

```console
$ docker ps --filter name=dso202-gitops --format "{{.Names}}   {{.Ports}}"
dso202-gitops-control-plane   127.0.0.1:30080->30080/tcp, 127.0.0.1:38025->6443/tcp
```

```console
$ date
Sat Nov 28 03:50:47 PM +06 2026
```

### 9.3 Workload images side-loaded (hand step outside GitOps)

The Task Tracker images are arm64-only and use `imagePullPolicy: Never`, so
a new node has none of them until they are loaded by hand. This step is
**not** described by Git and was done straight after `kind create cluster`,
before anything that needs them (see Q6(b)). Argo CD, Sealed Secrets and
the kind node image are pulled from their registries as usual.

```console
$ date
Sat Nov 28 03:50:53 PM +06 2026
```

```console
$ kind load docker-image sarojsanyasi/dso202-db:1.0 --name dso202-gitops
Image: "sarojsanyasi/dso202-db:1.0" with ID "sha256:5c64c4cb287f5844f57c0f4df58512979032ac0672449a5794ee5e980715e8b8" not yet present on node "dso202-gitops-control-plane", loading...
```

```console
$ kind load docker-image sarojsanyasi/dso202-backend:1.0 --name dso202-gitops
Image: "sarojsanyasi/dso202-backend:1.0" with ID "sha256:f0dc44e65e5a2fc23df113343ea0c7d339442b90a2e9af021a1f13ea8eac7556" not yet present on node "dso202-gitops-control-plane", loading...
```

```console
$ kind load docker-image sarojsanyasi/dso202-frontend:1.0 --name dso202-gitops
Image: "sarojsanyasi/dso202-frontend:1.0" with ID "sha256:a66ea22384e9937d1859322662c77642f993a99f2c4d37e4386f22f40c87ae07" not yet present on node "dso202-gitops-control-plane", loading...
```

```console
$ kind load docker-image namgyelhuk708/dso202-backend:1.1 --name dso202-gitops
Image: "namgyelhuk708/dso202-backend:1.1" with ID "sha256:80d5ff269f9b996d5e8308092abc8a7c67170d42c6d0d94099419db165d9bc68" not yet present on node "dso202-gitops-control-plane", loading...
```

```console
$ kind load docker-image namgyelhuk708/dso202-frontend:1.1 --name dso202-gitops
Image: "namgyelhuk708/dso202-frontend:1.1" with ID "sha256:4a28d44e7ecf82a2912440fcf0b83621829270ecf1792f54631a2bcf1859a1f6" not yet present on node "dso202-gitops-control-plane", loading...
```

```console
$ kind load docker-image busybox:1.37 --name dso202-gitops
Image: "busybox:1.37" with ID "sha256:30ecbe1509090b38ef3260f3609d64d8261230464eaa4d235901db496e9647fb" not yet present on node "dso202-gitops-control-plane", loading...
```

```console
$ docker exec dso202-gitops-control-plane crictl images | grep -E "dso202|busybox"
docker.io/library/busybox                       1.37                 30ecbe1509090       4.66MB
docker.io/namgyelhuk708/dso202-backend          1.1                  80d5ff269f9b9       167MB
docker.io/namgyelhuk708/dso202-frontend         1.1                  4a28d44e7ecf8       81MB
docker.io/sarojsanyasi/dso202-backend           1.0                  f0dc44e65e5a2       167MB
docker.io/sarojsanyasi/dso202-db                1.0                  5c64c4cb287f5       294MB
docker.io/sarojsanyasi/dso202-frontend          1.0                  a66ea22384e99       81MB
```

```console
$ date
Sat Nov 28 03:51:21 PM +06 2026
```

### 9.4 Sealing key restored before the controller exists (step 3)

The backup applied cleanly, so the resourceVersion/uid fallback was not
needed.

```console
$ date
Sat Nov 28 03:51:27 PM +06 2026
```

```console
$ kubectl create namespace sealed-secrets
namespace/sealed-secrets created
```

```console
$ kubectl apply -f ../dso202-keys/sealing-key.backup.yaml
secret/sealed-secrets-keydkwpk created
(exit code 0)
```

```console
$ kubectl get secret -n sealed-secrets -l sealedsecrets.bitnami.com/sealed-secrets-key
NAME                      TYPE                DATA   AGE
sealed-secrets-keydkwpk   kubernetes.io/tls   2      1s
```

```console
$ date
Sat Nov 28 03:51:28 PM +06 2026
```

### 9.5 Bootstrap (step 4)

The only two hand-applied layers, as in Tasks 2 and 3:

```console
$ date
Sat Nov 28 03:51:35 PM +06 2026
```

```console
$ kubectl apply -k bootstrap/argocd --server-side --force-conflicts
(exit code 0; 60 objects serverside-applied)
```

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
argocd-application-controller-0                     1/1     Running   0          4m55s
argocd-applicationset-controller-58bb5c7479-zrm6f   1/1     Running   0          4m55s
argocd-dex-server-dd6b85d9c-vcbsx                   1/1     Running   0          4m55s
argocd-notifications-controller-6b85c65458-mr4tb    1/1     Running   0          4m55s
argocd-redis-869b85489d-jggtt                       1/1     Running   0          4m55s
argocd-repo-server-5bf66565cd-9jpx5                 1/1     Running   0          4m55s
argocd-server-7474bb8f76-z8mbj                      1/1     Running   0          4m55s
```

```console
$ date
Sat Nov 28 03:56:33 PM +06 2026
```

```console
$ date
Sat Nov 28 03:56:42 PM +06 2026
$ kubectl apply -f bootstrap/root
appproject.argoproj.io/platform created
Warning: metadata.finalizers: "resources-finalizer.argocd.argoproj.io": prefer a domain-qualified finalizer name including a path (/) to avoid accidental conflicts with other finalizer writers
application.argoproj.io/root created
```

Nothing else was applied by hand.

### 9.6 Applications in wave order (step 5)

`kubectl get applications -n argocd -w`, started before `bootstrap/root`
(timestamped, state changes only):

```console
15:56:42  NAME   SYNC STATUS   HEALTH STATUS
15:56:42  root                 
15:57:43  root   OutOfSync     Missing
15:57:43  root   OutOfSync     Healthy
15:57:45  sealed-secrets                 
15:57:46  root             OutOfSync     Progressing
15:57:48  sealed-secrets   OutOfSync     Missing
15:57:48  root             OutOfSync     Healthy
15:57:49  sealed-secrets   OutOfSync     Progressing
15:57:49  sealed-secrets   OutOfSync     Healthy
15:57:49  root             OutOfSync     Progressing
15:57:49  sealed-secrets   Synced        Progressing
15:58:23  sealed-secrets   Synced        Healthy
15:58:23  root             OutOfSync     Healthy
15:58:24  platform-dev                   
15:58:24  platform-staging                 
15:58:24  root               OutOfSync     Progressing
15:58:25  platform-dev       OutOfSync     Missing
15:58:25  platform-staging   OutOfSync     Missing
15:58:25  root               OutOfSync     Healthy
15:58:25  platform-dev       OutOfSync     Healthy
15:58:25  platform-staging   OutOfSync     Healthy
15:58:26  tasktracker-staging                 
15:58:26  tasktracker-dev                     
15:58:26  root                  Synced        Progressing
15:58:26  platform-dev          Synced        Progressing
15:58:26  platform-staging      Synced        Progressing
15:58:26  platform-dev          Synced        Healthy
15:58:26  platform-staging      Synced        Healthy
15:58:27  tasktracker-dev       OutOfSync     Missing
15:58:27  tasktracker-dev       OutOfSync     Healthy
15:58:27  tasktracker-dev       OutOfSync     Progressing
15:58:27  tasktracker-staging   OutOfSync     Missing
15:58:53  tasktracker-dev       OutOfSync     Healthy
15:58:53  root                  Synced        Healthy
15:58:53  tasktracker-dev       OutOfSync     Progressing
15:58:53  root                  Synced        Progressing
15:59:14  tasktracker-dev       OutOfSync     Healthy
15:59:14  root                  Synced        Healthy
15:59:14  tasktracker-dev       Synced        Progressing
15:59:14  root                  Synced        Progressing
15:59:27  tasktracker-dev       Synced        Healthy
15:59:27  root                  Synced        Healthy
16:00:01  tasktracker-staging   OutOfSync     Healthy
16:00:01  tasktracker-staging   OutOfSync     Progressing
16:00:01  root                  Synced        Progressing
16:00:26  tasktracker-staging   OutOfSync     Healthy
16:00:26  root                  Synced        Healthy
16:00:26  tasktracker-staging   OutOfSync     Progressing
16:00:26  root                  Synced        Progressing
16:00:49  tasktracker-staging   OutOfSync     Healthy
16:00:49  root                  Synced        Healthy
16:00:49  tasktracker-staging   Synced        Progressing
16:00:49  root                  Synced        Progressing
16:01:00  tasktracker-staging   Synced        Healthy
16:01:00  root                  Synced        Healthy
```

| Wave | Application | Healthy at |
|---|---|---|
| (root) | `root` | first Healthy 15:57:43 (it reports the worst child state while waves run) |
| -2 | `sealed-secrets` | 15:58:23 |
| -1 | `platform-dev`, `platform-staging` | 15:58:26 |
| 0 | `tasktracker-dev` | 15:59:27 |
| 0 | `tasktracker-staging` | OutOfSync / Missing until the manual sync (by design) |

**The key restore worked.** The platform Applications are Healthy only if
the controller can decrypt the SealedSecrets. The controller found the
restored key at start-up instead of generating a new one:

```console
$ kubectl get secret -n sealed-secrets -l sealedsecrets.bitnami.com/sealed-secrets-key
NAME                      TYPE                DATA   AGE
sealed-secrets-keydkwpk   kubernetes.io/tls   2      8m15s
```

```console
$ kubectl get pods -n sealed-secrets
NAME                                        READY   STATUS    RESTARTS   AGE
sealed-secrets-controller-8b5ffdf69-k7tqt   1/1     Running   0          114s
```

```console
$ kubectl get sealedsecret -A
NAMESPACE        NAME                      STATUS   SYNCED   AGE
dso202-dev       tasktracker-credentials            True     77s
dso202-staging   tasktracker-credentials            True     77s
```

```console
$ kubectl describe secret tasktracker-credentials -n dso202-dev | sed -n '/^Data/,$p'
Data
====
DB_PASSWORD:        24 bytes
DB_USER:            12 bytes
POSTGRES_PASSWORD:  24 bytes
POSTGRES_USER:      12 bytes
```

```console
$ kubectl get secret tasktracker-credentials -n dso202-staging -o jsonpath='owner: {.metadata.ownerReferences[0].kind}/{.metadata.ownerReferences[0].name}{"\n"}'
owner: SealedSecret/tasktracker-credentials
```

```console
$ kubectl logs -n sealed-secrets deploy/sealed-secrets-controller | grep -i -E 'key|certificate' | head -5 | cut -c1-200
time=2026-11-28T09:58:23.157Z level=INFO msg="Searching for existing private keys"
time=2026-11-28T09:58:23.167Z level=INFO msg="registered private key" secretname=sealed-secrets-keydkwpk
time=2026-11-28T09:58:26.511Z level=INFO msg=Updating key=dso202-dev/tasktracker-credentials
time=2026-11-28T09:58:26.575Z level=INFO msg=Updating key=dso202-staging/tasktracker-credentials
```

### 9.7 Sign in again and synchronise staging (step 6)

The 8443 port-forward was started again. The new installation has a **new**
initial admin password, read only inside the command.

```console
$ kubectl port-forward svc/argocd-server -n argocd 8443:443   # background
Forwarding from 127.0.0.1:8443 -> 8080
Forwarding from 127.0.0.1:8443 -> 8080
```

```console
$ argocd login localhost:8443 --username admin --insecure   # password from argocd admin initial-password, not recorded
'admin:login' logged in successfully
Context 'localhost:8443' updated
```

```console
$ argocd account list
NAME      ENABLED  CAPABILITIES
admin     true     login
reviewer  true     login
```

```console
$ argocd app get tasktracker-staging | grep -E "Target|Sync Status|Health Status"   # before the sync
  Target:           v1.2.0
Sync Status:        OutOfSync from v1.2.0 (ae71687)
Health Status:      Missing
```

```console
$ date
Sat Nov 28 03:59:59 PM +06 2026
$ argocd app sync tasktracker-staging
Name:               argocd/tasktracker-staging
Project:            dso202
Server:             https://kubernetes.default.svc
Namespace:          dso202-staging
URL:                https://localhost:8443/applications/tasktracker-staging
Source:
- Repo:             https://github.com/NamgyelHuk708/dso202-gitops.git
  Target:           v1.2.0
  Path:             charts/tasktracker
  Helm Values:      ../../environments/staging/values.yaml
SyncWindow:         Sync Allowed
Sync Policy:        Manual
Sync Status:        Synced to v1.2.0 (ae71687)
Health Status:      Healthy

Operation:          Sync
Sync Revision:      ae71687f05782b75713b7fdd7de6988872dfcdd0
Phase:              Succeeded
Start:              2026-11-28 16:00:00 +0600 +06
Finished:           2026-11-28 16:01:06 +0600 +06
Duration:           1m6s
Message:            successfully synced (no more tasks)

GROUP  KIND         NAMESPACE       NAME                        STATUS     HEALTH   HOOK      MESSAGE
       ConfigMap    dso202-staging  tasktracker-config          Synced                        configmap/tasktracker-config created
       ConfigMap    dso202-staging  tasktracker-frontend-nginx  Synced                        configmap/tasktracker-frontend-nginx created
       Service      dso202-staging  tasktracker-db              Synced     Healthy            service/tasktracker-db created
       Service      dso202-staging  tasktracker-frontend        Synced     Healthy            service/tasktracker-frontend created
       Service      dso202-staging  tasktracker-backend         Synced     Healthy            service/tasktracker-backend created
apps   StatefulSet  dso202-staging  tasktracker-db              Synced     Healthy            partitioned roll out complete: 1 new pods have been updated...
apps   Deployment   dso202-staging  tasktracker-backend         Synced     Healthy            deployment.apps/tasktracker-backend created
apps   Deployment   dso202-staging  tasktracker-frontend        Synced     Healthy            deployment.apps/tasktracker-frontend created
batch  Job          dso202-staging  tasktracker-smoke-test      Succeeded  Synced   PostSync  Reached expected number of succeeded pods
$ date
Sat Nov 28 04:01:07 PM +06 2026
```

The 8081 port-forward was started again after the sync.

### 9.8 Verify both environments (step 7)

```console
$ kubectl get applications -n argocd
NAME                  SYNC STATUS   HEALTH STATUS
platform-dev          Synced        Healthy
platform-staging      Synced        Healthy
root                  Synced        Healthy
sealed-secrets        Synced        Healthy
tasktracker-dev       Synced        Healthy
tasktracker-staging   Synced        Healthy
```

```console
$ argocd app get tasktracker-staging | grep -E 'Target|Sync Status|Health Status'
  Target:           v1.2.0
Sync Status:        Synced to v1.2.0 (ae71687)
Health Status:      Healthy
```

```console
$ kubectl get job -A
NAMESPACE        NAME                     STATUS     COMPLETIONS   DURATION   AGE
dso202-dev       tasktracker-smoke-test   Complete   1/1           5s         109s
dso202-staging   tasktracker-smoke-test   Complete   1/1           6s         16s
```

```console
$ kubectl logs job/tasktracker-smoke-test -n dso202-dev | head -c 150; echo
[{"id":1,"title":"Set up kind cluster","description":"Bring up the local cluster from Practical 1","status":"done","created_at":"2026-11-28T09:58:46.1
```

```console
$ kubectl logs job/tasktracker-smoke-test -n dso202-staging | head -c 150; echo
[{"id":1,"title":"Set up kind cluster","description":"Bring up the local cluster from Practical 1","status":"done","created_at":"2026-11-28T10:00:19.4
```

```console
$ kubectl get pods -n dso202-dev -o custom-columns=NAME:.metadata.name,STATUS:.status.phase,IMAGE:.spec.containers[0].image
NAME                                    STATUS      IMAGE
tasktracker-backend-8497749955-kgn2w    Running     namgyelhuk708/dso202-backend:1.1
tasktracker-db-0                        Running     sarojsanyasi/dso202-db:1.0
tasktracker-frontend-598ff64f97-jltrj   Running     namgyelhuk708/dso202-frontend:1.1
tasktracker-smoke-test-b777f            Succeeded   busybox:1.37
```

```console
$ kubectl get pods -n dso202-staging -o custom-columns=NAME:.metadata.name,STATUS:.status.phase,IMAGE:.spec.containers[0].image
NAME                                    STATUS      IMAGE
tasktracker-backend-78d86dccbf-f6qtp    Running     namgyelhuk708/dso202-backend:1.1
tasktracker-db-0                        Running     sarojsanyasi/dso202-db:1.0
tasktracker-frontend-7fd8bf5c78-trngk   Running     namgyelhuk708/dso202-frontend:1.1
tasktracker-smoke-test-qd7ds            Succeeded   busybox:1.37
```

```console
$ curl -s http://localhost:30080/api/status
{"status":"ok","db":"connected"}
```

```console
$ curl -s http://localhost:8081/api/status
{"status":"ok","db":"connected"}
```

```console
$ curl -s http://localhost:30080/ | grep '<h1>'
        <h1>Field&nbsp;Log&nbsp;v1.1</h1>
```

```console
$ curl -s http://localhost:8081/ | grep '<h1>'
        <h1>Field&nbsp;Log&nbsp;v1.1</h1>
```

Both smoke tests passed, and staging is at `v1.2.0 (ae71687)`, the same tag
as before the rebuild. As the brief warns, the database contents were lost:
both databases start again from their three seed rows (new `created_at`
times), and the tasks created in Task 5 are gone. One task was created in
each environment through the UI and read back after a reload:

```console
http://localhost:30080: POST /api/tasks -> HTTP 201
http://localhost:30080: after reload GET /api/tasks -> [{"id":4,"title":"Task 9 rebuild check (dev)","description":"created after rebuilding the cluster from Git (Task 9)","status":"pending","created_at":"2026-11-28T10:01:32.426Z"}]; h1 = "Field Log v1.1"
saved /home/namgyel/Desktop/SEM_7/DSO202/dso202-gitops/docs/screenshots/task9-dev-working.png
http://localhost:8081: POST /api/tasks -> HTTP 201
http://localhost:8081: after reload GET /api/tasks -> [{"id":4,"title":"Task 9 rebuild check (staging)","description":"created after rebuilding the cluster from Git (Task 9)","status":"pending","created_at":"2026-11-28T10:01:36.733Z"}]; h1 = "Field Log v1.1"
saved /home/namgyel/Desktop/SEM_7/DSO202/dso202-gitops/docs/screenshots/task9-staging-working.png
```

![Dev after the rebuild: "Field Log v1.1" with the new task "Task 9 rebuild check (dev)"](screenshots/task9-dev-working.png)

![Staging after the rebuild: "Field Log v1.1" with the new task "Task 9 rebuild check (staging)"](screenshots/task9-staging-working.png)

![Argo CD after the rebuild: all six Applications Synced and Healthy](screenshots/task9-apps-healthy.png)

**Total time from `kind create cluster` to a working dev frontend: 575 s
(9 min 35 s).**

### 9.9 Fresh key backup from the rebuilt cluster (step 8)

```console
$ kubectl get secret -n sealed-secrets -l sealedsecrets.bitnami.com/sealed-secrets-key -o name
secret/sealed-secrets-keydkwpk
```

```console
$ kubectl get secret -n sealed-secrets -l sealedsecrets.bitnami.com/sealed-secrets-key -o yaml > ../dso202-keys/sealing-key.backup.yaml
(written)
```

```console
$ chmod 600 ../dso202-keys/sealing-key.backup.yaml
```

```console
$ ls -l ../dso202-keys/
total 20
-rw------- 1 namgyel namgyel    43 Nov 27 20:35 a4-env.sh
-rw------- 1 namgyel namgyel 14199 Nov 28 16:01 sealing-key.backup.yaml
```

```console
$ kubectl apply --dry-run=client -f ../dso202-keys/sealing-key.backup.yaml -o name   # names only
secret/sealed-secrets-keydkwpk
```

```console
$ date   # end
Sat Nov 28 04:01:55 PM +06 2026
```

The rebuilt cluster still has exactly one key, the restored
`sealed-secrets-keydkwpk`. The file is larger than before (14199 against 7087
bytes) because the restored Secret now carries `kubectl apply`'s
last-applied-configuration annotation, a second copy of the same key.

### 9.10 Lost in the rebuild

- Database contents (see 9.8).
- The `reviewer` account's password. The account and all three RBAC rules
  came back from Git (`argocd-cm`, `argocd-rbac-cm`), but the password lived
  only in `argocd-secret`, which a new install regenerates (key names
  checked: only `admin.password` / `admin.passwordMtime`). It was not set
  again, because that is not a Task 9 step.
- The admin password (a new random one) and every CLI session.

Written answer Q6 is in README.md (draft).


## Task 10 (bonus)

Recorded 2026-11-28. `tasktracker-dev` converted to a two-source
Application, committed and pushed to `main` as `8a1c060`. The root
applied the new spec.

### 10.1 The changed Application file

```diff
diff --git a/argocd/applications/tasktracker-dev.yaml b/argocd/applications/tasktracker-dev.yaml
index c0a2f82..a256a07 100644
--- a/argocd/applications/tasktracker-dev.yaml
+++ b/argocd/applications/tasktracker-dev.yaml
@@ -5,6 +5,10 @@
 #               4.3.3 (health checks); Unit III 3.2 (Helm)
 # Purpose     : Deploys the Task Tracker Helm chart to the dev environment.
 #               Dev follows the tip of main and heals itself automatically.
+# Task 10     : Two sources (Unit IV 4.3.1, multi-source Applications): the
+#               chart is one source, the values file is read from a second,
+#               referenced source. Both point at main in this repository, so
+#               the rendered manifests are identical to the single-source form.
 # =============================================================================
 apiVersion: argoproj.io/v1alpha1
 kind: Application
@@ -22,19 +26,27 @@ metadata:
 spec:
   project: dso202
 
-  source:
-    repoURL: https://github.com/NamgyelHuk708/dso202-gitops.git
-    # Dev tracks a moving reference: every merge to main is deployed.
-    targetRevision: main
-    path: charts/tasktracker
-    helm:
-      # Fixed release name, so that object names are identical in every
-      # environment; the namespace is what distinguishes them.
-      releaseName: tasktracker
-      # Paths are relative to the chart directory (charts/tasktracker), so two
-      # levels up reaches the repository root.
-      valueFiles:
-        - ../../environments/dev/values.yaml
+  # 'sources' replaces 'source'; the two may not appear together.
+  sources:
+    # Source 1: the chart.
+    - repoURL: https://github.com/NamgyelHuk708/dso202-gitops.git
+      # Dev tracks a moving reference: every merge to main is deployed.
+      targetRevision: main
+      path: charts/tasktracker
+      helm:
+        # Fixed release name, so that object names are identical in every
+        # environment; the namespace is what distinguishes them.
+        releaseName: tasktracker
+        # $values is the root of the source with 'ref: values' below, so this
+        # path is relative to the repository root (no more ../../).
+        valueFiles:
+          - $values/environments/dev/values.yaml
+    # Source 2: only a reference for $values. It has no path, so it renders
+    # nothing itself. Its revision could differ from the chart's, e.g. a
+    # chart pinned to a tag with values following a branch.
+    - repoURL: https://github.com/NamgyelHuk708/dso202-gitops.git
+      targetRevision: main
+      ref: values
 
   destination:
     server: https://kubernetes.default.svc
```

`sources` replaces `source`. The second source has no `path`; it exists only
so it can be referred to as `$values`, which is the root of that source. The
values path is therefore relative to the repository root
(`$values/environments/dev/values.yaml`), not to the chart directory
(`../../environments/dev/values.yaml`).

### 10.2 Result

```console
$ argocd app get tasktracker-dev
Name:               argocd/tasktracker-dev
Project:            dso202
Server:             https://kubernetes.default.svc
Namespace:          dso202-dev
URL:                https://localhost:8443/applications/tasktracker-dev
Sources:
- Repo:             https://github.com/NamgyelHuk708/dso202-gitops.git
  Target:           main
  Path:             charts/tasktracker
  Helm Values:      $values/environments/dev/values.yaml
- Repo:             https://github.com/NamgyelHuk708/dso202-gitops.git
  Target:           main
  Ref:              values
SyncWindow:         Sync Allowed
Sync Policy:        Automated (Prune)
Sync Status:        Synced to main
Health Status:      Healthy

GROUP  KIND         NAMESPACE   NAME                        STATUS     HEALTH   HOOK      MESSAGE
       ConfigMap    dso202-dev  tasktracker-config          Synced                        configmap/tasktracker-config created
       ConfigMap    dso202-dev  tasktracker-frontend-nginx  Synced                        configmap/tasktracker-frontend-nginx created
       Service      dso202-dev  tasktracker-backend         Synced     Healthy            service/tasktracker-backend created
       Service      dso202-dev  tasktracker-db              Synced     Healthy            service/tasktracker-db created
       Service      dso202-dev  tasktracker-frontend        Synced     Healthy            service/tasktracker-frontend created
apps   StatefulSet  dso202-dev  tasktracker-db              Synced     Healthy            partitioned roll out complete: 1 new pods have been updated...
apps   Deployment   dso202-dev  tasktracker-backend         Synced     Healthy            deployment.apps/tasktracker-backend created
apps   Deployment   dso202-dev  tasktracker-frontend        Synced     Healthy            deployment.apps/tasktracker-frontend created
batch  Job          dso202-dev  tasktracker-smoke-test      Succeeded  Synced   PostSync  Reached expected number of succeeded pods
```

```console
$ kubectl get application tasktracker-dev -n argocd -o jsonpath='{.status.sourceTypes}  revisions={.status.sync.revisions}{"\n"}'
["Helm",""]  revisions=["8a1c060d8aafe6eaa5ca88ad0fa8354922c08169","8a1c060d8aafe6eaa5ca88ad0fa8354922c08169"]
```

```console
$ argocd app manifests tasktracker-dev --source live | grep -c '^kind:'
8
```

```console
$ kubectl get applications -n argocd
NAME                  SYNC STATUS   HEALTH STATUS
platform-dev          Synced        Healthy
platform-staging      Synced        Healthy
root                  Synced        Healthy
sealed-secrets        Synced        Healthy
tasktracker-dev       Synced        Healthy
tasktracker-staging   Synced        Healthy
```

```console
$ curl -s http://localhost:30080/api/status
{"status":"ok","db":"connected"}
```

`argocd app get` lists two **Sources**: the chart, with
`Helm Values: $values/...`, and the `Ref: values` source. The Application is
**Synced** and **Healthy**, and Argo CD compares one revision per source
(both `8a1c060`). Both sources point at `main` of the same repository, so the
rendered manifests are exactly the same as before. No resource changed and
no new sync was needed: the last sync shown is still the one from the Task 9
rebuild. `tasktracker-staging` is untouched (single source, tag `v1.2.0`).

![tasktracker-dev after the change: Healthy, Synced to main "and (1) more", i.e. two sources](screenshots/task10-dev-two-sources.png)

### 10.3 When separating the sources is useful

Separating the chart from the values pays off when the two change at
different speeds or are owned by different people. A typical case is a
platform team that publishes a vetted chart, often from its own repository or
Helm registry and pinned to a release tag, while each application team keeps
its environment values in a configuration repository it controls and changes
daily. With two sources, staging and production can pin the chart to a known
version (for example `targetRevision: v1.2.0` on the chart source) while their
values follow a branch. Raising a replica count or adding an `extraEnv` entry
is then a one-line change to the values repository: it needs no new chart
release, cannot accidentally pull in unreviewed template changes, and fits
the Argo CD guidance to keep configuration apart from application source. It
also lets one chart serve many environments or tenants without copying it,
and access can be split: only the platform team can change templates, while
application teams can change values. In this single-repository assignment
both sources point at `main`, so nothing changes in practice. The structure
is ready for that split, though: moving `environments/` to another
repository, or pinning the chart to a tag, is a change to one field of one
source.
