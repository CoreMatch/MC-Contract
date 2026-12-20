# Cascade Backend Contract

This directory holds the **authoritative** contract between the
[Cascade](https://github.com/CoreMatch/Cascade) edge proxy and an
independently developed Rusted Warfare backend.

## Files

- [`Cascade-Backend-v1.md`](./Cascade-Backend-v1.md): the contract document,
  currently at **v1.10.0**, including on-demand room management.
  See the changelog for earlier revisions. Migrated from `CoreMatch/Cascade@f94f511` on 2026-11-04
  and revised here as the authoritative copy; the copy left in the Cascade
  repository is historical.
- [`../../api/openapi/cascade-backend-v1.yaml`](../../api/openapi/cascade-backend-v1.yaml):
  OpenAPI 3.1 definition of the backend `/v1` control plane (`info.version`
  tracks the contract version, currently `1.10.0`).

- [Cascade Publication Adapter](../../api/openapi/cascade-publication-v1.yaml)
  defines the authorized stock-client lookup and lobby integration. Cascade
  keeps the short-code and lobby endpoints separate so that a stale lobby
  entry cannot bypass a switch to code-only access.

## Online lobby specification

[Online RW lobbies, profile startup and Gyllir invitations](../Armorial-RW/Online-Lobbies-and-Invitations.md) defines the follow-up to the Avalon lobby split, including the system host, issuer registration, private joins, stock behavior and acceptance matrix.

## Design draft

[Avalon lobby and Cascade transfers](Avalon-Lobby-and-Cascade-Transfers.md)
defines the prerequisite split between lobby interactions, authentication,
directory ownership, plugin requests and confirmed transfer outcomes.

[Gyllir authentication and discovery](../Armorial-RW/Specification-Draft.md)
proposes a launcher-independent successor to the Arena integration (status
note 2026-12-20: SamuelClient is the released desktop provider). It covers
same-issuer verification, the stock compatibility boundary and the planned
[Gyllir directory and invitations](../Armorial-RW/Specification-Draft.md#gyllir-directory-and-invitations).

[RW desktop launch and lobby discovery](RW-Arena-Lobby-Draft.md) covers the
retired Linux Arena launch flow, native lobby list and same-port Cascade
sign-in. It is superseded as of 2026-12-20 and carries the retirement schedule
for the legacy Arena RW routes; the draft includes offline compatibility
fixtures and proposed interfaces.

[Relay-style player rooms specification](Cascade-Relay-Rooms-Spec.md)
defines the approved stock-client flow, scope and delivery checkpoints.

[Hosted room plugins and competition control](Cascade-Avalon-Plugin-Spec.md)
records the second-phase research and approved first-release policy.

[Rusted Warfare hosted rooms, controls and plugins](Cascade-Avalon-Hosted-Rooms-Draft.md)
follows player-created and competition rooms from allocation to lobby return.
See the [host policy](Cascade-Avalon-Hosted-Rooms-Draft.md#host-policy),
[plugin interfaces](Cascade-Avalon-Hosted-Rooms-Draft.md#plugin-interfaces)
and [SDK examples](Cascade-Avalon-Hosted-Rooms-Draft.md#write-and-test-one-plugin).
Active contracts remain unchanged.

## Counterpart implementations

- Proxy side: `CoreMatch/Cascade` (edge proxy; client ingress, HRPAuth
  identity, route selection, byte forwarding).
- Backend side: `CoreMatch/Avalon`, `internal/net/gateway`
  (mTLS + `CASC` preamble + JWT session gating + `/v1` control plane).

## Anti-drift status

Since 2026-11-08 `scripts/check-business-api-drift.sh` covers this contract.
It extracts the Go 1.22 `net/http` ServeMux patterns
(`mux.HandleFunc("GET /v1/health", ...)`) from
`internal/net/gateway/control.go` of the Avalon checkout (resolved via
`AVALON_REPO_DIR`, a sibling directory, or `~/Desktop/HA/Avalon`), strips the
`/v1` prefix, and compares METHOD+path against this file in both directions.
Field-level conformance for the `/v1` schemas (`RoomSummary`,
`RoomModManifest`, `RoomModEntry`) is additionally enforced by
`scripts/check-business-api-fields.sh` against the Avalon Go structs. This is
complemented by Avalon's own contract tests (`internal/net/gateway`) and the
Cascade-side contract test (`internal/backend/contract_test.go`, which parses
the OpenAPI file).
