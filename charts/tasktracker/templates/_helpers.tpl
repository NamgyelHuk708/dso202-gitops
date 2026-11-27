{{/*
=============================================================================
File        : charts/tasktracker/templates/_helpers.tpl
Assignment  : DSO202 Assignment 4
Descriptor  : Unit III 3.2 - Helm charts (named templates)
Purpose     : Named templates shared by every file in templates/. Files
              starting with "_" never render as objects. Every name is
              prefixed with the chart name because named templates are global
              across subcharts. Object names are built here once, so the
              ConfigMap, the nginx proxy and the Services always agree.
=============================================================================
*/}}

{{/* tasktracker.name: chart name, or nameOverride. */}}
{{- define "tasktracker.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
tasktracker.fullname: base name of every object. Truncated to 63 chars
(DNS label limit). If the release name already contains the chart name
(e.g. tasktracker-dev) it is used alone, avoiding tasktracker-dev-tasktracker.
*/}}
{{- define "tasktracker.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/* tasktracker.chart: "<name>-<version>" for the helm.sh/chart label. */}}
{{- define "tasktracker.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
tasktracker.environment: stops rendering with a clear message when no
environment is chosen, so no object is ever produced without one.
*/}}
{{- define "tasktracker.environment" -}}
{{- required "environment must be set (dev or staging): pass -f environments/<env>/values.yaml" .Values.environment }}
{{- end }}

{{/*
tasktracker.selectorLabels: the SMALL, STABLE set that selectors use.
Call with (dict "ctx" . "component" "backend"). Never put the chart or app
version here: Deployment/StatefulSet selectors are immutable, so a label
that changes between releases would break every upgrade.
*/}}
{{- define "tasktracker.selectorLabels" -}}
app.kubernetes.io/name: {{ include "tasktracker.name" .ctx }}
app.kubernetes.io/instance: {{ .ctx.Release.Name }}
app.kubernetes.io/component: {{ .component }}
{{- end }}

{{/* tasktracker.labels: full recommended label set for every object. */}}
{{- define "tasktracker.labels" -}}
helm.sh/chart: {{ include "tasktracker.chart" .ctx }}
{{ include "tasktracker.selectorLabels" . }}
app.kubernetes.io/version: {{ .ctx.Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .ctx.Release.Service }}
app.kubernetes.io/part-of: tasktracker
app.kubernetes.io/environment: {{ include "tasktracker.environment" .ctx | quote }}
{{- end }}

{{/*
tasktracker.image: "<repository>:<tag>". Call with (dict "ctx" . "img" .Values.images.backend).
The tag is required and has no fallback (contract C1). Assignment 3 fell back
to .Chart.AppVersion; that put a tag inside the chart, so a release could
happen without a values change and the deployed version could not be read
from environments/<env>/values.yaml. A release is now exactly one tag edit.
*/}}
{{- define "tasktracker.image" -}}
{{- printf "%s:%s" .img.repository (required (printf "images.%s.tag must be set in environments/<env>/values.yaml" .name) .img.tag) }}
{{- end }}

{{/* Names of the objects that other templates refer to - one source of truth. */}}
{{- define "tasktracker.dbName" -}}{{ include "tasktracker.fullname" . }}-db{{- end }}
{{- define "tasktracker.backendName" -}}{{ include "tasktracker.fullname" . }}-backend{{- end }}
{{- define "tasktracker.frontendName" -}}{{ include "tasktracker.fullname" . }}-frontend{{- end }}
{{- define "tasktracker.configName" -}}{{ include "tasktracker.fullname" . }}-config{{- end }}
{{- define "tasktracker.nginxConfigName" -}}{{ include "tasktracker.fullname" . }}-frontend-nginx{{- end }}
{{/*
tasktracker.secretName: the Secret is NOT rendered by this chart (contract C3).
It is created in the namespace by the Sealed Secrets controller from a
SealedSecret in platform/<env>/, so the chart only needs its name. Rendering
stops if the name is missing, instead of producing Pods that can never start.
*/}}
{{- define "tasktracker.secretName" -}}
{{- required "existingSecret must be set: the name of the Secret holding the database credentials" .Values.existingSecret }}
{{- end }}

{{/*
tasktracker.configChecksums: Pod annotation holding a hash of the rendered
ConfigMap. Any content change -> new hash -> new Pod template -> rolling
update. Without it, a ConfigMap change never restarts the Pods.
There is no checksum/secret any more: the chart no longer renders the Secret
(chart contract C3), so Helm has nothing to hash.
*/}}
{{- define "tasktracker.configChecksums" -}}
checksum/config: {{ include (print .Template.BasePath "/configmap.yaml") . | sha256sum }}
{{- end }}
