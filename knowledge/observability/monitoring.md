---
type: Platform Component
title: Monitoring
description: Metrics, dashboards, logs and uptime checks, plus the tools that were tried and archived.
tags: [observability, monitoring, prometheus, grafana]
generated: { by: "process:claude-code", at: "2026-11-30T01:00:00Z" }
sources:
  - id: observability-apps
    resource: https://github.com/gorlins/home_ops/tree/main/kubernetes/apps/observability
  - id: controller-patch
    resource: https://github.com/gorlins/home_ops/blob/main/talos/patches/controller/cluster.yaml
  - id: archived
    resource: https://github.com/gorlins/home_ops/tree/main/archived/observability
---

# Current state

| Need | Tool |
|------|------|
| Metrics | kube-prometheus-stack. etcd, the scheduler and the controller-manager bind metrics on `0.0.0.0` (controller patch) so they can be scraped. The external Ceph manager metrics are scraped too |
| Dashboards | Grafana (`envoy-internal`) |
| Logs | Loki |
| Uptime / synthetic checks | Gatus, with a Kustomize component per app (`kubernetes/components/gatus/{external,guarded}`) |

The k3s cluster runs its own kube-prometheus-stack from `clusters/infra/prometheus`.

# Decisions

## Keep the monitoring stack small

- **Confidence:** inferred

**Why:** Tried and archived (`archived/observability/`): blackbox-exporter, fluent-bit, keda, kromgo,
silence-operator, the smartctl and snmp exporters, unpoller, spoodermon. Probably more upkeep than they were worth. Confirm per tool.

**Open:** With fluent-bit archived, is anything shipping logs to Loki? Where do alerts go? See [open questions](../open-questions.md).
