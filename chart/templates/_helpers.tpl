{{/*
Expand the name of the chart.
*/}}
{{- define "csqe.name" -}}
{{- .Chart.Name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels applied to every resource.
*/}}
{{- define "csqe.labels" -}}
helm.sh/chart: {{ .Chart.Name }}-{{ .Chart.Version }}
app.kubernetes.io/name: {{ include "csqe.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels for a given component.
Usage: {{ include "csqe.selectorLabels" (dict "root" . "component" "mcp-server") }}
*/}}
{{- define "csqe.selectorLabels" -}}
app.kubernetes.io/name: {{ include "csqe.name" .root }}
app.kubernetes.io/instance: {{ .root.Release.Name }}
app.kubernetes.io/component: {{ .component }}
{{- end }}

{{/*
Resolve the image tag: .Values.image.tag if set, else .Chart.AppVersion.
*/}}
{{- define "csqe.imageTag" -}}
{{- .Values.image.tag | default .Chart.AppVersion }}
{{- end }}

{{/*
Full image reference for a given component suffix.
Usage: {{ include "csqe.image" (dict "root" . "suffix" "") }}        → org/campaign-setting-query-engine:tag
       {{ include "csqe.image" (dict "root" . "suffix" "-pdf-worker") }}
*/}}
{{- define "csqe.image" -}}
{{- $reg := .root.Values.image.registry -}}
{{- $org := .root.Values.image.organization | required "image.organization is required" -}}
{{- $tag := include "csqe.imageTag" .root -}}
{{- printf "%s/%s/campaign-setting-query-engine%s:%s" $reg $org .suffix $tag }}
{{- end }}

{{/*
Fuseki endpoint — internal service or external override.
*/}}
{{- define "csqe.fusekiEndpoint" -}}
{{- if .Values.fuseki.enabled -}}
http://{{ .Release.Name }}-fuseki:3030/campaign
{{- else -}}
{{ .Values.fuseki.external.endpoint | required "fuseki.external.endpoint is required when fuseki.enabled=false" }}
{{- end }}
{{- end }}

{{/*
Redis URL — internal service or external override.
*/}}
{{- define "csqe.redisUrl" -}}
{{- if .Values.redis.enabled -}}
redis://{{ .Release.Name }}-redis:6379
{{- else -}}
{{ .Values.redis.external.url | required "redis.external.url is required when redis.enabled=false" }}
{{- end }}
{{- end }}

{{/*
MinIO endpoint — internal service or external override.
*/}}
{{- define "csqe.minioEndpoint" -}}
{{- if .Values.minio.enabled -}}
http://{{ .Release.Name }}-minio:9000
{{- else -}}
{{ .Values.minio.external.endpoint | required "minio.external.endpoint is required when minio.enabled=false" }}
{{- end }}
{{- end }}

{{- define "csqe.minioAccessKey" -}}
{{- if .Values.minio.enabled -}}
{{ .Values.minio.rootUser }}
{{- else -}}
{{ .Values.minio.external.accessKey }}
{{- end }}
{{- end }}

{{- define "csqe.minioSecretKey" -}}
{{- if .Values.minio.enabled -}}
{{ .Values.minio.rootPassword }}
{{- else -}}
{{ .Values.minio.external.secretKey }}
{{- end }}
{{- end }}

{{/*
LLM host for the graph-worker — in-cluster llm-server or external override.
*/}}
{{- define "csqe.llmHost" -}}
{{- if .Values.llmServer.enabled -}}
http://{{ .Release.Name }}-llm-server:{{ .Values.llmServer.port }}/v1
{{- else -}}
{{ .Values.graphWorker.llamaCppHost }}
{{- end }}
{{- end }}

{{/*
Ingress hostname for a component: explicit .host override, else a subdomain
of .Values.domain (or bare .Values.domain when prefix is empty).
Usage: {{ include "csqe.ingressHost" (dict "root" . "explicit" .Values.dashboard.ingress.host "prefix" "") }}
*/}}
{{- define "csqe.ingressHost" -}}
{{- if .explicit -}}
{{ .explicit }}
{{- else if .prefix -}}
{{ printf "%s.%s" .prefix .root.Values.domain }}
{{- else -}}
{{ .root.Values.domain }}
{{- end -}}
{{- end }}

{{/*
Ingress annotations for a component: user-supplied annotations, plus the
cert-manager ClusterIssuer annotation when certManager.enabled and the user
hasn't already set one.
Usage: {{ include "csqe.ingressAnnotations" (dict "root" . "annotations" .Values.dashboard.ingress.annotations) }}
*/}}
{{- define "csqe.ingressAnnotations" -}}
{{- $annotations := .annotations | default dict -}}
{{- if and .root.Values.certManager.enabled (not (hasKey $annotations "cert-manager.io/cluster-issuer")) -}}
{{- $annotations = merge (dict "cert-manager.io/cluster-issuer" (printf "%s-letsencrypt" .root.Release.Name)) $annotations -}}
{{- end -}}
{{- if $annotations }}
{{- toYaml $annotations }}
{{- end -}}
{{- end }}

{{/*
Ingress TLS block for a component: explicit .tls override, else an
auto-generated single-host entry when certManager.enabled.
Usage: {{ include "csqe.ingressTls" (dict "root" . "tls" .Values.dashboard.ingress.tls "host" $host "secretName" (printf "%s-dashboard-tls" .Release.Name)) }}
*/}}
{{- define "csqe.ingressTls" -}}
{{- if .tls -}}
{{- toYaml .tls -}}
{{- else if and .root.Values.certManager.enabled .host -}}
- hosts:
    - {{ .host }}
  secretName: {{ .secretName }}
{{- end -}}
{{- end }}

{{/*
Data version folder for serve mode: "v<major>.<minor>" of the server image tag.
*/}}
{{- define "csqe.dataVersion" -}}
{{- $tag := include "csqe.imageTag" . -}}
{{- $mm := regexFind "^[0-9]+\\.[0-9]+" $tag -}}
{{- if not $mm -}}
{{- fail (printf "serve.enabled needs an x.y.z image tag to pick the backup folder, got %q. Set image.tag to the server version, e.g. 0.2.1." $tag) -}}
{{- end -}}
{{- printf "v%s" $mm -}}
{{- end }}
