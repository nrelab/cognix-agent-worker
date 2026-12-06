{{- define "cognix-agent-worker.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "cognix-agent-worker.fullname" -}}
{{- if .Values.fullnameOverride -}}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- $name := include "cognix-agent-worker.name" . -}}
{{- if contains $name .Release.Name -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{- define "cognix-agent-worker.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "cognix-agent-worker.selectorLabels" -}}
app.kubernetes.io/name: {{ include "cognix-agent-worker.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{- define "cognix-agent-worker.labels" -}}
helm.sh/chart: {{ include "cognix-agent-worker.chart" . }}
{{ include "cognix-agent-worker.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end -}}

{{- define "cognix-agent-worker.serviceAccountName" -}}
{{- if .Values.serviceAccount.create -}}
{{- default (include "cognix-agent-worker.fullname" .) .Values.serviceAccount.name -}}
{{- else -}}
{{- required "serviceAccount.name is required when serviceAccount.create=false" .Values.serviceAccount.name -}}
{{- end -}}
{{- end -}}

{{- define "cognix-agent-worker.apiKeySecretName" -}}
{{- if .Values.cognix.apiKeySecret.create -}}
{{- default (printf "%s-api-key" (include "cognix-agent-worker.fullname" .)) .Values.cognix.apiKeySecret.name -}}
{{- else -}}
{{- required "cognix.apiKeySecret.name is required when cognix.apiKeySecret.create=false" .Values.cognix.apiKeySecret.name -}}
{{- end -}}
{{- end -}}
