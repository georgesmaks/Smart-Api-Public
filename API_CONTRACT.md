# Smart-API V1 | Public API Contract

## Authentication

- Client requests use X-Smart-API-Key.
- Operator routes use a separate trusted operator identity and authorization layer.
- Client identity is derived from the authenticated key, never from request JSON.

## Create operation

POST /v1/operations

Required headers:
- X-Smart-API-Key
- Idempotency-Key
- Content-Type: application/json

The request must validate against contracts/operation-request.schema.json. The Worker enforces a total request-body limit before JSON parsing; the initial limit is 1 MiB and may be changed only with an explicit compatibility decision.

The request describes an API task, service category, input, execution mode, optional resource preferences, required capabilities, and bounded constraints. Manual mode requires an explicit `provider_account_preference` and `resource_preference`; Smart mode may omit both. It must not encode application workflow stages or gateway-internal credentials.

max_cost_usd, when supplied, is a decimal string with up to six fractional digits. The Worker converts it exactly to integer micro-USD before policy evaluation or persistence.

## Response

The response must validate against contracts/operation-response.schema.json.

- 200: operation completed synchronously.
- 202: operation accepted for asynchronous processing; a status URL is returned.
- 4xx: invalid request, denied permission, or idempotency conflict.
- 5xx: internal failure before an unresolved provider dispatch.

## Read operation and result

- GET /v1/operations/{operation_id}
- GET /v1/operations/{operation_id}/result

A client can read only its own operation and result. An Operator may access records only through explicitly authorized administrative routes.

Large results are returned as scoped object references, not copied into D1 rows or unbounded Worker responses.

## Operator API

Provider accounts, credentials, discovery, resource tests, catalogue state, routing policies, budget, quota, alerts, audit, and reconciliation are Operator-only. Each endpoint must have an explicit authorization test.

## Idempotency

Canonicalize and validate the request, then calculate its request hash. Check (client_id, Idempotency-Key) before selecting a provider, reserving funds/quota, or dispatching.

- Same key and same request hash: return the existing operation.
- Same key and different request hash: return IDEMPOTENCY_CONFLICT.
- Ambiguous provider acceptance: return or preserve the existing operation in reconciliation; do not create a new paid attempt automatically.

## Task aliases

A Task Alias identifies a reusable API capability, not a client project or workflow stage. It declares a service category, protocol, capabilities, and input/output contract.

## Correlation

project_ref is an opaque caller-provided correlation value only. It does not create a Smart-API project hierarchy or transfer business-workflow ownership to the gateway.
