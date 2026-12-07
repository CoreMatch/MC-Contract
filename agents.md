# Agents Guide

This document instructs AI agents on how to work within the **MC-Contract** repository. Every agent operating in this repository MUST read this file before starting any task.

## Repository Overview and Scope

MC-Contract is the single-source-of-truth **contract and documentation center** for the [CoreMatch](https://github.com/CoreMatch) HA (High-performance Authentication) system. Services live in **separate sibling repositories** and are built against the contracts defined here; this is the single place where those contracts are kept current.

## Documentation Directories

1. **No project maintains its own contracts or documentation.** Service repositories do not keep their own API specs or development documentation. If a service repository keeps a README at all, limit it to build-and-run entry points.
2. **All contracts are centralized in this repository.** The OpenAPI specs in `docs/api/openapi/` define the contract, and code must match the spec, not the other way around. Do NOT rely on code comments or in-repo READMEs as the authoritative API source.
3. **All documentation is centralized in the [Wiki](https://wiki.mcnb.dev/).** Deployment and operations documentation belongs there and must not be added to this repository. Exception: this repository's own `knowledge/` directory holds internal ADR-style memos about this project's design and operations.

## Mandatory Rules for All Agents

- **Owner approval**: Always ask the owner before modifying this file or before making breaking changes to shared interfaces.
- **Language**: All documentation must be written in **English**.
- **External standards** in `docs/references/` (CustomSkinAPI, authlib-injector/Yggdrasil) are **read-only**. Never modify files in this directory. Project knowledge bases live in each repository's own `knowledge/` directory — do not add project documentation to this repository.
- **Error codes**: Use stable `lower_snake_case` error codes. Register new codes in `docs/api/error-codes.md`.
- **Anti-Drift Check**: Before submitting changes that touch API routes, run:
  ```bash
  ./scripts/check-business-api-drift.sh
  ```

### Unified Response Format

All business APIs follow this schema:

```json
{
  "success": true,
  "message": "...",
  "data": { },
  "code": "error_code",
  "meta": { "request_id": "..." }
}
```

- `code` is the standard error field (`error` is a legacy alias), `request_id` is used for tracing, and new code must always read/write from `data` on success.

### Authentication Levels

| Level | Meaning | Credentials |
|---|---|---|
| 0 | None | No credentials required |
| 1 | User | OAuth2 user Bearer token |
| 2 | Ops | Manage Token (M-T) **or** OAuth2 service token |

When creating new endpoints, declare the required auth level and document it in the OpenAPI spec.
