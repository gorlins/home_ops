---
type: Guide
title: External Secrets with AWS Parameter Store
description: How to load External Secrets' AWS key into a cluster, add a parameter, and read it from an app.
tags: [secrets, external-secrets, aws, runbook]
generated: { by: "process:claude-code", at: "2026-12-17T05:09:50Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-17T02:34:58Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-12-17T02:01:28Z", x-home-ops-via: pr }
sources:
  - id: aws-tf
    resource: ../../aws.tf
  - id: store
    resource: ../../kubernetes/apps/external-secrets/external-secrets/stores/clustersecretstore.yaml
---

External Secrets reads credentials that work from the internet from AWS SSM Parameter Store. Why, and what stays in
SOPS, is in [Secrets](secrets.md) and its [decision](../decisions/2026-12-12-internet-credentials-in-aws-parameter-store.md).

# Load the AWS key into a cluster

Its IAM user ([`aws.tf`](../../aws.tf)) is read-only on `/home-ops/kubernetes/*`, but the key works from anywhere, so it is not
committed. Nothing needs backing up: on a rebuild, or to rotate, make a fresh key and delete the old one.
Run with your own AWS session (`AWS_PROFILE` / `aws sso login`), after `terraform apply` has created the user
and Flux has created the `external-secrets` namespace.

```bash
USER=home-ops-external-secrets-kubernetes
# An IAM user holds at most two keys. List them, and delete the old one once the new one works:
#   aws iam list-access-keys --user-name $USER
#   aws iam delete-access-key --user-name $USER --access-key-id <old id>
aws iam create-access-key --user-name $USER --output json \
  | jq -r '"access-key-id=\(.AccessKey.AccessKeyId)\nsecret-access-key=\(.AccessKey.SecretAccessKey)"' \
  | kubectl create secret generic aws-ssm-credentials --namespace=external-secrets --from-env-file=/dev/stdin \
      --dry-run=client -o yaml | kubectl apply -f -
# The aws-ssm ClusterSecretStore re-checks on its own within a few minutes:
kubectl get clustersecretstore aws-ssm
```

# Add a parameter

In the AWS console: [Systems Manager > Parameter Store > Create parameter](https://us-east-1.console.aws.amazon.com/systems-manager/parameters/create?region=us-east-1)
(region `us-east-1`, matching [`aws.tf`](../../aws.tf)).

- **Name:** `/home-ops/kubernetes/<name>`, where `<name>` is:
  - for one value, `<group>/<NAME>`. The group is a logical one: the app's namespace by default
    (e.g. `authentik/AUTHENTIK_SECRET_KEY`), or something that doesn't say how the secret is used when that isn't one
    app, such as the provider for credentials several apps get from it (e.g. `cloudflare/TUNNEL_TOKEN`). NAME is the
    usual environment variable name for the value, e.g. `cloudflare/CF_DNS_API_TOKEN`, one token that cert-manager,
    Traefik and external-dns share. The Secret's key has the same NAME, loaded with `envFrom` where the app reads that
    variable; an app that reads another name maps it with `env`;
  - for values a provider issues together (JSON, below), the name of the Kubernetes Secret it becomes, with the
    namespace in front when only one namespace uses it, e.g. `backblaze-credentials`, which five namespaces share.
- **Tier:** Standard (free, up to 4 KB). **Type:** `SecureString`, **KMS key source:** My current account, `alias/aws/ssm` (the default).
- **Data type:** `text`, also for JSON. The console's JSON data type needs the paid Advanced tier; External Secrets parses
  the JSON itself.
- **Value:** one value, as is (e.g. the tunnel token). Use JSON only when the provider issues several values together,
  e.g. `{"ACCESS_KEY_ID": "...", "ACCESS_SECRET_KEY": "..."}` for a B2 key.

Or from the CLI, without the value landing in shell history:

```bash
read -rs VALUE && aws ssm put-parameter --region us-east-1 --type SecureString \
  --name /home-ops/kubernetes/<name> --value "$VALUE" # add --overwrite to change an existing one
```

Then an `ExternalSecret` in the app reads it (the store adds the `/home-ops/kubernetes/` prefix), and the app's Flux
Kustomization gets `dependsOn: [{name: external-secrets-stores, namespace: external-secrets}]`. The Secret takes the
`ExternalSecret`'s name when `target` is left out.

```yaml
apiVersion: external-secrets.io/v1
kind: ExternalSecret
metadata:
  name: cloudflare-tunnel-secret
spec:
  secretStoreRef: {kind: ClusterSecretStore, name: aws-ssm}
  data: # one plain value
    - secretKey: TUNNEL_TOKEN
      remoteRef:
        key: cloudflare/TUNNEL_TOKEN
```

For a JSON value, each of its keys becomes a key of the Secret. A YAML anchor keeps the parameter's name equal to the
Secret's:

```yaml
metadata:
  name: &name backblaze-credentials
spec:
  secretStoreRef: {kind: ClusterSecretStore, name: aws-ssm}
  dataFrom:
    - extract:
        key: *name
```
