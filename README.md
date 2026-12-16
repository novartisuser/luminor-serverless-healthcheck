# Luminor Serverless Health Check API

A serverless AWS health check service built with Python, Terraform and GitHub Actions for the Luminor DevOps engineering home assignment.

The service exposes a secured `POST /health` endpoint, validates incoming requests, stores request details in DynamoDB and returns a JSON response. A single CI/CD pipeline provisions and deploys the application to separate staging and production environments, with automated testing in staging and manual approval before production.

## Architecture

```mermaid
flowchart LR
    Client["API client"] -->|"HTTPS · POST /health · API key"| API
    subgraph Env["Application environment (staging or prod)"]
        WAF["AWS WAF<br/>Managed rules and rate limit"] -. protects .-> API
        API["Regional API Gateway REST API<br/>Request validation and throttling"]
        subgraph VPC["Environment VPC"]
            subgraph Private["Private subnets in two AZs"]
                Lambda["Python Lambda<br/>Published version · live alias"]
            end
            Endpoint["DynamoDB gateway endpoint"]
            Lambda --> Endpoint
        end
        API -->|"Lambda proxy integration"| Lambda
        Endpoint --> DDB["DynamoDB<br/>Request records"]
        KMS["Application KMS key"] -. encryption .-> DDB
        KMS -. encryption .-> Lambda
        Logs["CloudWatch Logs"]
        API -. logs .-> Logs
        Lambda -. logs .-> Logs
        WAF -. logs .-> Logs
        VPC -. flow logs .-> Logs
        KMS -. encryption .-> Logs
    end
```

Staging and production use the same Terraform modules but maintain their own VPC, API Gateway, Lambda, DynamoDB table, WAF, application KMS key and IAM roles. Both are deployed in `eu-north-1` in the same AWS account.

A separate bootstrap stack provisions the shared Terraform backend, GitHub OIDC provider, deployment roles, runtime permission boundaries, API Gateway logging configuration, and environment-specific artifact buckets, artifact encryption keys and AWS Signer profiles.

## Repository structure

```text
.
├── .github/workflows/
│   ├── infra-deploy.yaml       # CI checks, packaging and environment promotion
│   └── deploy-environment.yaml # Reusable environment deployment
├── iac/
│   ├── bootstrap/              # State, OIDC, IAM, artifacts and signing
│   ├── env/
│   │   ├── staging/            # Staging root module and staging.tfvars
│   │   └── prod/               # Production root module and prod.tfvars
│   └── modules/                # Reusable AWS infrastructure modules
├── lambda/
│   ├── handler.py              # Request validation, persistence and response
│   └── requirements.txt        # Runtime dependencies
├── scripts/                    # Packaging, signing, deployment checks and tests
├── tests/
│   ├── unit/                   # Lambda unit tests
│   ├── integration/            # Deployed API and DynamoDB integration tests
│   └── requirements.txt         # Test and dependency-scanning dependencies
└── README.md
```

The `labels` module generates consistent names and ownership tags. Resources follow the `<environment>-health-check-<resource>` convention where AWS permits custom names (for example, `staging-health-check-lambda`). Shared resources use the `shared` prefix. AWS-mandated names, such as WAF and Lambda log group names, are accommodated.

### Environment configuration

Environment differences are defined in the respective `.tfvars` files rather than separate module implementations.

| Setting | Staging | Production |
| --- | --- | --- |
| AWS region | `eu-north-1` | `eu-north-1` |
| VPC CIDR | `10.10.0.0/16` | `10.20.0.0/16` |
| Private subnets | `10.10.1.0/24`, `10.10.2.0/24` | `10.20.1.0/24`, `10.20.2.0/24` |
| Availability Zones | `eu-north-1a`, `eu-north-1b` | `eu-north-1a`, `eu-north-1b` |
| Lambda memory / timeout | 128 MB / 10 s | 128 MB / 10 s |
| Reserved Lambda concurrency | Disabled (`-1`) | Disabled (`-1`) |
| API Gateway throttling (rate / burst) | 5 requests/s / 10 | 10 requests/s / 20 |
| WAF rate limit (configured request count) | 1000 | 2000 |
| CloudWatch log retention | 365 days | 365 days |
| DynamoDB deletion protection | Disabled | Enabled |
| Terraform state key | `staging/terraform.tfstate` | `prod/terraform.tfstate` |

## Prerequisites

