---
type: Platform Component
title: Monitoring
description: Metrics, dashboards, logs and uptime checks, plus the tools that were tried and archived.
tags: [observability, monitoring, prometheus, grafana]
generated: { by: "process:claude-code", at: "2026-11-30T03:30:00Z" }
verified: { by: "human:gorlins", at: "2026-11-30T03:32:45Z" }
sources:
  - id: observability-apps
    resource: ../../kubernetes/apps/observability
  - id: controller-patch
    resource: ../../talos/patches/controller/cluster.yaml
  - id: archived
    resource: ../../archived/observability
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

## Keep only what adds real value

- **Confidence:** confirmed

**Why:** The tools in `archived/observability/` (blackbox-exporter, fluent-bit, keda, kromgo, silence-operator,
the smartctl and snmp exporters, unpoller, spoodermon) came with the initial template. It isn't clear they do anything
for me, so they're archived. Remove anything that doesn't add real value, including what's still running.

**Open:** With fluent-bit archived, is anything shipping logs to Loki? Where do alerts go? See [open questions](../open-questions.md).
