#!/bin/bash
# Determines the kiali_route_url to inject into Kiali Server helm integration test installs.
#
# On OpenShift the kiali-server chart defaults to the "openshift" auth strategy, which
# requires a route URL (the chart fails the install without one). Most CI fixture files
# do not pin a different auth strategy, so on an OpenShift cluster those fixtures would
# all fail to install. This script decides what route URL to use:
#
#   1. the KIALI_ROUTE_URL argument, if passed (e.g. "make run-server-itests KIALI_ROUTE_URL=https://...")
#   2. otherwise, on an OpenShift cluster: https://kiali-itest.<apps domain>, where the
#      apps domain comes from the default IngressController
#   3. on a non-OpenShift cluster (e.g. the kind cluster used by CI): print nothing -
#      the default "token" auth strategy needs no route URL.
#
# Prints the URL to stdout (empty when none is needed); human-readable notes go to stderr.

KIALI_ROUTE_URL="${1:-}"

if [ -n "${KIALI_ROUTE_URL}" ]; then
  echo "${KIALI_ROUTE_URL}"
  exit 0
fi

if ! kubectl get --raw /apis/route.openshift.io/v1 >/dev/null 2>&1; then
  exit 0
fi

APPS_DOMAIN="$(kubectl get ingresscontroller default -n openshift-ingress-operator -o jsonpath='{.status.domain}' 2>/dev/null)"
if [ -z "${APPS_DOMAIN}" ]; then
  echo "WARNING: OpenShift cluster detected but its apps domain could not be determined; using a placeholder route URL. Pass KIALI_ROUTE_URL to override." >&2
  APPS_DOMAIN="invalid"
fi

echo "OpenShift cluster detected - the kiali-server chart defaults to the openshift auth strategy there, which requires a route URL." >&2
echo "https://kiali-itest.${APPS_DOMAIN}"
