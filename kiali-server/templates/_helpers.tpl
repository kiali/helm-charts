{{/* vim: set filetype=mustache: */}}

{{/*
Create a default fully qualified instance name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
To simulate the way the operator works, use deployment.instance_name.
*/}}
{{- define "kiali-server.fullname" -}}
{{- .Values.deployment.instance_name | trunc 63 }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "kiali-server.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Determine if on OpenShift (when debugging the chart for OpenShift use-cases, set "simulateOpenShift")
*/}}
{{- define "kiali-server.isOpenShift" -}}
{{- .Values.isOpenShift | default (.Capabilities.APIVersions.Has "operator.openshift.io/v1") -}}
{{- end }}

{{/*
Determine if this render is connected to a live OpenShift cluster, meaning a helm
lookup that returns no object can only mean the object could not be read (RBAC,
connectivity) - never that it does not exist. API discovery
(.Capabilities.APIVersions) only contains the OpenShift api groups on connected
renders (helm install/upgrade, helm install --dry-run=server); offline renders
(helm template, or --dry-run which makes no cluster connections) only know the
built-in "v1" group. Tests can simulate the live state with
"--api-versions operator.openshift.io/v1" (the lookup still returns nothing
there, which is exactly the unreadable case being tested).
*/}}
{{- define "kiali-server.isOpenShiftLive" -}}
{{- .Capabilities.APIVersions.Has "operator.openshift.io/v1" -}}
{{- end }}

{{/*
Identifies the log_level.
*/}}
{{- define "kiali-server.logLevel" -}}
{{- .Values.deployment.logger.log_level -}}
{{- end }}

{{/*
Common labels
*/}}
{{- define "kiali-server.labels" -}}
{{- if .Values.deployment.extra_labels }}
{{ toYaml .Values.deployment.extra_labels }}
{{- end }}
helm.sh/chart: {{ include "kiali-server.chart" . }}
app: kiali
{{ include "kiali-server.selectorLabels" . }}
version: {{ .Values.deployment.version_label | default .Chart.AppVersion | quote }}
app.kubernetes.io/version: {{ .Values.deployment.version_label | default .Chart.AppVersion | quote }}
app.kubernetes.io/part-of: "kiali"
{{- end }}

{{/*
Selector labels
*/}}
{{- define "kiali-server.selectorLabels" -}}
app.kubernetes.io/name: kiali
app.kubernetes.io/instance: {{ include "kiali-server.fullname" . }}
{{- end }}

{{/*
Determine the default login token signing key.
*/}}
{{- define "kiali-server.login_token.signing_key" -}}
{{- if .Values.login_token.signing_key }}
  {{- .Values.login_token.signing_key }}
{{- else }}
  {{- randAlphaNum 32 }}
{{- end }}
{{- end }}

{{/*
Determine the default web root.
*/}}
{{- define "kiali-server.server.web_root" -}}
{{- if .Values.server.web_root  }}
  {{- if (eq .Values.server.web_root "/") }}
    {{- .Values.server.web_root }}
  {{- else }}
    {{- .Values.server.web_root | trimSuffix "/" }}
  {{- end }}
{{- else }}
  {{- if eq "true" (include "kiali-server.isOpenShift" .) }}
    {{- "/" }}
  {{- else }}
    {{- "/kiali" }}
  {{- end }}
{{- end }}
{{- end }}

{{/*
Determine the default identity cert file. There is no default if on k8s; only on OpenShift.
*/}}
{{- define "kiali-server.identity.cert_file" -}}
{{- if hasKey .Values.identity "cert_file" }}
  {{- .Values.identity.cert_file }}
{{- else }}
  {{- if eq "true" (include "kiali-server.isOpenShift" .) }}
    {{- "/kiali-cert/tls.crt" }}
  {{- else }}
    {{- "" }}
  {{- end }}
{{- end }}
{{- end }}

{{/*
Determine the default identity private key file. There is no default if on k8s; only on OpenShift.
*/}}
{{- define "kiali-server.identity.private_key_file" -}}
{{- if hasKey .Values.identity "private_key_file" }}
  {{- .Values.identity.private_key_file }}
{{- else }}
  {{- if eq "true" (include "kiali-server.isOpenShift" .) }}
    {{- "/kiali-cert/tls.key" }}
  {{- else }}
    {{- "" }}
  {{- end }}
{{- end }}
{{- end }}

{{/*
Determine the default deployment.ingress.enabled. Disable it on k8s; enable it on OpenShift.
*/}}
{{- define "kiali-server.deployment.ingress.enabled" -}}
{{- if hasKey .Values.deployment.ingress "enabled" }}
  {{- .Values.deployment.ingress.enabled }}
{{- else }}
  {{- if eq "true" (include "kiali-server.isOpenShift" .) }}
    {{- true }}
  {{- else }}
    {{- false }}
  {{- end }}
{{- end }}
{{- end }}

{{/*
Determine the auth strategy to use - default is "token" on Kubernetes and "openshift" on OpenShift.
*/}}
{{- define "kiali-server.auth.strategy" -}}
{{- if .Values.auth.strategy }}
  {{- if (and ((and (eq .Values.auth.strategy "openshift") (not .Values.kiali_route_url))) (not .Values.auth.openshift.redirect_uris)) }}
    {{- if not (and .Values.deployment.remote_cluster_resources_only .Values.auth.openshift.impersonation.enabled) }}
    {{- fail "You did not define what the Kiali Route URL will be (--set kiali_route_url=...). Without this set, the openshift auth strategy will not work. Either (a) set that, (b) explicitly define redirect URIs via --set auth.openshift.redirect_uris, or (c) use a different auth strategy via the --set auth.strategy=... option." }}
    {{- end }}
  {{- end }}
  {{- .Values.auth.strategy }}
{{- else }}
  {{- if eq "true" (include "kiali-server.isOpenShift" .) }}
    {{- if (and (not .Values.kiali_route_url) (not .Values.auth.openshift.redirect_uris)) }}
      {{- if not (and .Values.deployment.remote_cluster_resources_only .Values.auth.openshift.impersonation.enabled) }}
      {{- fail "You did not define what the Kiali Route URL will be (--set kiali_route_url=...). Without this set, the openshift auth strategy will not work. Either (a) set that, (b) explicitly define redirect URIs via --set auth.openshift.redirect_uris, or (c) use a different auth strategy via the --set auth.strategy=... option." }}
      {{- end }}
    {{- end }}
    {{- "openshift" }}
  {{- else }}
    {{- "token" }}
  {{- end }}
{{- end }}
{{- end }}

