#!/usr/bin/env bash
# Prints whether web and other can reach the api. Run it after each step:
#   apps only        -> both OK
#   + default deny   -> both BLOCKED (DNS too)
#   + allow dns      -> both BLOCKED (names resolve, traffic still denied)
#   + web -> api     -> web OK, other BLOCKED
# Context is pinned to the lab kubeconfig so it can't hit another cluster.
set -euo pipefail
K=(kubectl --kubeconfig "${KUBECONFIG_LAB:-$HOME/.kube/azlab}" -n np-demo)
for pod in web other; do
  if "${K[@]}" exec "$pod" -- curl -s -o /dev/null -m 3 http://api:8080/; then
    echo "$pod -> api: OK"
  else
    echo "$pod -> api: BLOCKED"
  fi
done
