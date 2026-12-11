# Monitoring and Audit Logs

This document describes the logging setup for the lab.

## Components

| Component | Purpose |
|---|---|
| Log Analytics workspace | Central destination for audit logs |
| Key Vault diagnostic setting | Secret/key/certificate data-plane audit (`AuditEvent`) |
| Subscription diagnostic setting | Activity Log for control-plane changes |

The workspace uses `PerGB2018`, 30-day retention and a 1 GB daily cap to keep
the lab cost predictable.

## Using the Logs

Log Analytics is queried with KQL. In normal use:

- **Portal:** Log Analytics workspace → **Logs** for interactive queries,
  saved queries, workbooks and alerts.
- **CLI/API:** `az monitor log-analytics query` for quick checks, scripts and
  automation.

The two tables used here are:

- `AzureDiagnostics` — Key Vault audit events,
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
| take 20
```

Activity Log query:

```kusto
AzureActivity
| where CategoryValue in ("Administrative", "Security", "Policy", "Recommendation")
| project TimeGenerated, OperationNameValue, ResourceGroup, Caller, ActivityStatusValue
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

### Activity Log

The subscription diagnostic setting sends:

- `Administrative` — resource create/update/delete,
- `Security` — security-related control-plane events,
- `Policy` — policy evaluation and assignment events,
- `Recommendation` — Azure Advisor recommendations.

## Verification

Check the diagnostic settings in the portal:

- Key Vault → **Diagnostic settings**,
- Subscription → **Diagnostic settings**.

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
  --analytics-query "AzureDiagnostics | where ResourceProvider == 'MICROSOFT.KEYVAULT' | where OperationName contains 'Secret' | project TimeGenerated, Resource, OperationName, CallerIPAddress, ResultType | take 20" \
  -o table
```

Activity Log query:

```bash
az monitor log-analytics query \
  --workspace "$(terraform output -raw log_analytics_workspace_customer_id)" \
  --analytics-query "AzureActivity | where CategoryValue in ('Administrative','Security','Policy','Recommendation') | project TimeGenerated, OperationNameValue, ResourceGroup, Caller, ActivityStatusValue | take 20" \
  -o table
```

The same queries can be pasted into **Log Analytics → Logs**.

> **CLI note:** `az monitor log-analytics query` is part of the preview
> `log-analytics` extension. Its `--workspace` argument expects the workspace
> customer ID (GUID), not the ARM resource ID; the ARM ID returns
> `PathNotFoundError`. The portal queries above do not require the extension.

## Notes

- Log ingestion is not instant; allow a few minutes.
- The daily cap stops ingestion after 1 GB in a day; for this lab that is
  intentional.
- Key Vault diagnostic logs use the `AzureDiagnostics` table by default.
