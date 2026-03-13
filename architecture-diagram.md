# Snowflake Notebook CI/CD — Architecture Diagram

## End-to-End Flow

```mermaid
flowchart TB
    subgraph Developer["Developer Workflow"]
        A[Edit Notebook Locally<br/>or in Snowsight Workspace] --> B[Git Commit & Push to main]
    end

    subgraph GitHub["GitHub"]
        B --> C[GitHub Actions Triggered<br/>deploy-dev.yml]
        C --> D[Checkout Code]
    end

    subgraph GHA_Terraform["GitHub Actions — Terraform Phase"]
        D --> E[terraform init]
        E --> F[terraform apply]
        F --> G[CREATE DATABASE IF NOT EXISTS<br/>DEV_DB]
        F --> H[CREATE SCHEMA IF NOT EXISTS<br/>DEV_DB.NOTEBOOKS]
        F --> I[CREATE STAGE IF NOT EXISTS<br/>DEV_NOTEBOOK_STAGE]
        F --> J[CREATE NOTEBOOK PROJECT<br/>IF NOT EXISTS<br/>SNOWPARK_NOTEBOOK_PROJECT]
        G --> H --> I --> J
    end

    subgraph GHA_Deploy["GitHub Actions — Deploy Phase"]
        J --> K[Python: deploy_notebooks.py]
        K --> L["PUT Test.ipynb →<br/>@DEV_DB.NOTEBOOKS.DEV_NOTEBOOK_STAGE"]
        L --> M["ALTER NOTEBOOK PROJECT<br/>ADD VERSION FROM '@stage'"]
    end

    subgraph Snowflake["Snowflake — Execution"]
        M --> N{How to Run?}
        N -->|Ad-hoc| O["EXECUTE NOTEBOOK PROJECT<br/>MAIN_FILE = 'Test.ipynb'<br/>RUNTIME = 'V2.2-CPU-PY3.11'<br/>COMPUTE_POOL = SYSTEM_COMPUTE_POOL_CPU"]
        N -->|Scheduled| P["CREATE TASK ... AS<br/>EXECUTE NOTEBOOK PROJECT"]
        P --> Q[ALTER TASK ... RESUME]
        O --> R[Notebook Runs on<br/>Container Runtime]
        Q --> R
        R --> S["Read: DEV_DB.SOURCE.SAMPLE_DATA"]
        S --> T["Write: DEV_DB.TARGET.SAMPLE_DATA"]
    end

    style Developer fill:#e1f5fe,stroke:#0288d1
    style GitHub fill:#fff3e0,stroke:#f57c00
    style GHA_Terraform fill:#f3e5f5,stroke:#7b1fa2
    style GHA_Deploy fill:#e8f5e9,stroke:#388e3c
    style Snowflake fill:#fce4ec,stroke:#c62828
```

## Authentication Flow

```mermaid
flowchart LR
    subgraph Secrets["GitHub Secrets"]
        S1[SNOWFLAKE_ACCOUNT]
        S2[SNOWFLAKE_USER]
        S3[SNOWFLAKE_ROLE]
        S4[SNOWFLAKE_WAREHOUSE]
        S5[SNOWFLAKE_PRIVATE_KEY]
    end

    subgraph Terraform["Terraform Provider"]
        S5 --> T1["SNOWFLAKE_JWT Authenticator<br/>(RSA Key-Pair)"]
        T1 --> T2[snowflake_execute resources]
    end

    subgraph Python["Python Script"]
        S5 --> P1["Write key to temp file<br/>$RUNNER_TEMP/rsa_key.p8"]
        P1 --> P2["Snowpark Session<br/>(key-pair auth)"]
        P2 --> P3["PUT files + ADD VERSION"]
    end

    style Secrets fill:#fff9c4,stroke:#f9a825
    style Terraform fill:#f3e5f5,stroke:#7b1fa2
    style Python fill:#e8f5e9,stroke:#388e3c
```

## Environment Promotion

```mermaid
flowchart LR
    subgraph Dev["DEV Environment"]
        D1["Push to main"] --> D2["deploy-dev.yml"]
        D2 --> D3["DEV_DB.NOTEBOOKS<br/>SNOWPARK_NOTEBOOK_PROJECT"]
    end

    subgraph Prod["PROD Environment"]
        P1["Push to release/**"] --> P2["deploy-prod.yml"]
        P2 --> P3["Manual Approval<br/>(GitHub Environment)"]
        P3 --> P4["PROD_DB.NOTEBOOKS<br/>SNOWPARK_NOTEBOOK_PROJECT"]
    end

    Dev -.->|"Promote via<br/>release branch"| Prod

    style Dev fill:#e8f5e9,stroke:#388e3c
    style Prod fill:#ffebee,stroke:#c62828
```

## Git Integration with Snowsight Workspace

```mermaid
flowchart LR
    subgraph Workspace["Snowsight Workspace"]
        W1[Open notebook from Git] --> W2[Edit Test.ipynb]
        W2 --> W3[Commit & Push]
    end

    subgraph GitAuth["Authentication"]
        W3 --> A1{Auth Method}
        A1 -->|OAuth| A2["snowflakedb app<br/>⚠️ Won't trigger Actions"]
        A1 -->|PAT| A3["Personal Access Token<br/>✅ Triggers Actions"]
    end

    subgraph Pipeline["CI/CD Pipeline"]
        A3 --> GH[GitHub Actions]
        GH --> SF[Deploy to Snowflake]
    end

    subgraph Manual["Manual Trigger"]
        A2 --> MT["gh workflow run<br/>or GitHub UI"]
        MT --> GH
    end

    style Workspace fill:#e1f5fe,stroke:#0288d1
    style GitAuth fill:#fff9c4,stroke:#f9a825
    style Pipeline fill:#e8f5e9,stroke:#388e3c
    style Manual fill:#fff3e0,stroke:#f57c00
```
