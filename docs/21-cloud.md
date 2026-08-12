# 21. Cloud & Containers

Audit AWS/Azure/GCP configs, exploit cloud IAM, scan containers and IaC.
Installed by `install.sh` category `cloud`.

## Core tools

### Prowler `[CORE]`
AWS (now multi-cloud) security auditing against CIS benchmarks + dozens of extra checks. The default AWS assessment tool.

```bash
prowler aws                                    # full audit
prowler aws -c iam_policy_allows_privilege_escalation
prowler aws -M csv -F report                   # export
```
*Install:* pip `prowler`.

### ScoutSuite `[CORE]`
Multi-cloud (AWS/Azure/GCP) security audit with a browsable HTML report.

```bash
scout aws --profile target-account
scout azure --cli
# open scout-report/aws/<account>/report.html
```
*Install:* pip `scoutsuite`.

### Pacu `[CORE]`
AWS **exploitation** framework: IAM privilege escalation paths, enumeration, persistence — the offensive counterpart to Prowler.

```bash
pacu
Pacu> set_keys --profile target
Pacu> list
Pacu> run iam__privesc_scan          # find escalation paths
Pacu> run ec2__download_user_data
```
*Install:* pip `pacu`.

### trivy `[CORE]`
One scanner for containers, filesystems, IaC, secrets and CVEs.

```bash
trivy image target-app:latest
trivy fs ./repo
trivy config ./terraform          # IaC misconfigs
trivy image --severity HIGH,CRITICAL nginx:latest
```
*Install:* GitHub release tarball.

## Situational / niche

| Tool | Purpose | Notes |
|---|---|---|
| **CloudFox** | Cloud attack-path discovery | BishopFox; finds exposed creds, privesc paths, pivot points |
| **Cloudsplaining** | AWS IAM privilege analysis | identifies violations of least privilege |
| **S3Scanner / cloud_enum** | Public bucket discovery | `s3scanner scan --bucket target-backups` |
| **grype + syft** | Container CVE scanning + SBOM | Anchore pair |
| **tfsec / checkov** | Terraform/IaC misconfig scanning | run in CI |
| **kube-hunter / kubeaudit** | Kubernetes security | pentest K8s clusters / audit configs |
| **dockerscan** | Docker-specific attacks | image analysis, registry attacks |
| **aws cli / az cli / gcloud** | Cloud API access | the daily drivers — install separately from vendor docs |

## Cloud pentest mental model

```
1. Enumerate identity      → whoami, IAM policies, keys in code (git, JS, metadata)
2. Check misconfigurations → Prowler/ScoutSuite/trivy config
3. Find privesc paths      → Pacu iam__privesc_scan / CloudFox / Cloudsplaining
4. Attack exposed surface  → public buckets, lambdas, metadata (169.254.169.254)
5. Containers              → trivy image, escape checks (privileged, mounts, docker.sock)
```

```bash
# SSRF/metadata on an EC2 you've compromised:
curl http://169.254.169.254/latest/meta-data/iam/security-credentials/
# IMDSv2:
TOKEN=$(curl -s -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/
```
