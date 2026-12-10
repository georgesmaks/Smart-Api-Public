# Smart-API V1 | Cloudflare Design and Verification

This document defines intended integration boundaries. It is not a report of the current Cloudflare account. No live resource identifiers, binding names, credentials, payment state, or deployment state are certified here.

## Worker

- One Smart-API Worker is the public application boundary.
- API and operator interface use the same authorization model.
- Production routes remain disabled until authentication, authorization, rate controls, logging redaction, and rollback have passed acceptance.
- Public health output must not reveal binding names, account identifiers, or internal configuration.

## D1

D1 is the authoritative structured store for Smart-API.

- Apply schema changes only through ordered, checksum-verified migrations.
- Test every migration against a disposable database first.
- Use the Worker D1 batch/transaction API for multi-statement atomic work.
- Do not use raw BEGIN, COMMIT, or ROLLBACK statements through the Worker D1 API.
- Use conditional updates for reservations, counters, and state transitions; verify affected-row counts.
- Verify schema version, foreign keys, indexes, and expected table/column definitions after every migration.

Official references:
- https://developers.cloudflare.com/d1/sql-api/
- https://developers.cloudflare.com/d1/reference/foreign-keys/
- https://developers.cloudflare.com/d1/reference/migrations/

## R2

Use a private bucket for large operation results and verified backup artifacts.

- Keep object keys opaque and scoped; never expose a public bucket by default.
- Record owner reference, key, MIME type, byte length, checksum, and creation time in D1.
- Verify downloaded bytes against the stored checksum.
- Define retention and lifecycle rules before enabling automated deletion.
- Rehearse restoration into an isolated target before relying on a backup for recovery.

## Secrets Store

- Store raw provider credentials and cryptographic key material outside source control and D1 metadata.
- Use explicit, least-privilege bindings and service scopes.
- Treat secret values as write-only. Read back metadata and binding configuration, never secret contents.
- Keep key versions and rotation state in the application ledger; store key material in the secret service.
- A secret existing in a store does not prove that the intended Worker or Gateway is bound to it.

## AI Gateway

AI Gateway is optional and must only be used for request protocols and modalities that it supports.

Before enabling a Gateway path, verify from current account state and current provider documentation:
- The exact Gateway and route identifiers.
- Provider configuration and credential binding.
- Whether BYOK-only behavior is available and enabled where required.
- Billing behavior, fallback behavior, spending controls, and applicable plan entitlements.
- Request/response protocol compatibility.
- Which layer owns retries, routing, and fallback.
- Logging and analytics redaction.

Never assume that a stored payment limit is active, that a zero balance prevents charges, or that the presence of a secret creates a usable provider configuration. No paid test is performed as part of foundation validation.

## Workflows

Introduce Workflows only for a defined durable or long-running task. Each step that may call an external service must persist a request identity and be safe when replayed. Workflow retry behavior must not bypass Smart-API idempotency or operation reconciliation.

## Environment verification gate

Before any deployment or migration, record read-only evidence for the exact account and environment:
1. Account and plan context.
2. Worker identity, deployed version, routes, domains, and bindings.
3. D1 identity, current schema, migration history, and recovery options.
4. R2 bucket identity, access policy, object integrity, and retention.
5. Secrets Store metadata, scopes, and binding references without reading values.
6. AI Gateway configuration, billing controls, provider routes, and logging state.
7. A rollback procedure and isolated recovery test.

Unknown or inaccessible state must be recorded as NOT VERIFIED, never inferred from a local configuration file.
