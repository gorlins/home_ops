---
id: ADR-0014
title: Observability with kube-prometheus-stack, Grafana, Loki and Gatus
status: accepted
date: 2026-11-29
tags: [observability, monitoring]
confidence: inferred
---

# ADR-0014: Observability with kube-prometheus-stack, Grafana, Loki and Gatus

## Decision

- Metrics: **kube-prometheus-stack** (etcd, scheduler and controller-manager metrics
  are bound on `0.0.0.0` via the controller patch so they can be scraped).
  External Ceph mgr metrics are scraped too.
- Dashboards: **Grafana**. Logs: **Loki**.
- Uptime / synthetic checks: **Gatus**, with a Kustomize component per app.

## Alternatives considered

Tried and archived (`archived/observability/`): blackbox-exporter, fluent-bit,
keda, kromgo, silence-operator, smartctl/snmp exporters, unpoller, spoodermon.
They probably cost more upkeep than they gave back. _(inferred: confirm per tool)_

## Consequences

- Follow-up: is anything shipping logs to Loki now that fluent-bit is archived?
  Where do alerts go (Alertmanager receiver)? Not recorded yet.