{{/*
Determine the default deployment.tls_config.source.
- If user sets it, honor it.
- Otherwise: "auto" on OpenShift (to read TLSSecurityProfile), "config" elsewhere.
*/}}
{{- define "kiali-server.deployment.tls_config.source" -}}
{{- if .Values.deployment.tls_config.source }}
  {{- .Values.deployment.tls_config.source }}
{{- else }}
  {{- if eq "true" (include "kiali-server.isOpenShift" .) }}
    {{- "auto" }}
  {{- else }}
    {{- "config" }}
  {{- end }}
{{- end }}
{{- end }}

{{/*
Determine the effective cluster TLS adherence (APIServer/cluster spec.tlsAdherence,
config.openshift.io/v1). Valid values are "LegacyAdheringComponentsOnly" (the
documented default when the field is absent) and "StrictAllComponents".
- The live value is read via lookup, which only works on connected renders
  (helm install/upgrade, --dry-run=server); offline renders (helm template,
  --dry-run with no cluster connections) return empty, which means legacy.
- Fails closed on live OpenShift renders: APIServer/cluster is a singleton that
  always exists, so a lookup that returns no object there means the adherence
  could not be obtained (RBAC, connectivity) - the render fails rather than
  guess legacy, the same rule the kiali-operator enforces when it cannot read
  the object. This helper is only invoked when the chart asks for an explicit
  TLS config (see kiali-server.deployment.tls_config.validate), so auto-source
  installs are unaffected.
- The simulateTlsAdherence value (--set only, for tests/debugging - the same pattern
  as the isOpenShift value) can only simulate a NON-LEGACY adherence: setting it to
  "LegacyAdheringComponentsOnly" is a no-op that cannot relax a non-legacy live
  value, so it can never be used to bypass the adherence gate (see
  kiali-server.deployment.tls_config.validate). Its worst effect is failing your
  own install - the render is rejected and nothing deploys; it can never
  silently weaken the gate.
Returns the adherence string; empty means the field is not set (legacy default).
*/}}
{{- define "kiali-server.cluster.tlsAdherence" -}}
{{- $live := "" }}
{{- if eq "true" (include "kiali-server.isOpenShift" .) }}
  {{- $apiserver := lookup "config.openshift.io/v1" "APIServer" "" "cluster" }}
  {{- if $apiserver }}
    {{- $live = dig "spec" "tlsAdherence" "" $apiserver }}
  {{- else if eq "true" (include "kiali-server.isOpenShiftLive" .) }}
    {{- fail "APIServer/cluster could not be read, so the cluster TLS adherence cannot be determined while deployment.tls_config.source is 'config'. Retry the install, or set deployment.tls_config.source to 'auto' so Kiali follows the cluster TLS security profile. Nothing was installed." }}
  {{- end }}
{{- end }}
{{- $sim := .Values.simulateTlsAdherence | default "" }}
{{- if and (ne $sim "") (ne $sim "LegacyAdheringComponentsOnly") }}
  {{- $sim }}
{{- else }}
  {{- $live }}
{{- end }}
{{- end }}

{{/*
Validate deployment.tls_config.source against the cluster TLS adherence.
OpenShift clusters can pin a cluster-wide TLS adherence: under StrictAllComponents
every component must honor the cluster TLS security profile, so an explicit TLS
config (source "config") is not allowed - the same rule the kiali-operator
enforces. Any value other than exactly "LegacyAdheringComponentsOnly" (including
"StrictAllComponents" and unknown future enum values) fails closed, which is the
forward-compatibility rule the API itself prescribes.
The adherence is only looked up (and only able to fail the render) when the chart
asks for an explicit TLS config on OpenShift - auto-source installs never read
APIServer/cluster here, the same conditionality the kiali-operator uses.
Note: helm has no reconcile loop - this gate only fires at install/upgrade render
time. Offline renders (helm template, --dry-run with no cluster connections)
cannot read the adherence, so the gate is inert there; connected renders that
cannot obtain it fail closed (see kiali-server.cluster.tlsAdherence).
*/}}
{{- define "kiali-server.deployment.tls_config.validate" -}}
{{- if and (eq "true" (include "kiali-server.isOpenShift" .)) (eq "config" (include "kiali-server.deployment.tls_config.source" .)) }}
  {{- $adherence := include "kiali-server.cluster.tlsAdherence" . }}
  {{- if and (ne $adherence "") (ne $adherence "LegacyAdheringComponentsOnly") }}
    {{- fail (printf "The cluster TLS adherence is [%s] (APIServer/cluster spec.tlsAdherence); deployment.tls_config.source may not be 'config'. Remove the setting (or set it to 'auto') so Kiali follows the cluster TLS security profile, or ask your cluster admin to set the adherence to LegacyAdheringComponentsOnly." $adherence) }}
  {{- end }}
{{- end }}
{{- end }}

