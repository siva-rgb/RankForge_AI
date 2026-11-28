{{- define "rf.labels" -}}
app.kubernetes.io/part-of: rankforge
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ .Chart.Name }}-{{ .Chart.Version }}
{{- end -}}

{{- define "rf.image" -}}
{{ .image.repository }}:{{ .image.tag | default .root.Values.gitSha }}
{{- end -}}

{{- define "rf.podSecurity" -}}
securityContext:
  runAsNonRoot: true
  seccompProfile: { type: RuntimeDefault }
{{- end -}}

{{- define "rf.containerSecurity" -}}
securityContext:
  allowPrivilegeEscalation: false
  capabilities: { drop: [ALL] }
{{- end -}}
