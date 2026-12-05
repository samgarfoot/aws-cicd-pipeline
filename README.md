# AWS CI/CD Pipeline — Terraform + GitHub Actions

A CI/CD pipeline that deploys a static website to AWS S3. Pushing to `main`
runs Terraform through GitHub Actions and publishes the change automatically —
no manual console steps, and the pipeline's AWS credentials are scoped to this
project's resources only.

## What it does

- Open a pull request → GitHub Actions runs `terraform plan` and posts the result as a required check.
- Merge to `main` → GitHub Actions runs `terraform apply`, then syncs the site content to S3.
- Terraform state lives in a versioned S3 bucket with native locking (`use_lockfile`), so runs can't clobber each other.
- Branch protection blocks direct pushes to `main`, so every change is reviewed against its plan before it ships.

## Authentication

The intended design was GitHub OIDC federation, GitHub signs a short-lived token per run, AWS validates it against a registered identity provider, and hands back temporary credentials, so no long-lived secrets are stored.

I set this up fully: an IAM OIDC provider for `token.actions.githubusercontent.com`, and a role whose trust policy pins the `sub` claim to this repository. The configuration was correct and verified. However, this account is on AWS's new free-plan sign-up experience, which applies account-level guardrails that deny `sts:AssumeRoleWithWebIdentity` outright — so no trust policy could succeed.

Rather than upgrade the account, I fell back to a scoped IAM access key stored in GitHub Secrets. It's the pre-OIDC approach and carries a real trade-off: the key is long-lived and must be rotated or revoked manually, where OIDC credentials expire within the hour. On an unrestricted account I'd use OIDC. The trust-policy configuration is retained in the repo history.

## Decisions and trade-offs

- **Least-privilege IAM.** The pipeline user can act only on buckets named `sam-pipeline-*`, not the whole account. Adding a new service means deliberately widening the policy — a failed `AccessDenied` is the design working.
- **State bucket created outside Terraform.** Terraform shouldn't manage the bucket that holds its own state; that's circular, and destroying it would orphan everything else.
- **Public S3 bucket for the site.** Correct for a static website, but it is genuinely public. CloudFront with Origin Access Control in front of a private bucket is the hardened version.
- **One pipeline user does both plan and apply.** That means a pull-request build has write credentials. Splitting it into a read-only plan identity and a separate apply identity would shrink the blast radius of a bad PR.
- **Remote state in S3, not a local file.** Terraform's state lives in a shared, versioned S3 bucket with native locking, rather than on one laptop. This mirrors how a team runs Terraform in production: every engineer and the CI pipeline work against one authoritative copy of state, and the lock prevents two applies from colliding and corrupting it. Local state would trap the project on a single machine, make collaboration impossible, and put the state file (which can contain sensitive values) somewhere with no versioning or backup.

## What I'd do next

- Move to OIDC with split plan/apply roles on an unrestricted account, pinning the `sub` claim to `pull_request` and `ref:refs/heads/main` with `StringEquals`.
- Put CloudFront + an ACM certificate in front of the bucket for HTTPS and a custom domain.
- Add a security scan step (tflint, Trivy) and pin actions to commit SHAs rather than tags.
- Add a GitHub environment with a required reviewer so each apply needs an explicit approval.