{{/*
Autodetect remote cluster secrets if enabled - looks for secrets in the same namespace where Kiali is installed.
Note that this will ignore any secret named "kiali-multi-cluster-secret" because that will optionally be mounted always.
Returns a JSON dict whose keys are the cluster names and values are the cluster secret data.
*/}}
{{- define "kiali-server.remote-cluster-secrets" -}}
{{- $theDict := dict }}
{{- if .Values.clustering.autodetect_secrets.enabled }}
  {{- $secretLabelToLookFor := (regexSplit "=" .Values.clustering.autodetect_secrets.label 2) }}
  {{- $secretLabelNameToLookFor := first $secretLabelToLookFor }}
  {{- $secretLabelValueToLookFor := last $secretLabelToLookFor }}
  {{- range $i, $secret := (lookup "v1" "Secret" .Release.Namespace "").items }}
    {{- if ne $secret.metadata.name "kiali-multi-cluster-secret" }}
      {{- if (and (and (hasKey $secret.metadata "labels") (hasKey $secret.metadata.labels $secretLabelNameToLookFor)) (eq (get $secret.metadata.labels $secretLabelNameToLookFor) ($secretLabelValueToLookFor))) }}
        {{- $clusterName := $secret.metadata.name }}
        {{- if (and (hasKey $secret.metadata "annotations") (hasKey $secret.metadata.annotations "kiali.io/cluster")) }}
          {{- $clusterName = get $secret.metadata.annotations "kiali.io/cluster" }}
        {{- end }}
        {{- $theDict = set $theDict $clusterName $secret.metadata.name }}
      {{- end }}
    {{- end }}
  {{- end }}
{{- end }}
{{- $theDict | toJson }}
{{- end }}

{{/*
Returns true if the given resource kind is in .Values.skipResources
This aborts if .Values.skipResources has invalid values.
*/}}
{{- define "kiali-server.isSkippedResource" -}}
  {{- $validSkipResources := dict "clusterrole" true "clusterrolebinding" true "sa" true }}
  {{- $ctx := .ctx }}
  {{- $name := .name }}
  {{- range $i, $item := $ctx.Values.skipResources }}
    {{- if not (hasKey $validSkipResources $item) }}
      {{- fail (printf "Aborting due to an invalid entry [%q] in skipResources: %q. Valid list item values are: %q" $item $ctx.Values.skipResources (keys $validSkipResources)) }}
    {{- end }}
  {{- end }}
  {{- has $name $ctx.Values.skipResources }}
{{- end }}

{{/*
Returns a list of all secret-backed volume names that require read-only protection.
This centralizes the logic for identifying protected volumes used by both
secureContainers and secureInitContainers helpers.
Returns a JSON array that must be parsed with fromJsonArray.
*/}}
{{- define "kiali-server.secret-volume-names" -}}
{{- $secretVolumes := list }}
{{- /* Core Kiali secrets */ -}}
{{- $secretVolumes = append $secretVolumes (printf "%s-secret" (include "kiali-server.fullname" .)) }}
{{- $secretVolumes = append $secretVolumes (printf "%s-cert" (include "kiali-server.fullname" .)) }}
{{- $secretVolumes = append $secretVolumes "kiali-multi-cluster-secret" }}
{{- /* Custom secrets (non-CSI only) */ -}}
{{- range .Values.deployment.custom_secrets }}
  {{- if not .csi }}
    {{- $secretVolumes = append $secretVolumes .name }}
  {{- end }}
{{- end }}
{{- /* Remote cluster secrets from autodetection */ -}}
{{- range $key, $val := (include "kiali-server.remote-cluster-secrets" .) | fromJson }}
  {{- $secretVolumes = append $secretVolumes $key }}
{{- end }}
{{- /* Explicitly configured cluster secrets */ -}}
{{- range .Values.clustering.clusters }}
  {{- if and (.secret_name) (ne .secret_name "kiali-multi-cluster-secret") }}
    {{- $secretVolumes = append $secretVolumes .name }}
  {{- end }}
{{- end }}
{{- /* Auto-detected credential secrets */ -}}
{{- range $name, $config := (include "kiali-server.credential-secrets" .) | fromJson }}
  {{- $secretVolumes = append $secretVolumes $name }}
{{- end }}
{{- $secretVolumes | toJson }}
{{- end }}

{{/*
Apply security guardrails to user-defined containers.
This enforces the same restrictive security context as the main Kiali container,
ensures secret-backed volumes are mounted read-only, and validates volume mount security.
*/}}
{{- define "kiali-server.secureContainers" -}}
{{- $securedContainers := list }}
{{- $mandatorySecurityContext := dict "allowPrivilegeEscalation" false "privileged" false "readOnlyRootFilesystem" true "runAsNonRoot" true "seccompProfile" (dict "type" "RuntimeDefault") "capabilities" (dict "drop" (list "ALL")) }}
{{- $secretVolumes := include "kiali-server.secret-volume-names" . | fromJsonArray }}
{{- /* Validate containers don't mount secret volumes read-write */ -}}
{{- range .Values.deployment.additional_pod_containers_yaml }}
  {{- if hasKey . "volumeMounts" }}
    {{- range .volumeMounts }}
      {{- if and (has .name $secretVolumes) (hasKey . "readOnly") (not .readOnly) }}
        {{- fail (printf "User-defined container cannot mount secret-backed volume [%s] as read-write. This volume must be mounted read-only for security." .name) }}
      {{- end }}
    {{- end }}
  {{- end }}
{{- end }}
{{- /* Apply security guardrails to each container */ -}}
{{- range .Values.deployment.additional_pod_containers_yaml }}
  {{- $container := . }}
  {{- /* Apply mandatory security context */ -}}
  {{- $container = mergeOverwrite $container (dict "securityContext" $mandatorySecurityContext) }}
  {{- /* Secure volume mounts */ -}}
  {{- if hasKey $container "volumeMounts" }}
    {{- $securedMounts := list }}
    {{- range $container.volumeMounts }}
      {{- $mount := . }}
      {{- /* Force read-only for secret-backed volumes */ -}}
      {{- if has $mount.name $secretVolumes }}
        {{- $mount = mergeOverwrite $mount (dict "readOnly" true) }}
      {{- end }}
      {{- $securedMounts = append $securedMounts $mount }}
    {{- end }}
    {{- $container = mergeOverwrite $container (dict "volumeMounts" $securedMounts) }}
  {{- end }}
  {{- $securedContainers = append $securedContainers $container }}
{{- end }}
{{- $securedContainers | toYaml }}
{{- end }}

