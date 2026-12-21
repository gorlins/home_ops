# Omni on the management cluster

Omni and its own Dex, installed by Flux from Sidero's Helm chart on the `mgmt` cluster
([decision](../../../knowledge/decisions/2026-12-21-omni-from-sideros-helm-chart.md)).
Nothing reconciles this folder yet: the `mgmt` cluster, its Flux sync and its shared infrastructure (Cilium with the
`cilium` Gateway and LB IPAM, cert-manager, a default storage class) come in their own PRs.
`stacks/omni`, the older Compose version, stays until Omni runs here.

| Name | What |
|------|------|
| `omni.<domain>` | UI and API (gRPC), through the Gateway |
| `omni-siderolink.<domain>` | SideroLink machine API (gRPC), through the Gateway; Talos machines join here |
| `omni-k8s.<domain>` | Omni's Kubernetes API proxy, through the Gateway |
| `omni-dex.<domain>` | Dex, Omni's login |
| `${OMNI_WIREGUARD_IP}:50180/udp` | SideroLink WireGuard, a LoadBalancer Service (WireGuard needs an IP, not a name) |

The names sit one level under the domain so the Gateway's wildcard certificate covers them. They need LAN DNS records
for the `mgmt` Gateway's IP on the UniFi gateway, not through k8s-gateway in `prod`: Omni must not depend on a cluster it manages.

## Settings it expects from the cluster

`cluster-secrets` (substituted by Flux): `SECRET_DOMAIN`, and `OMNI_WIREGUARD_IP`, a free address in the `mgmt`
cluster's LB IPAM pool.

## Secrets

Create `omni/secret.sops.yaml` with three Secrets, encrypt it, and add it to `omni/kustomization.yaml`
(the `TODO` there). Keep `omni.asc` backed up offline: without it Omni can't decrypt its database.

```sh
# Omni's etcd encryption key (from the chart's README)
export GNUPGHOME=$(mktemp -d)
gpg --batch --passphrase '' --quick-gen-key "Omni" default default never
gpg --batch --passphrase '' --armor --export-secret-keys "Omni" > omni.asc
rm -rf "$GNUPGHOME"

# Omni's account id (generated once), Dex client secret, and the bcrypt hash of the Dex admin password
uuidgen | tr A-Z a-z
openssl rand -hex 32
htpasswd -bnBC 10 "" '<password>' | tr -d ':\n'
```

```yaml
---
apiVersion: v1
kind: Secret
metadata:
  name: omni-etcd-key
stringData:
  omni.asc: |
    <contents of omni.asc>
---
apiVersion: v1
kind: Secret
metadata:
  name: omni-config # merged over the chart's config (additionalConfigSources)
stringData:
  config.yaml: |
    account:
      id: <uuid> # identifies this Omni instance for life: never change it
    auth:
      oidc:
        clientSecret: <client secret>
    eulaAccept: # Sidero's EULA, accepted on Omni's first start
      name: <your name>
      email: <your email>
---
apiVersion: v1
kind: Secret
metadata:
  name: omni-dex
stringData:
  OMNI_CLIENT_SECRET: <client secret>
  ADMIN_PASSWORD_HASH: <bcrypt hash>
```

```sh
sops -e -i clusters/mgmt/omni/omni/secret.sops.yaml
```

Sign in as `admin@<domain>` with that password. It's an identity in Dex, not a mailbox.
