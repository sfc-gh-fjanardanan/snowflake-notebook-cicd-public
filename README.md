# Snowflake Notebook CI/CD Pipeline

Deploy Snowflake Notebooks in Workspaces from Dev to Prod using GitHub Actions and Terraform.

## Architecture

```
GitHub (main branch) → GitHub Actions → Terraform (infra) → Snow CLI (upload) → NPO (execute)
```

- **Single Snowflake account** with environment separation by database (`DEV_DB` / `PROD_DB`)
- **Terraform** provisions databases, schemas, stages, and Notebook Project Objects (NPOs)
- **GitHub Actions** orchestrates the CI/CD pipeline
- **RSA key-pair authentication** (no passwords)

## Project Structure

```
├── README.md
├── requirements.txt
├── .gitignore
├── notebooks/
│   └── Test.ipynb                          # Snowpark notebook code
├── scripts/
│   ├── deploy_notebooks.py                 # Uploads notebook to stage, creates/updates NPO
│   ├── session_utils.py                    # Snowpark session factory (env vars, key-pair, toml)
│   └── upload_notebooks.sh                 # Bash wrapper for deploy script
├── terraform/
│   ├── modules/
│   │   └── notebook_project/
│   │       ├── main.tf                     # Core resources (DB, schema, stage, NPO)
│   │       ├── variables.tf                # Module inputs
│   │       └── outputs.tf                  # Module outputs
│   └── environments/
│       ├── dev/
│       │   ├── provider.tf                 # Snowflake provider config
│       │   ├── main.tf                     # Module invocation
│       │   └── terraform.tfvars            # DEV environment values
│       └── prod/
│           ├── provider.tf
│           ├── main.tf
│           └── terraform.tfvars            # PROD environment values
└── .github/
    └── workflows/
        ├── deploy-dev.yml                  # Triggers on push to main
        └── deploy-prod.yml                 # Triggers on push to release/**
```

## Snowflake Objects Created

| Environment | Database | Schema | Stage | NPO |
|-------------|----------|--------|-------|-----|
| DEV | `DEV_DB` | `NOTEBOOKS` | `DEV_NOTEBOOK_STAGE` | `SNOWPARK_NOTEBOOK_PROJECT` |
| PROD | `PROD_DB` | `NOTEBOOKS` | `PROD_NOTEBOOK_STAGE` | `SNOWPARK_NOTEBOOK_PROJECT` |

Additional schemas used by the notebook:
- `DEV_DB.SOURCE` — source data
- `DEV_DB.TARGET` — transformed output

## How It Works

### CI/CD Flow

1. **Push to `main`** → triggers `deploy-dev.yml`
   - Terraform creates infrastructure (DB, schema, stage, NPO) using `CREATE IF NOT EXISTS`
   - Python script uploads notebook to stage and adds a new NPO version
2. **Push to `release/**`** → triggers `deploy-prod.yml`
   - Same flow targeting `PROD_DB`
   - Requires manual approval via GitHub environment protection rules
3. **Pull requests to `main`** → runs Terraform plan only (no deploy)

### Terraform Approach

All resources use `snowflake_execute` with `CREATE IF NOT EXISTS` for idempotency. This avoids the need for a remote Terraform state backend since each CI run starts fresh.

### Authentication

- **GitHub Actions → Snowflake**: RSA key-pair via `SNOWFLAKE_JWT` authenticator
- Private key stored as GitHub secret (`SNOWFLAKE_PRIVATE_KEY`)
- Terraform provider and Snowpark session both use key-pair auth

## GitHub Secrets Required

| Secret | Description |
|--------|-------------|
| `SNOWFLAKE_ACCOUNT` | Account identifier (e.g., `myorg-myaccount`) |
| `SNOWFLAKE_ORG` | Snowflake organization name |
| `SNOWFLAKE_USER` | Snowflake username |
| `SNOWFLAKE_ROLE` | Role for deployment (e.g., `SYSADMIN`) |
| `SNOWFLAKE_WAREHOUSE` | Warehouse for notebook operations |
| `SNOWFLAKE_PRIVATE_KEY` | RSA private key (PEM format, unencrypted) |

## Running the Deployed Notebook

### Ad-hoc Execution

```sql
EXECUTE NOTEBOOK PROJECT "DEV_DB"."NOTEBOOKS"."SNOWPARK_NOTEBOOK_PROJECT"
  MAIN_FILE = 'Test.ipynb'
  QUERY_WAREHOUSE = 'USER_WH'
  RUNTIME = 'V2.2-CPU-PY3.11'
  COMPUTE_POOL = SYSTEM_COMPUTE_POOL_CPU;
```

### Scheduled Execution (via Task)

```sql
CREATE OR REPLACE TASK DEV_DB.NOTEBOOKS.RUN_NOTEBOOK_TASK
  WAREHOUSE = 'USER_WH'
  SCHEDULE = 'USING CRON 0 8 * * * America/Los_Angeles'
AS
  EXECUTE NOTEBOOK PROJECT "DEV_DB"."NOTEBOOKS"."SNOWPARK_NOTEBOOK_PROJECT"
    MAIN_FILE = 'Test.ipynb'
    QUERY_WAREHOUSE = 'USER_WH'
    RUNTIME = 'V2.2-CPU-PY3.11'
    COMPUTE_POOL = SYSTEM_COMPUTE_POOL_CPU;

ALTER TASK DEV_DB.NOTEBOOKS.RUN_NOTEBOOK_TASK RESUME;
```