{{/*
Apply security guardrails to user-defined initContainers.
This enforces the same restrictive security context as the main Kiali container,
ensures secret-backed volumes are mounted read-only, and validates volume mount security.
*/}}
{{- define "kiali-server.secureInitContainers" -}}
{{- $securedInitContainers := list }}
{{- $mandatorySecurityContext := dict "allowPrivilegeEscalation" false "privileged" false "readOnlyRootFilesystem" true "runAsNonRoot" true "seccompProfile" (dict "type" "RuntimeDefault") "capabilities" (dict "drop" (list "ALL")) }}
{{- $secretVolumes := include "kiali-server.secret-volume-names" . | fromJsonArray }}
{{- /* Validate initContainers don't mount secret volumes read-write */ -}}
{{- range .Values.deployment.additional_pod_init_containers_yaml }}
  {{- if hasKey . "volumeMounts" }}
    {{- range .volumeMounts }}
      {{- if and (has .name $secretVolumes) (hasKey . "readOnly") (not .readOnly) }}
        {{- fail (printf "User-defined initContainer cannot mount secret-backed volume [%s] as read-write. This volume must be mounted read-only for security." .name) }}
      {{- end }}
    {{- end }}
  {{- end }}
{{- end }}
{{- /* Apply security guardrails to each initContainer */ -}}
{{- range .Values.deployment.additional_pod_init_containers_yaml }}
  {{- $container := . }}
  {{- /* Apply mandatory security context */ -}}
  {{- $container = mergeOverwrite $container (dict "securityContext" $mandatorySecurityContext) }}
  {{- /* Secure volume mounts */ -}}
  {{- if hasKey $container "volumeMounts" }}
    {{- $securedMounts := list }}
    {{- range $container.volumeMounts }}
      {{- $mount := . }}
      {{- /* Force read-only for secret-backed volumes */ -}}
      {{- if has $mount.name $secretVolumes }}
        {{- $mount = mergeOverwrite $mount (dict "readOnly" true) }}
      {{- end }}
      {{- $securedMounts = append $securedMounts $mount }}
    {{- end }}
    {{- $container = mergeOverwrite $container (dict "volumeMounts" $securedMounts) }}
  {{- end }}
  {{- $securedInitContainers = append $securedInitContainers $container }}
{{- end }}
{{- $securedInitContainers | toYaml }}
{{- end }}

{{/*
Determine whether a discovery selector is in the "name form" used for access
scoping in non-cluster-wide-access installs, and extract the namespace names it
selects. A selector is in name form when it carries either a single matchLabels
entry on kubernetes.io/metadata.name, or a single In-matchExpression on that
key; any other shape (including a selector carrying both, any other label, or
any other operator) is not. Pass in a dict with key "selector"; returns a JSON
object with:
  - names:  the selected namespace names (non-empty values only, deduplicated)
  - valid:  true when the selector is in name form and names at least one namespace
  - error:  a message for a value of the wrong type (a non-string), which callers
            fail on; other invalid shapes set valid=false with no error, leaving
            the caller free to fail (override validation) or skip (offline
            default selectors, which cannot fail without breaking previews of
            online installs)
*/}}
{{- define "kiali-server.name-form-selector" -}}
{{- $names := list }}
{{- $valid := false }}
{{- $error := "" }}
{{- if and .selector.matchLabels (not .selector.matchExpressions) (eq (len .selector.matchLabels) 1) (hasKey .selector.matchLabels "kubernetes.io/metadata.name") }}
  {{- $name := index .selector.matchLabels "kubernetes.io/metadata.name" }}
  {{- if not (kindIs "string" $name) }}
    {{- $error = printf "the kubernetes.io/metadata.name value must be a string, got %v" (kindOf $name) }}
  {{- else if not (empty $name) }}
    {{- $valid = true }}
    {{- $names = append $names $name }}
  {{- end }}
{{- else if and .selector.matchExpressions (not .selector.matchLabels) (eq (len .selector.matchExpressions) 1) }}
  {{- $expr := index .selector.matchExpressions 0 }}
  {{- if and (eq $expr.key "kubernetes.io/metadata.name") (eq $expr.operator "In") }}
    {{- $allValid := true }}
    {{- range $value := $expr.values }}
      {{- if not (kindIs "string" $value) }}
        {{- $error = printf "In-matchExpression values must be strings, got %v" (kindOf $value) }}
        {{- $allValid = false }}
      {{- else if empty $value }}
        {{- $allValid = false }}
      {{- else if not (has $value $names) }}
        {{- $names = append $names $value }}
      {{- end }}
    {{- end }}
    {{- if and $allValid (gt (len $names) 0) }}
      {{- $valid = true }}
    {{- end }}
  {{- end }}
{{- end }}
{{- dict "valid" $valid "names" $names "error" $error | toJson }}
{{- end }}

