---
type: Decision
title: Credentials that work from the internet live in AWS SSM Parameter Store
description: External Secrets reads every credential that works from the internet (Authentik's key too) from AWS SSM Parameter Store; its IAM key is loaded by hand.
tags: [decision, security, secrets, external-secrets, aws]
status: stable
x-home-ops-decided: 2026-12-12
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-12T04:32:35Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-12T04:35:01Z" }
sources:
  - id: topic
    resource: ../gitops/secrets.md
  - id: inventory
    resource: ../security/secret-inventory.md
  - id: aws-tf
    resource: ../../aws.tf
  - id: store
    resource: ../../kubernetes/apps/external-secrets/external-secrets/stores/clustersecretstore.yaml
---

# Context and problem

Every secret was in git, encrypted with SOPS. The rule that nothing committed may work from the internet
([Nothing committed grants access from outside the home network](../security/secret-inventory.md)) left several
credentials needing a home outside the repo: the Cloudflare tunnel token, the B2 backup key, Cloudflare API tokens that
can't be IP-restricted, and Authentik's signing key. Where they should live was an open proposal in
[Secrets](../gitops/secrets.md). The owner had already accepted an external service for these few secrets only, since
the internet has to be up to use them anyway, while LAN secrets stay in SOPS and work offline.

# Decision drivers

- Anything needed on the LAN, such as logins through Authentik, must keep working with the internet down (owner, PR review).
  External Secrets satisfies this: the Kubernetes Secret it writes stays in the cluster when AWS can't be reached.
- Declarative: which secret goes where is in git (`ExternalSecret`s, Terraform IAM); only values live outside.
- As few moving parts in the cluster as possible, and free or nearly free.
- A rebuild should need as little by hand as possible.
- The home connection has no static public IP.

# Considered options

1. **AWS SSM Parameter Store**, with an IAM access key loaded into the cluster by hand.
2. **AWS SSM Parameter Store with keyless OIDC federation**: AWS trusts the cluster's service-account tokens, so no key
   is stored anywhere.
3. **AWS Secrets Manager**.
4. **Bitwarden Secrets Manager** (free tier: 2 users, 3 projects, 3 machine accounts).
5. Restricting each credential to the home IP and keeping it in SOPS, or creating secrets by hand from a runbook
   (the other rows of the earlier proposal).

# Outcome

Option 1, chosen by the owner on 2026-12-12.

- External Secrets Operator runs in the Talos cluster with one `ClusterSecretStore`, `aws-ssm`, reading
  `/home-ops/kubernetes/*`. Values are `SecureString` parameters with the default `aws/ssm` key, entered in the AWS console.
- Terraform (`aws.tf`) owns one read-only IAM user per cluster, limited to that cluster's path. The access key is not a
  Terraform resource, so its secret never reaches state.
- The key is created with the admin's own AWS session and piped straight into the cluster ([runbook](../gitops/external-secrets.md)). It is not backed
  up: a rebuild makes a new key and deletes the old one, which doubles as rotation.
- **Authentik's secret key moves too, with no exception.** It is more than a cookie key: Authentik accepts it as an API
  token for the embedded outpost's service account, which can read certificate key pairs (including the keys that sign
  OIDC tokens) and provider settings, and it signs Authentik's cookies. While Authentik is public, anyone holding it could
  use that API from the internet and forge logins to the apps behind Authentik. Keeping it in External Secrets doesn't
  make LAN logins depend on AWS, because the Secret stays in the cluster; only building the cluster from scratch while
  AWS is unreachable would wait. (Checked in Authentik's source, `authentik/api/authentication.py` `token_secret_key`,
  `authentik/rbac/filters.py` `SecretKeyFilter`, `authentik/lib/utils/crypto.py`, 2026-12-12.)

Rejected:

- **IP-restricting the IAM key so it could be committed** (the first plan): the home IP isn't static, so a change would
  silently cut the cluster off until the policy was updated. The same reason rules out option 5's IP restriction for the
  tunnel token and B2, which can't be restricted at all.
- **Option 2, keyless OIDC:** no stored key, but AWS must fetch the cluster's signing keys from a public URL, which means
  changing the Talos API server's service-account issuer and hosting a public JWKS. More work and risk than one hand-loaded
  key while `sops-age` is loaded by hand anyway. Still a possible later step.
- **Option 3, Secrets Manager:** about $0.40 per secret per month for rotation features nothing here uses. Standard
  Parameter Store parameters are free.
- **Option 4, Bitwarden:** free too, but its External Secrets provider needs `bitwarden-sdk-server` running in the cluster
  with its own TLS certificate, and its machine token has the same hand-loading need, so it offered nothing extra.
- **Runbook-only secrets:** not reproducible from git.

# Consequences

- Good: the internet-usable credentials can leave git (then be rotated, since their old ciphertext stays in history).
  `ExternalSecret`s are reviewable in PRs like any other config. AWS IAM, and later Terraform and Ansible, read the same
  store with the admin's own session.
- Good: if AWS, the key or the internet is unavailable, existing Kubernetes Secrets stay as they are (External Secrets
  doesn't delete a Secret when a refresh fails), so running apps and restarts are unaffected; only new or changed secrets,
  and a cluster built from scratch, wait for AWS.
- Bad: one more step on a cluster rebuild, next to loading `sops-age`. A new external dependency (AWS) at bootstrap for
  these secrets, which is the trade SOPS was chosen to avoid, accepted here for this short list only.
- Bad: the IAM key works from anywhere, so a leak of the in-cluster Secret exposes the cluster's parameters until the key is
  deleted. Read-only and one path keep that small.

# Confirmation

No row marked "from the internet: yes" in the [Secret inventory](../security/secret-inventory.md) is a committed file;
each is an `ExternalSecret` reading `aws-ssm`. No AWS access key appears in git or Terraform state.