- An AWS account with permissions to bootstrap IAM, S3, KMS, AWS Signer and related shared resources. Use an authorized bootstrap operator with temporary AWS credentials.
- A GitHub repository with GitHub Actions enabled and permission to configure environments, variables and deployment protection rules.
- Terraform **1.10.5** (the version pinned in CI), AWS CLI v2, Git and Bash for the bootstrap commands below.
- Python **3.13**, pip, curl, jq, zip, unzip and SHA-256 tooling for local packaging or testing. GitHub-hosted Ubuntu runners provide the automation environment.
- Sufficient AWS service quotas. The Terraform lock files pin the AWS provider to **6.75.0** and include Windows and Linux package checksums.

No long-lived AWS access key or secret key is required in GitHub Actions.

### 1. Configure the bootstrap stack

For a new deployment, clone this repository. If using a fork or a different AWS account, review the account and repository parameters first.

```bash
git clone https://github.com/novartisuser/luminor-serverless-healthcheck.git
cd luminor-serverless-healthcheck
aws sts get-caller-identity
```

Set the repository values in `iac/bootstrap/terraform.tfvars`:

| Terraform variable | Value |
| --- | --- |
| `resource_vars` | Application name, AWS region, shared environment and naming settings |
| `github_repository` | Target repository in `owner/repository` format |
| `github_owner_id` | Immutable GitHub owner ID |
| `github_repository_id` | Immutable GitHub repository ID |
| `environments` | `["staging", "prod"]` |

The repository and owner IDs can be obtained from the GitHub repository API (using the optional authenticated GitHub CLI):

```bash
gh api repos/OWNER/REPOSITORY --jq '{owner_id: .owner.id, repository_id: .id}'
```

The deployment role trust policy expects the OIDC audience `sts.amazonaws.com` and an exact subject of the form:

```text
repo:OWNER@OWNER_ID/REPOSITORY@REPOSITORY_ID:environment:staging
repo:OWNER@OWNER_ID/REPOSITORY@REPOSITORY_ID:environment:prod
```

Ensure the target repository uses GitHub's immutable OIDC subject format. Older repositories may need to opt in; see the [GitHub OIDC reference](https://docs.github.com/en/actions/reference/security/oidc). Do not broaden the trust policy to bypass a subject mismatch.

### 2. Provision shared resources and initialize remote state

The bootstrap stack creates its own S3 backend, so the first initialization requires local state. **Only follow the first-time procedure in a fresh checkout for a new stack with no existing state.** If the account already has an OIDC provider or other shared infrastructure, resolve existing Terraform ownership before creating duplicates.

Temporarily disable the S3 backend declaration and create the bootstrap resources locally:

```bash
mv iac/bootstrap/backend.tf iac/bootstrap/backend.tf.bootstrap-disabled

terraform -chdir=iac/bootstrap init -input=false -lockfile=readonly
terraform -chdir=iac/bootstrap validate
terraform -chdir=iac/bootstrap plan -out=bootstrap.tfplan
terraform -chdir=iac/bootstrap apply bootstrap.tfplan
```

Review the saved plan before applying. Once the bootstrap apply succeeds, capture the backend settings, make a private state backup, and restore the tracked backend declaration:

```bash
TF_STATE_BUCKET=$(terraform -chdir=iac/bootstrap output -raw tfstate_bucket_name)
TF_STATE_KMS_KEY_ARN=$(terraform -chdir=iac/bootstrap output -raw tfstate_kms_key_arn)

BACKUP_DIR=$(mktemp -d)
chmod 700 "$BACKUP_DIR"
cp iac/bootstrap/terraform.tfstate "$BACKUP_DIR/terraform.tfstate"
mv iac/bootstrap/backend.tf.bootstrap-disabled iac/bootstrap/backend.tf

terraform -chdir=iac/bootstrap init -migrate-state -lockfile=readonly \
  -backend-config=backend.hcl \
  -backend-config="bucket=$TF_STATE_BUCKET" \
  -backend-config="kms_key_id=$TF_STATE_KMS_KEY_ARN"

terraform -chdir=iac/bootstrap state list
terraform -chdir=iac/bootstrap output
rm -f iac/bootstrap/bootstrap.tfplan
```

Confirm the state migration when prompted and verify the resources are in the remote backend before removing redundant local state copies. Protect the backup as sensitive data. If a command fails, stop and resolve it; restore `backend.tf` before committing any changes.

For an already-bootstrapped stack, set the shell variables `TF_STATE_BUCKET` and `TF_STATE_KMS_KEY_ARN` to the existing bucket name and key ARN from the original bootstrap outputs (or obtain them from the authorized AWS operator). Initialize directly against that backend using the same arguments without `-migrate-state`. Do not initialize a new empty local state for existing resources.