{{/*
Get the list of accessible namespaces when cluster_wide_access is false.
With a live cluster (helm install/upgrade) the discovery selectors are matched
against the cluster's namespaces. Without one (helm template, e.g. GitOps) only
name-form selectors - those naming explicit namespaces - can be resolved, and
other selector forms contribute nothing (see the namespace management docs).
It always includes the Kiali deployment namespace.
Note: The Istio control plane namespace should be included by the user in the defined discovery_selectors
Returns a comma-separated string of namespace names.
*/}}
{{- define "kiali-server.accessible-namespaces" -}}
{{- $namespaces := list }}
{{- $kialiNamespace := .Release.Namespace }}
{{- if .Values.deployment.cluster_wide_access }}
  {{- /* When cluster_wide_access is true, this function should not be called */ -}}
  {{- fail "kiali-server.accessible-namespaces should only be called when cluster_wide_access is false" }}
{{- else }}
  {{- /* Always include Kiali's own namespace */ -}}
  {{- $namespaces = append $namespaces $kialiNamespace }}
  {{- /* Process discovery selectors if they are defined */ -}}
  {{- if and .Values.deployment.discovery_selectors .Values.deployment.discovery_selectors.default }}
    {{- /* Note: lookup only works with helm install/upgrade, not helm template. When */ -}}
    {{- /* it returns nothing, the else branch below resolves name-form selectors. */ -}}
    {{- $allNamespaces := lookup "v1" "Namespace" "" "" }}
    {{- if $allNamespaces }}
      {{- if kindIs "map" $allNamespaces }}
        {{- if hasKey $allNamespaces "items" }}
          {{- range $selector := .Values.deployment.discovery_selectors.default }}
            {{- range $ns := $allNamespaces.items }}
              {{- $labelsMatch := true }}
              {{- $exprsMatch := true }}
              {{- if $ns.metadata.labels }}
                {{- if $selector.matchLabels }}
                  {{- $labelsMatch = false }}
                  {{- $allLabelsMatch := true }}
                  {{- range $key, $value := $selector.matchLabels }}
                    {{- if not (hasKey $ns.metadata.labels $key) }}
                      {{- $allLabelsMatch = false }}
                    {{- else if ne (get $ns.metadata.labels $key) $value }}
                      {{- $allLabelsMatch = false }}
                    {{- end }}
                  {{- end }}
                  {{- if $allLabelsMatch }}
                    {{- $labelsMatch = true }}
                  {{- end }}
                {{- end }}
                {{- if $selector.matchExpressions }}
                  {{- $exprsMatch = false }}
                  {{- $allExprsMatch := true }}
                  {{- range $expr := $selector.matchExpressions }}
                    {{- if eq $expr.operator "In" }}
                      {{- if hasKey $ns.metadata.labels $expr.key }}
                        {{- if not (has (get $ns.metadata.labels $expr.key) $expr.values) }}
                          {{- $allExprsMatch = false }}
                        {{- end }}
                      {{- else }}
                        {{- $allExprsMatch = false }}
                      {{- end }}
                    {{- else if eq $expr.operator "NotIn" }}
                      {{- if hasKey $ns.metadata.labels $expr.key }}
                        {{- if has (get $ns.metadata.labels $expr.key) $expr.values }}
                          {{- $allExprsMatch = false }}
                        {{- end }}
                      {{- end }}
                    {{- else if eq $expr.operator "Exists" }}
                      {{- if not (hasKey $ns.metadata.labels $expr.key) }}
                        {{- $allExprsMatch = false }}
                      {{- end }}
                    {{- else if eq $expr.operator "DoesNotExist" }}
                      {{- if hasKey $ns.metadata.labels $expr.key }}
                        {{- $allExprsMatch = false }}
                      {{- end }}
                    {{- end }}
                  {{- end }}
                  {{- if $allExprsMatch }}
                    {{- $exprsMatch = true }}
                  {{- end }}
                {{- end }}
              {{- end }}
              {{- if and $labelsMatch $exprsMatch }}
                {{- if not (has $ns.metadata.name $namespaces) }}
                  {{- $namespaces = append $namespaces $ns.metadata.name }}
                {{- end }}
              {{- end }}
            {{- end }}
          {{- end }}
        {{- end }}
      {{- end }}
    {{- else }}
      {{- /* No live namespace list (helm template / GitOps): resolve name-form selectors */ -}}
      {{- /* literally so a name-form default renders its named namespaces rather than */ -}}
      {{- /* only the release namespace. Non-name-form selectors cannot be resolved */ -}}
      {{- /* offline and contribute nothing here. */ -}}
      {{- range $selector := .Values.deployment.discovery_selectors.default }}
        {{- $result := include "kiali-server.name-form-selector" (dict "selector" $selector) | fromJson }}
        {{- if $result.error }}
          {{- fail (printf "deployment.discovery_selectors.default: %s" $result.error) }}
        {{- end }}
        {{- range $name := $result.names }}
          {{- if not (has $name $namespaces) }}
            {{- $namespaces = append $namespaces $name }}
          {{- end }}
        {{- end }}
      {{- end }}
    {{- end }}
  {{- end }}
{{- end }}
{{- $namespaces | uniq | sortAlpha | join "," }}
{{- end }}

{{/*
Convert accessible namespaces to discovery selectors format for the ConfigMap.
When cluster_wide_access is false, this converts the discovered namespace list into
a discovery selector that uses matchExpressions on kubernetes.io/metadata.name.
This ensures the Kiali server knows the exact namespaces it has RBAC access to.
User-provided discovery_selectors.overrides are passed through verbatim: they must
already be in the name-form to function (the remote informer caches are scoped by a
name list at startup), and anything else fails the install with an actionable message
rather than falling back to the runtime warn-once behavior.
Returns a dict structure (not YAML string).
*/}}
{{- define "kiali-server.discovery-selectors-for-config" -}}
{{- if not .Values.deployment.cluster_wide_access }}
  {{- $accessibleNamespacesStr := include "kiali-server.accessible-namespaces" . -}}
  {{- $accessibleNamespaces := splitList "," $accessibleNamespacesStr -}}
  {{- $result := dict }}
  {{- if $accessibleNamespaces }}
    {{- $matchExpression := dict "key" "kubernetes.io/metadata.name" "operator" "In" "values" $accessibleNamespaces }}
    {{- $selector := dict "matchExpressions" (list $matchExpression) }}
    {{- $result = dict "default" (list $selector) }}
  {{- end }}
  {{- if and .Values.deployment.discovery_selectors .Values.deployment.discovery_selectors.overrides }}
    {{- range $cluster, $selectors := .Values.deployment.discovery_selectors.overrides }}
      {{- if not (kindIs "slice" $selectors) }}
        {{- fail (printf "deployment.discovery_selectors.overrides[%s] must be a list of selectors; in non-cluster-wide-access installs every override must resolve to explicit namespace names via matchLabels or an In-matchExpression on kubernetes.io/metadata.name (see the namespace management docs at kiali.io)" $cluster) }}
      {{- end }}
      {{- if eq (len $selectors) 0 }}
        {{- fail (printf "deployment.discovery_selectors.overrides[%s] must contain at least one selector" $cluster) }}
      {{- end }}
      {{- range $selector := $selectors }}
        {{- $result := include "kiali-server.name-form-selector" (dict "selector" $selector) | fromJson }}
        {{- if $result.error }}
          {{- fail (printf "deployment.discovery_selectors.overrides[%s]: %s" $cluster $result.error) }}
        {{- else if not $result.valid }}
          {{- fail (printf "deployment.discovery_selectors.overrides[%s]: in non-cluster-wide-access installs every override selector must resolve to explicit, non-empty namespace names - a matchLabels on kubernetes.io/metadata.name or a single In-matchExpression on that label with non-empty values. See the namespace management docs at kiali.io" $cluster) }}
        {{- end }}
      {{- end }}
    {{- end }}
    {{- $_ := set $result "overrides" .Values.deployment.discovery_selectors.overrides }}
  {{- end }}
  {{- $result | toYaml }}
{{- else }}
  {{- if .Values.deployment.discovery_selectors }}
    {{- .Values.deployment.discovery_selectors | toYaml }}
  {{- else }}
    {{- dict | toYaml }}
  {{- end }}
{{- end }}
{{- end }}

