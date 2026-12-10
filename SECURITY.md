# Smart-API V1 | Security Model

## Endpoint classes

Every HTTP endpoint must be classified and tested as one of:

- PUBLIC: only deliberately public, non-sensitive functions such as minimal health.
- CLIENT: operations and usage belonging to the authenticated client.
- OPERATOR: provider administration, credentials, discovery, routing policies, global configuration, audit, and reconciliation.

A route is not protected merely because it is hidden in the dashboard. Authorization is enforced in the Worker for every request. The Worker must enforce a bounded request-body size before parsing and must reject oversized input consistently.

## Client identity and isolation

- Each client receives an independent API key.
- Store a one-way key hash and a non-secret prefix. Never store the original key.
- The key pepper is held in the secret service and selected through a recorded pepper version. Rotation must support overlap and revocation without exposing key material.
- Derive client_id exclusively from successful authentication. Never trust a client_id supplied in request JSON.
- Every operation, result, usage, reservation, and callback query is scoped to the authenticated client.
- Knowing an operation ID is not authorization.
- Cross-client access tests must prove both allowed and denied cases.

## Operator access

Operator credentials and sessions are separate from client API keys. Protect every operator endpoint with server-side role enforcement and a trusted administrative identity provider. Test denial for unauthenticated clients and ordinary client keys.

## Secret handling

- Never return a stored API key or encryption key.
- Never log request authorization headers, raw provider credentials, encrypted credential payloads, or sensitive request bodies.
- Keep cryptographic keys in the secret service, not D1 or source control.
- Use authenticated encryption with a unique nonce and associated data bound to the credential identity.
- Store algorithm and key version metadata and test rotation/re-encryption before retiring a key.
- Redact sensitive values from errors, analytics, exports, and dashboard output.

## Resource and network safety

Any generic REST connector must enforce HTTPS, allowed hosts/ports/methods, DNS and resolved-address checks, redirect revalidation, private/loopback/link-local/metadata-address blocking, request/response size limits, and strict timeouts. Do not forward authorization headers or cookies across hosts.

Callback URLs are registered and verified by an Operator. Do not accept arbitrary callback URLs on every execution request. A callback must be associated with the same client as the operation.

## Execution and cost safety

- Validate protocol and capability compatibility before dispatch.
- Check idempotency before choosing a route or making a reservation.
- Reserve budget/quota atomically before dispatch and settle or release it exactly once.
- Bound attempts, time, and response size.
- Never retry blindly after ambiguous provider acceptance.
- Never silently replace an explicitly selected Manual provider/resource.
- Record sensitive administrative changes as safe audit metadata without secret values.
