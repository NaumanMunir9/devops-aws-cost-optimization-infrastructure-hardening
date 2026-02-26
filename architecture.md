# Architecture Diagrams

## 1. High-Level System Architecture

```mermaid
flowchart TB
    subgraph Internet["🌐 Internet"]
        Users[Users / API Clients]
    end

    subgraph AWS["☁️ AWS — Production & Staging"]
        subgraph Edge["🌐 Edge Layer"]
            CF[Amazon CloudFront\nCDN Distribution]
            R53[Route 53\nDNSSEC Enabled]
        end

        subgraph Compute["⚙️ Compute Layer"]
            EC2P[EC2 Fleet\nProduction]
            EC2S[EC2 Fleet\nStaging]
            SSH[SSH Bastion\nHardened Gateway]
        end

        subgraph Data["🗂️ Data Layer"]
            RDSP[RDS TimescaleDB\nProduction — Full size]
            RDSS[RDS TimescaleDB\nStaging — db.t3.medium]
        end

        subgraph Security["🔒 Security"]
            SG_PROD[Security Groups\nProduction — Least Privilege]
            SG_STG[Security Groups\nStaging — Least Privilege]
            DNSSEC_P[DNSSEC KSK\nProduction Zone]
            DNSSEC_S[DNSSEC KSK\nStaging Zone]
        end

        subgraph Observability["📊 Observability & Logging"]
            CW[CloudWatch Alarms\nCPU · DB · 5xx · Memory]
            CWLG[CloudWatch Log Groups\n90-day retention]
            CFLOGS[S3 CloudFront Logs\n90-day retention]
            SNS[SNS Topic\nAlert notifications]
        end

        subgraph Backup["💾 Backup"]
            BKP[AWS Backup\nRDS daily snapshots]
        end

        subgraph Cost["💰 Cost Layer"]
            CE[Cost Explorer\nUsage analysis]
            CO[Compute Optimizer\nRightsizing]
            SP[Savings Plans\n1-Year Partial Upfront]
        end
    end

    Users --> R53
    R53 --> CF
    CF --> EC2P
    EC2P --> RDSP
    EC2S --> RDSS

    R53 --> DNSSEC_P
    R53 --> DNSSEC_S

    CF --> CFLOGS
    EC2P --> SG_PROD
    EC2S --> SG_STG
    SSH --> SG_PROD

    RDSP --> BKP
    EC2P --> CW
    RDSP --> CW
    CF --> CW
    CW --> SNS
    EC2P --> CWLG

    CE --> SP
    CO --> EC2P
```

---

## 2. Cost Optimization Decision Flow

```mermaid
flowchart LR
    subgraph Analysis["📊 90-Day Analysis"]
        A1[Pull Cost Explorer\nusage data] --> A2[Identify stable\nbaseline hours]
        A2 --> A3[Identify burstable\nspike hours]
    end

    subgraph Decision["🤔 Savings Plan Decision"]
        D1{Stable baseline\n> 50% of usage?}
        D2[Buy Compute SP\nfor baseline ONLY]
        D3[Stay On-Demand\nuntil pattern stabilizes]
        D4{Large steady\nRDS instance?}
        D5[Buy Reserved\nInstance — 1yr]
        D6[Stay On-Demand\nRDS]
    end

    subgraph Rightsizing["⚙️ Rightsizing"]
        R1[Compute Optimizer\nrecommendations]
        R2[CloudWatch metrics\nCPU avg < 10%]
        R3[Downsize instance\nor switch family]
        R4[Schedule stop/start\nfor staging]
    end

    A3 --> D1
    D1 -- Yes --> D2
    D1 -- No --> D3
    A1 --> D4
    D4 -- Yes --> D5
    D4 -- No --> D6

    R1 --> R2
    R2 --> R3
    EC2S -- staging idle --> R4

    style D2 fill:#22c55e,color:#fff
    style D5 fill:#22c55e,color:#fff
    style D3 fill:#f59e0b,color:#fff
```

---

## 3. Security Hardening Architecture