{{/*
Extract a single credential secret from a value if it matches the secret:<name>:<key> pattern.
Returns a single-entry dict as JSON, or empty dict if no match.

Parameters (passed as dict):
  - value: The credential value to check
  - volumeName: The volume name to use for the secret
  - fileName: The file name to use (or "useSecretKey" to use the secret key as filename)

Example: include "kiali-server.extract-secret" (dict "value" $auth.password "volumeName" "prometheus-password" "fileName" "value.txt")
*/}}
{{- define "kiali-server.extract-secret" -}}
{{- $result := dict }}
{{- if and .value (regexMatch "^secret:.+:.+" .value) }}
  {{- $parts := regexSplit ":" .value 3 }}
  {{- $secretName := index $parts 1 }}
  {{- $secretKey := index $parts 2 }}
  {{- $fileName := .fileName }}
  {{- if eq $fileName "useSecretKey" }}
    {{- $fileName = $secretKey }}
  {{- end }}
  {{- $result = dict .volumeName (dict "secret_name" $secretName "secret_key" $secretKey "file_name" $fileName) }}
{{- end }}
{{- $result | toJson }}
{{- end }}

{{/*
Process all standard auth credentials for a service.
Returns a dict of secrets as JSON.

Parameters (passed as dict):
  - auth: The auth object containing username, password, token, cert_file, key_file
  - prefix: The volume name prefix (e.g., "prometheus", "grafana")
  - hasToken: Whether token auth is supported (default true)

Note: ca_file is deprecated in Kiali - use kiali-cabundle ConfigMap instead.
*/}}
{{- define "kiali-server.process-auth-secrets" -}}
{{- $result := dict }}
{{- if .auth }}
  {{- /* Username */ -}}
  {{- $result = merge $result (include "kiali-server.extract-secret" (dict "value" .auth.username "volumeName" (printf "%s-username" .prefix) "fileName" "value.txt") | fromJson) }}
  {{- /* Password */ -}}
  {{- $result = merge $result (include "kiali-server.extract-secret" (dict "value" .auth.password "volumeName" (printf "%s-password" .prefix) "fileName" "value.txt") | fromJson) }}
  {{- /* Token (if supported) */ -}}
  {{- if (ne .hasToken false) }}
    {{- $result = merge $result (include "kiali-server.extract-secret" (dict "value" .auth.token "volumeName" (printf "%s-token" .prefix) "fileName" "value.txt") | fromJson) }}
  {{- end }}
  {{- /* Cert file - uses secret key as filename */ -}}
  {{- $result = merge $result (include "kiali-server.extract-secret" (dict "value" .auth.cert_file "volumeName" (printf "%s-cert" .prefix) "fileName" "useSecretKey") | fromJson) }}
  {{- /* Key file - uses secret key as filename */ -}}
  {{- $result = merge $result (include "kiali-server.extract-secret" (dict "value" .auth.key_file "volumeName" (printf "%s-key" .prefix) "fileName" "useSecretKey") | fromJson) }}
  {{- /* OAuth2 client_secret (client_id is a public identifier and does not need secret mounting) */ -}}
  {{- if and .auth.oauth2 (eq (toString .auth.type) "oauth2") }}
    {{- $result = merge $result (include "kiali-server.extract-secret" (dict "value" .auth.oauth2.client_secret "volumeName" (printf "%s-oauth2-client-secret" .prefix) "fileName" "value.txt") | fromJson) }}
  {{- end }}
{{- end }}
{{- $result | toJson }}
{{- end }}

{{/*
Sanitize a name to be used in credential secret volume names.
*/}}
{{- define "kiali-server.sanitize-credential-name" -}}
{{- $name := lower . -}}
{{- $name = regexReplaceAll "[^a-z0-9-]+" $name "-" -}}
{{- $name = trimAll "-" $name -}}
{{- if eq $name "" }}unknown{{ else }}{{ $name }}{{ end }}
{{- end }}

{{/*
Detect credential values that use the secret:<secretName>:<secretKey> pattern.
Scans external_services auth fields and login_token.signing_key.
Returns a JSON object with volume configurations for auto-mounting these secrets.

For simple credentials (username, password, token), the file is named "value.txt".
For file-based credentials (cert_file, key_file), the original secret key name is preserved.
Note: ca_file is deprecated in Kiali - use kiali-cabundle ConfigMap instead.

Example output:
{
  "prometheus-password": {"secret_name": "my-creds", "secret_key": "password", "file_name": "value.txt"},
  "grafana-cert": {"secret_name": "tls-certs", "secret_key": "tls.crt", "file_name": "tls.crt"}
}
*/}}
{{- define "kiali-server.credential-secrets" -}}
{{- $secrets := dict }}

