# Monitoring and Audit Logs

This document describes the logging setup for the lab.

## Components

| Component | Purpose |
|---|---|
| Log Analytics workspace | Central destination for audit logs |
| Key Vault diagnostic setting | Secret/key/certificate data-plane audit (`AuditEvent`) |
| NSG diagnostic settings | NSG events and rule counters |
| Subscription diagnostic setting | Activity Log for control-plane changes |
| Policy assignment | Microsoft cloud security benchmark in audit-only mode |

The workspace uses `PerGB2018`, 30-day retention and a 1 GB daily cap to keep
the lab cost predictable.

## Using the Logs

Log Analytics is queried with KQL. In normal use:

- **Portal:** Log Analytics workspace → **Logs** for interactive queries,
  saved queries, workbooks and alerts.
- **CLI/API:** `az monitor log-analytics query` for quick checks, scripts and
  automation.

The two tables used here are:

- `AzureDiagnostics` — Key Vault and NSGs audit events,
- `AzureActivity` — subscription Activity Log.

### Portal

1. Open **Log Analytics workspaces** and select the workspace from
   `terraform output -raw log_analytics_workspace_name`.
2. Open **Logs**.
3. Set the time range to **Last 24 hours**.
4. Paste a query and select **Run**.

Key Vault query:

```kusto
AzureDiagnostics
| where ResourceProvider == "MICROSOFT.KEYVAULT"
| where OperationName contains "Secret"
| project TimeGenerated, Resource, OperationName, CallerIPAddress, ResultType
| order by TimeGenerated desc
| take 20
```

Activity Log query:

```kusto
AzureActivity
| where CategoryValue in ("Administrative", "Security", "Policy", "Recommendation")
| project TimeGenerated, OperationNameValue, ResourceGroup, Caller, ActivityStatusValue
| order by TimeGenerated desc
| take 20
```

NSG query:

```kusto
AzureDiagnostics
| where ResourceProvider == "MICROSOFT.NETWORK"
| where Category in ("NetworkSecurityGroupEvent", "NetworkSecurityGroupRuleCounter")
| project TimeGenerated, Resource, Category, OperationName, ResultType
| order by TimeGenerated desc
| take 20
```

Queries can be saved and pinned to a dashboard from the same page.

## What Is Logged

### Key Vault

`AuditEvent` records include operations such as:

- reading a secret,
- creating or updating a secret,
- deleting a secret,
- changing Key Vault configuration.

`AllMetrics` sends Key Vault metrics to the workspace.

### NSG

The public and private NSGs send:

- `NetworkSecurityGroupEvent` — NSG events,
- `NetworkSecurityGroupRuleCounter` — rule hit counters.

These are diagnostic logs, not full flow logs. They show which NSG rules are
being hit without a separate flow-log storage account.

### Activity Log

The subscription diagnostic setting sends:

- `Administrative` — resource create/update/delete,
- `Security` — security-related control-plane events,
- `Policy` — policy evaluation and assignment events,
- `Recommendation` — Azure Advisor recommendations.

## Verification

Check the diagnostic settings in the portal:

- Key Vault → **Diagnostic settings**,
- public and private NSG → **Diagnostic settings**,
- Subscription → **Diagnostic settings**.

The workspace's own **Diagnostic settings** page configures the workspace itself,
not the sources that send data to it. Source settings live on each resource.

Generate a Key Vault audit event:

```bash
az keyvault secret show \
  --vault-name "$(terraform output -raw key_vault_name)" \
  --name app-db-connection-string \
  --query "name" -o tsv
```

Wait a few minutes for ingestion, then query the workspace:

```bash
az monitor log-analytics query \
  --workspace "$(terraform output -raw log_analytics_workspace_customer_id)" \
  --analytics-query "AzureDiagnostics | where ResourceProvider == 'MICROSOFT.KEYVAULT' | where OperationName contains 'Secret' | project TimeGenerated, Resource, OperationName, CallerIPAddress, ResultType | order by TimeGenerated desc | take 20" \
  -o table
```

Activity Log query:

```bash
az monitor log-analytics query \
  --workspace "$(terraform output -raw log_analytics_workspace_customer_id)" \
  --analytics-query "AzureActivity | where CategoryValue in ('Administrative','Security','Policy','Recommendation') | project TimeGenerated, OperationNameValue, ResourceGroup, Caller, ActivityStatusValue | order by TimeGenerated desc | take 20" \
  -o table
```

The same queries can be pasted into **Log Analytics → Logs**.

> **CLI note:** `az monitor log-analytics query` is part of the preview
> `log-analytics` extension. Its `--workspace` argument expects the workspace
> customer ID (GUID), not the ARM resource ID; the ARM ID returns
> `PathNotFoundError`. The portal queries above do not require the extension.

## Policy Compliance

The resource group has an audit-only assignment of the **Microsoft cloud
security benchmark** initiative. `enforce = false` means the policies do not
block deployments; they only report non-compliant resources.

### Dashboard

Open **Azure Policy → Compliance**, select the `mcsb-audit` assignment and
review the non-compliant resources and their recommendations.

### Report

Trigger a fresh evaluation:

```bash
az policy state trigger-scan \
  --resource-group "$(terraform output -raw resource_group_name)"
```

Generate the Markdown report:

```bash
./scripts/audit/export-policy-compliance.sh
```

The default output is:

```text
reports/policy-compliance.md
```

It lists non-compliant resources, policy reference IDs, actions and policy
definition IDs. Policy evaluation can take up to 30 minutes after the first
assignment.

### Accepted Risks

Some policy findings are intentional for this lab and are treated as accepted
risks, not open remediation items.

| Finding | Reason | Mitigation |
|---|---|---|
| DMZ VM has a public IP and exposes 80/443 | It is the public web entry point | NSG allows only 80/443 from the Internet and SSH only from Bastion |
| Key Vault has a public endpoint | Terraform needs the data plane to manage the secret | Firewall denies by default and allows only the deployer IP; the application uses the Private Endpoint |

## Notes

- Log ingestion is not instant; allow a few minutes.
- The daily cap stops ingestion after 1 GB in a day; for this lab that is
  intentional.
- Key Vault diagnostic logs use the `AzureDiagnostics` table by default.
