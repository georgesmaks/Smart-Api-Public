# Smart-API V1 | Data Model

## Storage boundaries

- D1 is the source of truth for structured application state.
- R2 stores large binary objects and backup artifacts.
- Secrets Store stores secret values and encryption key material.
- Provider-reported facts, locally observed facts, estimates, manual values, and unknown values remain distinguishable.

## Main table groups

| Group | Tables | Responsibility |
|---|---|---|
| Identity | clients, client_api_keys | Caller identity and hashed API keys |
| Providers | providers, provider_accounts, credentials | Provider and account lifecycle |
| Secret material | encryption_key_versions, credential_secrets | Key versions and encrypted credentials |
| Catalogue | models, api_services, resource_aliases | Separate inference and API-service resources |
| Discovery | discovery_runs, discovery_snapshot_items | Immutable discovery evidence |
| Policy | routing_policies, budget_policies, quota_policies | Execution and eligibility constraints |
| Runtime | operations, operation_attempts, operation_events | Idempotent operation and attempt ledger |
| Metering | usage_events, budget_windows, budget_reservations, quota_snapshots, quota_windows, quota_reservations | Usage, cost, and reservations |
| Integration and governance | callback_endpoints, audit_events, alert_rules, alert_events, schema_migrations | Callbacks, audit, alerts, and schema history |

Only tables actually created in database/schema.sql are part of the current foundation. Future tables must not be described as implemented until added and tested.

## Money representation

All USD amounts stored in D1 use integer micro-USD (1 USD = 1,000,000 micro-USD). Do not store money in SQLite REAL columns. API clients may submit a decimal USD string with at most six fractional digits; the trusted Worker converts it exactly to an integer before storage. Currency is explicit. Additional currencies require an explicit conversion and rounding design before they are accepted.

Quota units and usage quantities are not money and may use numeric representations appropriate to their provider metric.

## Identity and credentials

- client_api_keys stores a one-way key hash, a display prefix, and a pepper version. The pepper itself is stored only in the secret service.
- credentials stores metadata and a backend reference, not the raw provider key.
- credential_secrets stores authenticated ciphertext, nonce, and key version for the D1-envelope backend.
- Credential backend consistency and secret-row presence are enforced in the application service and tested in credential lifecycle acceptance.
- Never include key values or ciphertext in logs, issue descriptions, or ordinary exports.

## Catalogue and discovery

Models and API services are distinct resource kinds. Every resource has a provider account, protocol, capabilities, provenance, operator state, test state, and availability.

Discovery writes an immutable run and snapshot. A failed refresh does not erase the last successful snapshot and does not alter operator enablement, aliases, or priority. New resources start disabled.

## Operations and idempotency

- An operation belongs to one authenticated client.
- (client_id, idempotency_key) is unique.
- Request hash is calculated from the canonical, validated request.
- Manual execution must identify an exact provider account and resource. Idempotency is checked before reservation, route selection, or dispatch.
- Each provider dispatch is represented by an attempt.
- Ambiguous acceptance is recorded as reconciliation-required; a new paid attempt is not dispatched until the previous attempt is resolved.
- Callback endpoints must belong to the same authenticated client as the operation they serve.

Polymorphic resource IDs and cross-table ownership rules that cannot be expressed by a normal foreign key must be validated in the service layer and covered by tests. This includes confirming that a selected resource belongs to the selected provider account, and that an operation event callback belongs to the same client as its operation. Enforce payload and retained-result size limits before writing JSON or binary data.

## Provenance

Usage, cost, and quota source values are independent. Each record must retain source, observation time, and validity where applicable. Missing data remains UNKNOWN or NULL; never silently convert missing information into zero.