{{- if .Values.external_services }}
  {{- /* Prometheus - only if enabled (defaults to true when not set) */ -}}
  {{- if and .Values.external_services.prometheus (not (eq (toString .Values.external_services.prometheus.enabled | default "true") "false")) .Values.external_services.prometheus.auth }}
    {{- $secrets = merge $secrets (include "kiali-server.process-auth-secrets" (dict "auth" .Values.external_services.prometheus.auth "prefix" "prometheus") | fromJson) }}
  {{- end }}

  {{- /* Grafana - only if enabled */ -}}
  {{- if and .Values.external_services.grafana .Values.external_services.grafana.enabled .Values.external_services.grafana.auth }}
    {{- $secrets = merge $secrets (include "kiali-server.process-auth-secrets" (dict "auth" .Values.external_services.grafana.auth "prefix" "grafana") | fromJson) }}
  {{- end }}

  {{- /* Tracing - only if enabled */ -}}
  {{- if and .Values.external_services.tracing .Values.external_services.tracing.enabled .Values.external_services.tracing.auth }}
    {{- $secrets = merge $secrets (include "kiali-server.process-auth-secrets" (dict "auth" .Values.external_services.tracing.auth "prefix" "tracing") | fromJson) }}
  {{- end }}

  {{- /* Perses - only if enabled, no token support */ -}}
  {{- if and .Values.external_services.perses .Values.external_services.perses.enabled .Values.external_services.perses.auth }}
    {{- $secrets = merge $secrets (include "kiali-server.process-auth-secrets" (dict "auth" .Values.external_services.perses.auth "prefix" "perses" "hasToken" false) | fromJson) }}
  {{- end }}

  {{- /* Custom Dashboards Prometheus - only if enabled */ -}}
  {{- if and .Values.external_services.custom_dashboards .Values.external_services.custom_dashboards.enabled .Values.external_services.custom_dashboards.prometheus .Values.external_services.custom_dashboards.prometheus.auth }}
    {{- $secrets = merge $secrets (include "kiali-server.process-auth-secrets" (dict "auth" .Values.external_services.custom_dashboards.prometheus.auth "prefix" "customdashboards-prometheus") | fromJson) }}
  {{- end }}
{{- end }}

{{- if and .Values.ai .Values.ai.enabled .Values.ai.chat .Values.ai.chat.enabled .Values.ai.chat.providers }}
  {{- range $provider := .Values.ai.chat.providers }}
    {{- $providerName := include "kiali-server.sanitize-credential-name" $provider.name }}
    {{- if $provider.enabled }}
      {{- if and $provider.key (regexMatch "^secret:.+:.+" $provider.key) }}
        {{- $volumeName := printf "chat-ai-provider-%s" $providerName }}
        {{- $secrets = merge $secrets (include "kiali-server.extract-secret" (dict "value" $provider.key "volumeName" $volumeName "fileName" "value.txt") | fromJson) }}
      {{- end }}
      {{- range $model := $provider.models }}
        {{- $modelName := include "kiali-server.sanitize-credential-name" $model.name }}
        {{- if and $model.enabled $model.key (regexMatch "^secret:.+:.+" $model.key) }}
          {{- $volumeName := printf "chat-ai-model-%s-%s" $providerName $modelName }}
          {{- $secrets = merge $secrets (include "kiali-server.extract-secret" (dict "value" $model.key "volumeName" $volumeName "fileName" "value.txt") | fromJson) }}
        {{- end }}
      {{- end }}
    {{- end }}
  {{- end }}
{{- end }}

{{- /* Login token signing key - always processed */ -}}
{{- if .Values.login_token }}
  {{- $secrets = merge $secrets (include "kiali-server.extract-secret" (dict "value" .Values.login_token.signing_key "volumeName" "login-token-signing-key" "fileName" "value.txt") | fromJson) }}
{{- end }}

{{- $secrets | toJson }}
{{- end }}

