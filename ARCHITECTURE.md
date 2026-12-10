# Smart-API V1 | Architecture

## Logical shape

API clients and the Operator Browser call the Smart-API Worker. The Worker authenticates and authorizes each request, validates contracts, evaluates policy, records idempotency and operation state, dispatches through one execution authority, and returns a normalized result.

The Worker uses:
- D1 for identities, catalogue, policy, operation ledger, accounting, audit, and alerts.
- R2 for large results and verified backup artifacts.
- Secrets Store for secret values and cryptographic key material.
- AI Gateway only as an optional compatible inference execution path.
- Cloudflare Workflows only when a demonstrated durable long-running task requires them.

## Components

**Smart-API Worker** is the public API boundary and operator interface host. It authenticates every caller, enforces authorization, validates contracts, and owns the operation lifecycle. The client never chooses internal resource bindings.

**D1** stores structured state. It is the canonical application ledger.

**R2** stores large binary results and verified backup/export artifacts. D1 stores object references, content types, sizes, and checksums. R2 is not an operational database.

**Secrets Store** holds service secrets and key material through explicitly scoped bindings. Secret values are never written to source control, D1 metadata, ordinary application logs, or API responses.

**AI Gateway** is an optional execution path for compatible inference requests. It is not automatically a second router. The execution authority is fixed per attempt.

**Cloudflare Workflows** are optional. They are introduced only for a demonstrated durable, long-running task that cannot be handled safely within the synchronous Worker request lifecycle.

## Execution authority

Manual mode must use the explicitly requested provider account and resource or fail with an incompatibility error. It must never silently substitute another candidate. Every provider attempt has exactly one execution authority:

- SMART_API_NATIVE: Smart-API selects the provider/resource and owns bounded retries and compatible fallback.
- AI_GATEWAY: Smart-API selects the Gateway route/configuration; the Gateway owns provider selection and any configured retry/fallback within that attempt.

Do not layer independent retry or fallback loops over the same attempt. An ambiguous provider acceptance is reconciled before another paid dispatch.

## D1 consistency rules

Idempotency lookup must happen before reservation or provider dispatch. Multi-row state transitions that must succeed or fail together use the D1 batch/transaction mechanism supported by the Worker binding. Do not issue raw BEGIN, COMMIT, or ROLLBACK statements through the D1 Worker API. For counters and reservations, use conditional updates with explicit limits and verify the affected rows before proceeding.

Every external call must have a persisted request identity and a safe replay strategy. Workflows, if later introduced, must use the same identities and idempotency rules.

## Data separation

- D1: structured metadata, operation state, and accounting ledger.
- R2: large binary payloads and backup artifacts.
- Secrets Store: secret values and cryptographic key material.
- Caller: application-specific intent, business workflow, content, and approvals.

The gateway stores only the minimum caller correlation reference needed for traceability. It does not become the caller's project or workflow database.

## Scaling

Start with one public Worker and one D1 database. Add Queues, Durable Objects, separate Workers, or additional databases only after measurements show a specific need and the change has a tested recovery and consistency design.
