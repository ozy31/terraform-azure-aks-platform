# A node pool per team

A small module for an AKS **user** node pool, and a root that creates one pool per team
from `teams.yaml`. Validated with `terraform validate`; not applied as part of the labs.

## Decisions in the module

- **Autoscaling on, `ignore_changes = [node_count]`.** The cluster autoscaler owns the count;
  without it every plan would try to reset it.
- **Spot is one flag.** It sets `priority = "Spot"`, `eviction_policy = "Delete"` and
  `spot_max_price = -1` (pay up to the on-demand price, so nodes are evicted for capacity,
  never for price).
- **AKS adds a taint to every Spot pool by itself**
  (`kubernetes.azure.com/scalesetpriority=spot:NoSchedule`). The module declares it so plans stay clean.
- **`max_surge` is explicit.** It is an API default; left out, it shows up as drift.
- **Checks fail at plan, not at Azure:** pool name format (Linux: lowercase, max 12 chars)
  and `min_count <= max_count`.

## A taint keeps others out; it does not pull a team in

The pool has the label `team=<name>` and the taint `team=<name>:NoSchedule`. Other pods
can't land there, but the team's pods also need a nodeSelector, or they may still be
scheduled onto shared nodes:

```yaml
spec:
  nodeSelector:
    team: payments
  tolerations:
    - key: team
      operator: Equal
      value: payments
      effect: NoSchedule
```

This belongs in the golden-path Helm chart, so teams never write it by hand. A Gatekeeper
policy should then allow the `team=payments` toleration only in payments namespaces;
otherwise any team could add it and move onto those nodes.

## for_each, not count

With `count`, removing a team from the middle of the list shifts every index after it,
and Terraform plans to recreate those pools. `for_each` keys each pool by team name.

## Changing the VM size

On a user pool that is a replacement. In production: add a new pool with the new size,
cordon and drain the old one (PDBs keep services up), then remove it. With Node Auto
Provisioning (managed Karpenter) the VM size is picked per workload and this mostly goes away.