{{/*
Validate OAuth2 auth configuration for external services.
Ensures required fields are present and incompatible combinations are rejected.
*/}}
{{- define "kiali-server.validate-oauth2" -}}
{{- if .Values.external_services }}

  {{- /* Prometheus oauth2 validation */ -}}
  {{- if and .Values.external_services.prometheus (not (eq (toString (.Values.external_services.prometheus).enabled | default "true") "false")) .Values.external_services.prometheus.auth }}
    {{- if eq (toString .Values.external_services.prometheus.auth.type) "oauth2" }}
      {{- if or (not .Values.external_services.prometheus.auth.oauth2) (not .Values.external_services.prometheus.auth.oauth2.client_id) (not .Values.external_services.prometheus.auth.oauth2.client_secret) (not .Values.external_services.prometheus.auth.oauth2.token_url) }}
        {{- fail "external_services.prometheus.auth.oauth2 requires client_id, client_secret, and token_url when auth.type is 'oauth2'" }}
      {{- end }}
      {{- if .Values.external_services.prometheus.auth.use_kiali_token }}
        {{- fail "external_services.prometheus cannot use both oauth2 auth and use_kiali_token (conflicting authentication methods)" }}
      {{- end }}
    {{- end }}
  {{- end }}

  {{- /* Tracing oauth2 validation */ -}}
  {{- if and .Values.external_services.tracing .Values.external_services.tracing.enabled .Values.external_services.tracing.auth }}
    {{- if eq (toString .Values.external_services.tracing.auth.type) "oauth2" }}
      {{- if or (not .Values.external_services.tracing.auth.oauth2) (not .Values.external_services.tracing.auth.oauth2.client_id) (not .Values.external_services.tracing.auth.oauth2.client_secret) (not .Values.external_services.tracing.auth.oauth2.token_url) }}
        {{- fail "external_services.tracing.auth.oauth2 requires client_id, client_secret, and token_url when auth.type is 'oauth2'" }}
      {{- end }}
      {{- $useGrpc := true }}{{- if hasKey .Values.external_services.tracing "use_grpc" }}{{- $useGrpc = .Values.external_services.tracing.use_grpc }}{{- end }}
      {{- if $useGrpc }}
        {{- fail "external_services.tracing cannot use oauth2 auth with use_grpc=true (oauth2 token injection is not implemented for gRPC transport)" }}
      {{- end }}
      {{- if .Values.external_services.tracing.auth.use_kiali_token }}
        {{- fail "external_services.tracing cannot use both oauth2 auth and use_kiali_token (conflicting authentication methods)" }}
      {{- end }}
    {{- end }}
  {{- end }}

  {{- /* Grafana oauth2 validation */ -}}
  {{- if and .Values.external_services.grafana .Values.external_services.grafana.enabled .Values.external_services.grafana.auth }}
    {{- if eq (toString .Values.external_services.grafana.auth.type) "oauth2" }}
      {{- if or (not .Values.external_services.grafana.auth.oauth2) (not .Values.external_services.grafana.auth.oauth2.client_id) (not .Values.external_services.grafana.auth.oauth2.client_secret) (not .Values.external_services.grafana.auth.oauth2.token_url) }}
        {{- fail "external_services.grafana.auth.oauth2 requires client_id, client_secret, and token_url when auth.type is 'oauth2'" }}
      {{- end }}
      {{- if .Values.external_services.grafana.auth.use_kiali_token }}
        {{- fail "external_services.grafana cannot use both oauth2 auth and use_kiali_token (conflicting authentication methods)" }}
      {{- end }}
    {{- end }}
  {{- end }}

  {{- /* Perses oauth2 validation */ -}}
  {{- if and .Values.external_services.perses .Values.external_services.perses.enabled .Values.external_services.perses.auth }}
    {{- if eq (toString .Values.external_services.perses.auth.type) "oauth2" }}
      {{- if or (not .Values.external_services.perses.auth.oauth2) (not .Values.external_services.perses.auth.oauth2.client_id) (not .Values.external_services.perses.auth.oauth2.client_secret) (not .Values.external_services.perses.auth.oauth2.token_url) }}
        {{- fail "external_services.perses.auth.oauth2 requires client_id, client_secret, and token_url when auth.type is 'oauth2'" }}
      {{- end }}
      {{- if .Values.external_services.perses.auth.use_kiali_token }}
        {{- fail "external_services.perses cannot use both oauth2 auth and use_kiali_token (conflicting authentication methods)" }}
      {{- end }}
    {{- end }}
  {{- end }}

  {{- /* Custom Dashboards Prometheus oauth2 validation */ -}}
  {{- if and .Values.external_services.custom_dashboards .Values.external_services.custom_dashboards.enabled .Values.external_services.custom_dashboards.prometheus .Values.external_services.custom_dashboards.prometheus.auth }}
    {{- if eq (toString .Values.external_services.custom_dashboards.prometheus.auth.type) "oauth2" }}
      {{- if or (not .Values.external_services.custom_dashboards.prometheus.auth.oauth2) (not .Values.external_services.custom_dashboards.prometheus.auth.oauth2.client_id) (not .Values.external_services.custom_dashboards.prometheus.auth.oauth2.client_secret) (not .Values.external_services.custom_dashboards.prometheus.auth.oauth2.token_url) }}
        {{- fail "external_services.custom_dashboards.prometheus.auth.oauth2 requires client_id, client_secret, and token_url when auth.type is 'oauth2'" }}
      {{- end }}
      {{- if .Values.external_services.custom_dashboards.prometheus.auth.use_kiali_token }}
        {{- fail "external_services.custom_dashboards.prometheus cannot use both oauth2 auth and use_kiali_token (conflicting authentication methods)" }}
      {{- end }}
    {{- end }}
  {{- end }}

{{- end }}
{{- end }}

{{/*
Generate RBAC rules for Istio API groups.

When no explicit resources are configured, preserve the existing
wildcard permissions.

When explicit resources are configured, generate a separate rule
for each configured API group.

Parameters:
  resources: map of API groups to resource names
  verbs: list of Kubernetes RBAC verbs
*/}}
{{- define "kiali-server.istioRbacRules" -}}
{{- $resources := .resources -}}
{{- $verbs := .verbs -}}
{{- $allowedGroups := list
    "networking.istio.io"
    "security.istio.io"
    "extensions.istio.io"
    "telemetry.istio.io"
    "inference.networking.k8s.io"
-}}
{{- if not (kindIs "map" $resources) -}}
{{- fail "rbac.istio_resources must be a map" -}}
{{- end -}}
{{- if empty $resources }}
- apiGroups:
  - networking.istio.io
  - security.istio.io
  - extensions.istio.io
  - telemetry.istio.io
  - inference.networking.k8s.io
  resources:
  - "*"
  verbs:
{{ toYaml $verbs | indent 2 }}
{{- else }}
{{- range $apiGroup, $resourceNames := $resources }}
{{- if not (has $apiGroup $allowedGroups) }}
{{- fail (printf "Unsupported Istio RBAC API group: %s" $apiGroup) }}
{{- end }}
{{- if not (kindIs "slice" $resourceNames) }}
{{- fail (printf "Istio RBAC resources for %s must be a list" $apiGroup) }}
{{- end }}
{{- if empty $resourceNames }}
{{- fail (printf "Istio RBAC resources for %s cannot be empty" $apiGroup) }}
{{- end }}
{{- range $resourceName := $resourceNames }}
{{- if or (not (kindIs "string" $resourceName)) (eq $resourceName "") (eq $resourceName "*") }}
{{- fail (printf "Invalid Istio RBAC resource in API group %s" $apiGroup) }}
{{- end }}
{{- end }}
- apiGroups:
  - {{ $apiGroup | quote }}
  resources:
{{ toYaml $resourceNames | indent 2 }}
  verbs:
{{ toYaml $verbs | indent 2 }}
{{- end }}
{{- end }}
{{- end }}