```mermaid
flowchart TB
    subgraph External["🌐 External"]
        INET[Internet Traffic]
        DEVS[Developers / Ops]
    end

    subgraph Perimeter["🔒 Perimeter"]
        CF_WAF[CloudFront\n+ Firewall Rules]
        SG_CF[Security Group\nCloudFront CIDR only]
    end

    subgraph Internal["⚙️ Internal VPC"]
        SG_APP[App Security Group\nHTTP 80/443 from CF only]
        SG_DB[DB Security Group\nPort 5432 from App SG only]
        SG_SSH[Bastion SG\nPort 22 from known CIDRs only]

        SSH_GW[SSH Bastion\nAmazon Linux 2023\nNo password auth]
        APP[EC2 App Servers]
        DB[RDS TimescaleDB]
    end

    subgraph DNS["🌐 DNS Layer"]
        R53[Route 53 Hosted Zone]
        DNSSEC_KSK[DNSSEC Key Signing Key]
        DNSSEC_ZSK[Zone Signing]
    end

    INET --> CF_WAF
    CF_WAF --> SG_CF
    SG_CF --> SG_APP
    DEVS --> SG_SSH
    SG_SSH --> SSH_GW
    SSH_GW --> APP
    SG_APP --> APP
    APP --> SG_DB
    SG_DB --> DB

    R53 --> DNSSEC_KSK
    DNSSEC_KSK --> DNSSEC_ZSK
```

---

## 4. Observability & Alerting Stack

```mermaid
flowchart LR
    subgraph Sources["📡 Metric Sources"]
        M1[EC2 CPU / Network / Status]
        M2[RDS Connections / Storage / CPU]
        M3[CloudFront 5xx / 4xx / Latency]
        M4[RDS FreeStorageSpace]
    end

    subgraph CW["📊 CloudWatch"]
        A1[Alarm: EC2 CPU > 80%]
        A2[Alarm: RDS CPU > 75%]
        A3[Alarm: RDS Connections > 80%]
        A4[Alarm: CloudFront 5xx > 1%]
        A5[Alarm: RDS Storage < 10 GB]
        A6[Alarm: EC2 StatusCheck Failed]
        LG[Log Groups\nApp + System logs\n90-day retention]
    end

    subgraph Notify["🔔 Notification"]
        SNS[SNS Topic]
        EMAIL[Email Alerts]
        SLACK[Slack / PagerDuty\noptional webhook]
    end

    M1 --> A1
    M1 --> A6
    M2 --> A2
    M2 --> A3
    M2 --> A5
    M3 --> A4
    M4 --> A5

    A1 --> SNS
    A2 --> SNS
    A3 --> SNS
    A4 --> SNS
    A5 --> SNS
    A6 --> SNS

    SNS --> EMAIL
    SNS --> SLACK
```

---

## 5. Terraform Module Structure

```mermaid
flowchart TB
    subgraph Root["terraform/ (root)"]
        MAIN[main.tf\nModule calls]
        VARS[variables.tf]
        OUTS[outputs.tf]
        VERS[versions.tf\nAWS provider ~> 5.0]
        TFVARS[terraform.tfvars]
    end

    subgraph MOD1["module: cloudwatch-alarms"]
        M1A[EC2 CPU alarm]
        M1B[RDS alarms × 3]
        M1C[CloudFront alarms]
        M1D[SNS topic]
    end

    subgraph MOD2["module: security-groups"]
        M2A[App SG — CF-only inbound]
        M2B[DB SG — App SG-only inbound]
        M2C[Bastion SG — known CIDRs]
    end

    subgraph MOD3["module: cloudfront-logging"]
        M3A[S3 log bucket]
        M3B[Bucket lifecycle policy\n90-day retention]
        M3C[CloudFront logging config]
    end

    subgraph MOD4["module: backup"]
        M4A[AWS Backup vault]
        M4B[Backup plan — daily]
        M4C[RDS selection]
    end

    MAIN --> MOD1
    MAIN --> MOD2
    MAIN --> MOD3
    MAIN --> MOD4
```

---

## 6. CI/CD Pipeline Flow

```mermaid
sequenceDiagram
    participant Dev as Developer
    participant GH as GitHub
    participant GHA as GitHub Actions
    participant TF as Terraform Cloud / S3 Backend
    participant AWS as AWS

    Dev->>GH: Push to feature branch
    GH->>GHA: Trigger workflow (push)
    GHA->>TF: terraform init
    GHA->>TF: terraform validate
    GHA->>AWS: terraform plan (read-only)
    GHA->>GH: Post plan output as PR comment

    Dev->>GH: Merge PR to main
    GH->>GHA: Trigger workflow (main push)
    GHA->>TF: terraform init
    GHA->>AWS: terraform apply --auto-approve
    GHA->>GH: Report apply status
```
