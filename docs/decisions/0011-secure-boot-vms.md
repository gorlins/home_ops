---
id: ADR-0011
title: Secure Boot with TPM on Talos VMs
status: accepted
date: 2026-11-29
tags: [security, talos, proxmox]
confidence: inferred
---

# ADR-0011: Secure Boot with TPM on Talos VMs

## Context

Talos supports UKI images with Secure Boot and TPM-sealed disk encryption.

## Decision

All Proxmox VM nodes use the `installer-secureboot` image (`secureboot: true`),
with UEFI, an EFI disk and a TPM state disk. The bare-metal Optiplex does not
(yet). The conversion procedure is in `NOTES.md`.

## Consequences

- Good: verified boot chain; enables TPM-based disk encryption later.
- Cost: conversion is manual (enroll keys from ISO, flip firmware setting).
- Follow-up: decide whether to enable Talos disk encryption, and whether to
  convert `talos-opti`.
