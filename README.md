# Smart-API V1

**Smart-API** is a personal, non-commercial project exploring a provider-neutral API execution gateway for AI applications.

This repository, **Smart-Api-Public**, is a deliberately curated public review snapshot. It is separate from the private canonical development repository and contains only selected project specifications, API contracts, the D1-compatible foundation schema, and local validation code.

## What is included

- Product scope and boundaries.
- High-level architecture and execution responsibilities.
- Public request/response contract and JSON Schema definitions.
- Data model and D1-compatible SQL foundation schema.
- Security and Cloudflare integration requirements.
- A local validation suite and a small GitHub Actions workflow.

## Honest implementation status

**Foundation validated; not production-ready.**

The public snapshot documents the intended design and includes the current schema and contract-validation foundation. It does **not** contain a deployable Cloudflare Worker runtime, production provider adapters, an operational dashboard, or live environment configuration. No live deployment or successful provider execution is claimed.

The calling application remains responsible for its own research, business decisions, workflow, content, approvals, and publishing. Smart-API is limited to provider/resource discovery and management, API execution, routing policy, usage/quota/cost visibility, and operation records as these capabilities are implemented.

## Validate locally

Requirements: Python 3.10+.

```bash
python -m pip install -r requirements-dev.txt
python tests/validate_foundation.py
```

The GitHub Actions workflow runs the same foundation validation on pushes and pull requests to `main`.

These checks validate the included schemas and local foundation only. They do not prove that a Worker is deployed, Cloudflare resources are configured, credentials work, or a provider request succeeds.

## Repository boundaries

- **Smart-Api-Public**: curated public reference for review.
- **Smart-API V1**: project identity used in the documentation.
- The private development source remains separate and is not modified by publishing this snapshot.

No secrets, provider credentials, account identifiers, environment exports, or private deployment settings are included intentionally.

## License

No open-source license has been declared in this repository. Public visibility permits inspection of the published files; it does not grant permission to reuse, redistribute, or create derivative works.
