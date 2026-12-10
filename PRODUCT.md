# Smart-API V1 | Product Definition

## Mission

Smart-API is a provider-neutral API execution gateway. An authenticated caller submits a task request. Smart-API validates the contract and permissions, applies an explicit execution policy, dispatches through one compatible execution authority, records the operation, and returns a normalized result.

## Smart-API owns

- Provider definitions, provider accounts, and credential references.
- Separate catalogues for inference models and API services.
- Official or account-scoped discovery where a provider supports it.
- Resource testing, activation controls, and capability/protocol metadata.
- A stable client execution contract.
- Manual execution and policy-based Smart execution.
- Idempotency, operation and attempt records, and reconciliation.
- Usage, quota, cost, health, latency, error, and audit records with provenance.
- Operator dashboard and playground using the same protected execution path.
- Cloudflare integration needed to host and operate this gateway.

## Smart-API does not own

- A caller's research strategy, evidence evaluation, editorial decisions, or business logic.
- Application-specific projects, jobs, workflow stages, content, or asset lifecycle.
- Human approval or publishing decisions.
- Media editing, rendering, or a separate automation platform.
- Browser automation or arbitrary user-defined executable code.

Those responsibilities remain with the calling application. Smart-API executes API requests and reports verifiable execution facts.

## Resource classes

| Class | Examples |
|---|---|
| Model | Text, vision, audio, image generation, video generation, embeddings, reranking |
| API Service | Search, extraction, image/video/audio APIs, compute, generic REST APIs |

A search API is not an inference model. A provider product name is not sufficient evidence of a concrete model ID, endpoint, protocol, capability, account access, or entitlement.

## Resource lifecycle

Catalogue presence, account discovery, test result, operator enablement, and current availability are independent facts.

A newly discovered resource starts DISABLED and NOT_TESTED. It is not eligible for routing until an operator explicitly enables it after a successful compatibility test. Discovery refresh must not overwrite operator decisions.

## Operational truth

Every usage, quota, cost, and health value must retain source and observation time. Supported provenance values are defined by the data model. Unknown values remain unknown; they are not silently changed to zero or estimated capacity.

Smart-API must not retry an operation blindly when provider acceptance is ambiguous. Such an operation enters reconciliation and retains any applicable reservation until its outcome is known.