### Available Runtimes

```sql
SHOW RUNTIMES;
```

Common values: `V2.2-CPU-PY3.11`, `V2.2-CPU-PY3.10`, `1.0`

### Viewing Run History

In Snowsight: **Catalog → Database Explorer → DEV_DB → NOTEBOOKS → Notebook Project Objects → SNOWPARK_NOTEBOOK_PROJECT → Run history**

## What the Notebook Does

`Test.ipynb` reads data from `DEV_DB.SOURCE.SAMPLE_DATA`, adds a `PROCESSED_AT` timestamp column, and writes the result to `DEV_DB.TARGET.SAMPLE_DATA`.

## Network Configuration

GitHub Actions runners need network access to Snowflake. Create a network rule and attach it to a network policy. For production, scope the allowed IP ranges to [GitHub's published runner IPs](https://api.github.com/meta) rather than allowing all IPs.

## Local Development

Requires Snow CLI:

```bash
snow sql -q "SELECT 1;" -c <your_connection_name>
```

## Responsibility Split: Terraform vs GitHub Actions

| Terraform (Infrastructure) | GitHub Actions / Python (Deployment) |
|---|---|
| `CREATE DATABASE IF NOT EXISTS` | `PUT` notebook files to stage |
| `CREATE SCHEMA IF NOT EXISTS` | `ALTER NOTEBOOK PROJECT ... ADD VERSION FROM '@stage'` |
| `CREATE STAGE IF NOT EXISTS` | |
| `CREATE NOTEBOOK PROJECT IF NOT EXISTS ... FROM '@stage'` | |

Terraform creates the empty containers. GitHub Actions fills them with code and versions.

## Important Considerations and Gotchas

### Things to Remember

- **No remote Terraform state** — Each CI run starts fresh with no state file. All resources use `CREATE IF NOT EXISTS` via `snowflake_execute` for idempotency. If you add a remote state backend (S3, GCS), you can switch to native Terraform resources.
- **Stage = source of truth for NPO versions** — `ADD VERSION` snapshots whatever is on the stage at that moment. If someone manually uploads files to the stage, the next version will include them.
- **NPOs use caller's rights** — The user who runs `EXECUTE NOTEBOOK PROJECT` determines permissions, not the role. All the user's roles are activated.
- **RUNTIME and COMPUTE_POOL are mandatory** — `EXECUTE NOTEBOOK PROJECT` requires both parameters. Example: `RUNTIME = 'V2.2-CPU-PY3.11'`, `COMPUTE_POOL = SYSTEM_COMPUTE_POOL_CPU`.
- **NPO versions are immutable** — You can't edit a deployed version. Each deploy creates a new one. Old versions accumulate.
- **Workspace OAuth commits don't trigger GitHub Actions** — GitHub's design prevents pushes from OAuth apps (like the `snowflakedb` app) from triggering workflows. Use a Personal Access Token (PAT) instead, or trigger workflows manually.
- **Network policy** — For production, scope network rules to [GitHub's published runner IPs](https://api.github.com/meta) rather than allowing all IPs.

### What Can Go Wrong

| Issue | Cause | Fix |
|-------|-------|-----|
| `Source notebook project location must match` | NPO was created from stage A, but files uploaded to stage B | Always upload to the same stage the NPO was created from |
| `EXECUTE NOTEBOOK PROJECT` fails with permission error | Missing USAGE on database, schema, NPO, warehouse, or compute pool | Grant USAGE on all required objects to the executing user's roles |
| Notebook fails at runtime with missing tables | Notebook uses unqualified table names (no database/schema prefix) | Use fully qualified names (e.g., `DEV_DB.SOURCE.TABLE`) or add `USE DATABASE`/`USE SCHEMA` in the notebook |
| Task execution fails | Task created with `EXECUTE AS USER` clause | Not supported with `EXECUTE NOTEBOOK PROJECT` — remove the clause |
| GitHub Actions not triggered after workspace commit | Pushed via OAuth app (snowflakedb) | Use a PAT for auth, or trigger workflow manually |
| Terraform apply fails on re-run | Object already exists (when using native resources without state) | Use `snowflake_execute` with `CREATE IF NOT EXISTS` instead of native resources |
| GitHub Actions runner blocked by network policy | Runner IP not in allowed list | Add GitHub runner IPs to the network rule |

### Git Integration with Snowflake Workspaces

To edit notebooks directly in Snowsight and push to GitHub:

1. Create an API integration: `CREATE API INTEGRATION ... API_PROVIDER = GIT_HTTPS_API`
2. In Snowsight: **Projects → Workspaces → From Git repository**
3. Paste repo URL, select the API integration, authenticate with OAuth or PAT
4. Edit, commit, and push from the workspace

**Note:** For CI/CD to trigger on workspace pushes, use a PAT (not OAuth) for authentication.

## References

- [Snowflake Notebooks in Workspaces](https://docs.snowflake.com/en/user-guide/ui-snowsight/notebooks-in-workspaces/notebooks-in-workspaces-overview)
- [Run and Schedule Notebooks](https://docs.snowflake.com/en/user-guide/ui-snowsight/notebooks-in-workspaces/notebooks-in-workspaces-schedule)
- [EXECUTE NOTEBOOK PROJECT](https://docs.snowflake.com/en/sql-reference/sql/execute-notebook-project)
- [Data Engineering with Notebooks Quickstart](https://www.snowflake.com/en/developers/guides/data-engineering-with-notebooks/)
