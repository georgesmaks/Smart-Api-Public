# Smart-API V1

Smart-API is a personal project for a provider-neutral API gateway for AI applications. It is designed to give calling applications one interface for managing providers and resources, routing API requests, and tracking execution.

## Project scope

Smart-API handles:
- Provider accounts and credential references.
- Model and API-service catalogues.
- Resource discovery and compatibility checks.
- Manual and policy-based request routing.
- Operation tracking, idempotency, usage, quota, and cost records.

The calling application remains responsible for research, business logic, content, workflow decisions, approvals, and publishing.

## Repository contents

- `PRODUCT.md`: product scope and responsibilities.
- `ARCHITECTURE.md`: system components and execution flow.
- `API_CONTRACT.md`: request, response, and operation endpoints.
- `contracts/`: JSON Schemas for API resources and operations.
- `database/schema.sql`: D1 database schema.
- `SECURITY.md`: authentication, authorization, and secret-handling requirements.
- `CLOUDFLARE.md`: Cloudflare service design and deployment checks.
- `tests/`: local validation of the schema and API contracts.

## Current status

The project currently contains its product and architecture specifications, API contracts, database schema, and foundation validation. The deployable Worker, provider integrations, and operational dashboard are not yet complete. This repository does not claim to provide a live API service.

## Validate locally

Python 3.10 or newer is required.

```bash
python -m pip install -r requirements-dev.txt
python tests/validate_foundation.py
```

GitHub Actions runs the same validation on pushes and pull requests to `main`.

## License

No open-source license has been added. The repository is public for viewing; reuse and redistribution are not granted.