The bootstrap state key is `bootstrap/terraform.tfstate`. The two application environments have separate state and lock objects in the same versioned, KMS-encrypted S3 bucket. Native S3 lock files are enabled with `use_lockfile = true`. See [Terraform S3 backend](https://developer.hashicorp.com/terraform/language/backend/s3) for backend configuration and locking.

Bootstrap changes are intentionally applied separately by the authorized operator after review; the environment deployment roles cannot administer the shared bootstrap stack.

### 3. Configure GitHub environments

Under **Settings → Environments**, create environments named exactly `staging` and `prod`. Restrict both to deployments from the `main` branch. Configure **Required reviewers** for `prod` to enforce manual approval; use an independent reviewer wherever possible.

Use the bootstrap outputs to configure the following **environment variables** (not repository secrets). For map outputs, select the value for the environment being configured.

| GitHub environment variable | Value from bootstrap |
| --- | --- |
| `AWS_ROLE_ARN` | `github_deployment_role_arns[environment]` |
| `AWS_DEFAULT_REGION` | `eu-north-1` (match the Terraform region) |
| `TF_STATE_BUCKET` | `tfstate_bucket_name` |
| `TF_STATE_KMS_KEY_ARN` | `tfstate_kms_key_arn` |
| `ARTIFACT_BUCKET_NAME` | `artifact_bucket_names[environment]` |
| `ARTIFACT_KMS_KEY_ARN` | `artifact_kms_key_arns[environment]` |
| `SIGNING_PROFILE_NAME` | `signing_profile_names[environment]` |
| `SIGNING_PROFILE_VERSION_ARN` | `signing_profile_version_arns[environment]` |

Retrieve outputs with `terraform -chdir=iac/bootstrap output` after initializing the backend. The workflow retrieves AWS credentials through OIDC and fetches API key values when needed, masking them in workflow logs. Do not store API key values or credentials in Git, `.tfvars` files or GitHub variables.

Configure repository branch protection for `main` to require pull request review and successful CI checks before merging.

## CI/CD pipeline

```mermaid
flowchart TD
    Start["Push, pull request or manual workflow run"] --> IaC["Infrastructure CI<br/>Terraform fmt, validate, Checkov"]
    Start --> App["Application CI<br/>Unit tests, coverage, pip-audit"]
    IaC --> Package["Build Lambda ZIP and SHA-256 checksum"]
    App --> Package
    Package --> Branch{"main branch?"}
    Branch -->|No| Done["CI completed; no AWS deployment"]
    Branch -->|Yes| Stg["Staging: OIDC, sign, plan, apply"]
    Stg --> Tests["Staging integration tests"]
    Tests -->|Fail| Stop["Block production"]
    Tests -->|Pass| Approval["Production approval"]
    Approval --> Prod["Production: OIDC, sign, plan, apply"]
    Prod --> Smoke["Production smoke test"]
```

The orchestration is defined in `infra-deploy.yaml`; common deployment steps are implemented once in `deploy-environment.yaml`.

1. **Infrastructure CI:** validates workflow syntax with Actionlint, Terraform formatting, common staging/prod configuration consistency, provider lock files and Terraform configuration. Checkov scans all three infrastructure roots and blocks deployment on unaccepted findings.
2. **Application CI:** installs dependencies, checks dependency consistency, runs unit tests with a minimum 95% coverage threshold, checks integration test discovery, audits Lambda runtime dependencies using pip-audit and checks script syntax.
3. **Package:** builds one ZIP with its runtime dependencies, verifies its checksum and uploads the ZIP and SHA-256 file as a GitHub Actions artifact, retained for 14 days.
4. **Deploy staging:** downloads and verifies the artifact, checks the deployment commit, assumes the staging role via OIDC and verifies state isolation. AWS Signer signs the artifact for staging. Terraform initializes the staging backend, validates, generates a saved plan using `staging.tfvars`, rechecks the commit, applies that exact plan and exports deployment outputs. The saved plan is removed even on failure.
5. **Staging quality gate:** runs the deployed API and DynamoDB integration tests and publishes a summary. Production cannot proceed if staging fails.
6. **Deploy production:** after approval, assumes the production role and repeats the reusable deployment using `prod.tfvars`. The same original ZIP from CI is signed separately using the production signing profile.
7. **Production verification:** runs a smoke test against the deployed endpoint and publishes its outcome.

Each signed deployment uses the exact S3 object version and signed ZIP hash. Lambda publishes a version and updates its `live` alias, which is the stable API Gateway invocation target. Deployment commits are checked before deployment and again before apply to prevent stale runs from applying an outdated revision of `main`.

### Trigger a staging deployment

1. Create a feature or fix branch, commit the changes and push the branch.
2. Open a pull request targeting `main` and wait for infrastructure CI, application CI and packaging to pass. Pull request and non-main job runs do not deploy to AWS.
3. Merge the reviewed pull request into `main`. Changes to infrastructure, Lambda, tests, scripts or workflow files trigger the deployment pipeline.
4. Open **Actions → Luminor Infrastructure Deployment** and follow **Deploy Staging**.
5. Review the Terraform deployment summary and all ten staging integration tests.
6. When the staging tests pass, production waits for approval. Approve only after reviewing the staging result and intended changes. Leave production unapproved if only staging validation is desired.

For a manual run, select **Actions → Luminor Infrastructure Deployment → Run workflow → main**. This follows the same CI, staging and production-approval path. A README-only push does not match the push path filters, so use a manual run when appropriate.

## API usage

| Method | Path | Access |
| --- | --- | --- |
| POST | `/health` | HTTPS, valid `x-api-key` header, JSON object containing `payload` |

The following commands use an authorized AWS CLI identity and Bash from the repository root. Initialize the staging Terraform backend using the existing bootstrap settings (see above), then retrieve the endpoint and API key ID:

```bash
terraform -chdir=iac/env/staging init -input=false -lockfile=readonly \
  -backend-config=backend.hcl \
  -backend-config="bucket=$TF_STATE_BUCKET" \
  -backend-config="kms_key_id=$TF_STATE_KMS_KEY_ARN"

HEALTH_ENDPOINT_URL=$(terraform -chdir=iac/env/staging output -raw health_endpoint_url)
API_KEY_ID=$(terraform -chdir=iac/env/staging output -raw api_key_id)

# Retrieve the key into a shell variable without printing it.
set +x
API_KEY=$(aws apigateway get-api-key \
  --api-key "$API_KEY_ID" \
  --include-value --query value --output text --region eu-north-1)
```

Send a request with curl:

```bash
curl -i --request POST "$HEALTH_ENDPOINT_URL" \
  --header "Content-Type: application/json" \
  --header "x-api-key: $API_KEY" \
  --data '{"payload":{"source":"manual-test","message":"hello"}}'
```

Expected successful response (HTTP 200):

```json
{
  "status": "healthy",
  "message": "Request processed and saved."
}
```

The response includes an `X-Request-Id` header containing a generated UUID. The Lambda stores the request ID, UTC timestamp, request metadata and payload in DynamoDB. The request ID is the table's string partition key.

| Scenario | Expected HTTP status |
| --- | --- |
| Valid key and valid payload | 200 |
| Missing payload, invalid JSON or non-object body | 400 |
| Missing or invalid API key | 403 |
| Persistence or unexpected application error | 500 |

For production, use the corresponding outputs from `iac/env/prod` and the production key. Unset the shell variable after testing with `unset API_KEY`. Never publish the key, request credentials or state output containing sensitive information.

## Security and design decisions

- **Least privilege:** separate OIDC deployment roles, Lambda execution roles and VPC flow-log roles. Scope permissions by ARN, account, region, environment and ownership tags where supported. Runtime permission boundaries limit the permissions deployment automation can attach to roles. The application role can write only to its own table; KMS decrypt access is scoped to the application key and DynamoDB service/table context.
- **IAM wildcard exceptions:** AWS APIs that lack resource-level authorization, creation-time resource IDs, service-required ARN patterns and KMS key policies need limited wildcard use. Policies use explicit actions and applicable conditions rather than unrestricted administrator access. Checkov exceptions are documented in Terraform where required.
- **Encryption:** customer-managed KMS keys protect DynamoDB, application log groups, Lambda environment variables, Terraform state and deployment artifacts. State and artifact buckets are versioned, block public access and use SSE-KMS. The S3 access-log destination uses SSE-S3 for service compatibility.
- **Network isolation:** Lambda runs in two private subnets with no public ingress or NAT-based internet access. DynamoDB access uses a gateway VPC endpoint with a restricted policy and HTTPS egress. The public API Gateway invokes Lambda through its service integration.
- **API protection:** AWS WAF managed rules and rate-based filtering, API Gateway throttling, API keys and usage plans provide layered request controls. API Gateway validates the request body before invocation; Lambda independently validates it as defense in depth.
- **Data handling:** structured logs include request identifiers, method, path and processing outcome rather than the complete request event. This deliberately avoids logging potentially sensitive headers and payload data. The accepted payload is persisted in the encrypted table. The service is intended for synthetic health-check data, not sensitive business or payment data.
- **Supply chain:** external GitHub Actions are pinned to commit SHAs; provider locks are read-only in CI. IaC and dependency scanning gate the build. ZIP checksums, versioned artifacts, environment-specific signing profiles and enforced Lambda code signing protect the deployment process.
- **Observability:** CloudWatch receives application, API Gateway, WAF and VPC flow logs. Lambda has active X-Ray tracing. Pipeline summaries expose deployment metadata and test outcomes without publishing key values.

### Assumptions and limitations

- The assignment uses one AWS account and one region with logical environment isolation. Separate AWS accounts and a regional disaster-recovery strategy would be preferable for a business-critical production system.
- API keys are exercise-level access controls, not user authentication or authorization. A real service should use an appropriate identity-based mechanism in addition to throttling. Usage-plan limits are best-effort, not a guarantee against denial-of-service attacks (see [API Gateway usage plans](https://docs.aws.amazon.com/apigateway/latest/developerguide/api-gateway-api-usage-plans.html)).
- Reserved Lambda concurrency is disabled because the test account's regional concurrency quota did not permit a positive reservation. Both environments share account concurrency; monitor quotas and revisit the setting with a larger quota.
- Production uses bounded retries on HTTP 403 (up to six attempts with 30-second waits) to tolerate the initial API key/usage-plan propagation delay. Other HTTP failures and invalid response bodies fail the smoke test immediately.
- Each successful health check writes a new record. The production smoke test therefore writes a synthetic test record as well. This is intentional for the exercise, not a read-only liveness probe.
- Terraform applies a saved plan and retains versioned state and Lambda artifacts. Automatic rollback, cross-region recovery and automatic production teardown are not configured.

## Testing

Run application tests locally with Python 3.13:

```bash
python -m pip install -r lambda/requirements.txt -r tests/requirements.txt
python -m pip check
python -m pytest tests/unit/ -v --cov=lambda --cov-report=term-missing --cov-fail-under=95
python -m pytest tests/integration/ --collect-only -q
python -m pip_audit -r lambda/requirements.txt --strict
```

After deploying staging, the integration suite can be run with an authorized AWS identity, the staging endpoint and API key ID retrieved above, and the staging table name. Retrieve the API key again if it was unset after the curl test:

```bash
set +x
API_KEY=$(aws apigateway get-api-key \
  --api-key "$API_KEY_ID" \
  --include-value --query value --output text --region eu-north-1)
DYNAMODB_TABLE_NAME=$(terraform -chdir=iac/env/staging output -raw dynamodb_table_name)
export HEALTH_ENDPOINT_URL API_KEY DYNAMODB_TABLE_NAME
export AWS_DEFAULT_REGION=eu-north-1
python -m pytest tests/integration/ -v
unset API_KEY
```

The ten integration tests cover valid requests and persistence, missing/invalid keys, invalid bodies, decimal payloads and unique request IDs. Production checks HTTP 200, the expected response body and the UUID response header.

### Deployment validation

The end-to-end pipeline was successfully exercised against both staging and production on 16 December 2026.

| Validation | Result |
| --- | --- |
| Terraform formatting, validation and IaC scans | Passed |
| Unit tests and coverage gate | Passed |
| Lambda runtime dependency audit | Passed |
| Artifact packaging, checksum and code signing | Passed |
| Staging Terraform deployment | Passed |
| Staging integration tests | Passed (10/10) |
| Manual production approval and Terraform deployment | Passed |
| Production smoke test | Passed |

See the repository's [GitHub Actions runs](https://github.com/novartisuser/luminor-serverless-healthcheck/actions) for execution history, deployment details and test summaries.

## Operations and cleanup

AWS resources incur charges, including WAF, KMS, logs, storage and requests. Review costs and quota limits in the target account. For maintenance, manage resources through Terraform instead of manual console changes. Review any plan before applying, including bootstrap policy updates.

If the exercise is no longer needed, an authorized operator should plan application teardown separately for production and staging, explicitly review production DynamoDB deletion protection and data retention, and remove shared bootstrap resources only after all application stacks are removed and their state has been safely retained or migrated. Never delete the shared state bucket while it is still managing infrastructure.

Terraform state, saved plans, local provider directories, deployment ZIP files and secret values must not be committed. Dependency lock files are tracked for reproducible initialization.
