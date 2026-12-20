# Gyllir socket transport v3

**Contract revision · 2026-12-20 · Gyllir 0.8.2 service operations, Cascade entry, standalone Avalon entry and RW-Mod-Injector client stages implemented; real-target acceptance pending.** This revision extends [socket transport v2](Socket-Transport-v2.md) for the [online lobby follow-up](Online-Lobbies-and-Invitations.md#enhanced-exact-destination-transport). It selects one exact public destination (a waiting lobby, a player room, a delegated room or an authorized transfer) through Gyllir instead of only a stable lobby ID. Existing v2 connections remain unchanged. A v3 session never falls back to v2, Normal or Original. Gyllir `1a888d7`, `253a25d` and `f732928` (0.8.2) implement `register`, `consume` and `join` with the exact registration result, directory `public_entry_id` and stable lobby generation rebinding; Cascade `f778458`, `ea74010` and `872bcda` implements the designated entry stages and downstream-lobby generation; standalone Avalon `948668e` and `b77ffbe` validates the registration result and follows lobby generation; RW-Mod-Injector `9d7e1ba` implements the v3 client. Real-target acceptance remains pending.

## Framing and versions

Use the same bounded TLS transport and JSON framing as [Arena transport v1](../Cascade/RW-Arena-Transport-v1.md). Every frame in a v3 connection carries `v: 3`; sending another version ends the attempt. The public entry advertises revision `3` per eligible directory route and rejects unsupported revisions before dialing.

## Stages

| Stage | Binding |
| --- | --- |
| `hello` | `v`, actual public `host` and `port`, stable `public_entry_id`, and exactly one initial `selection` or authorized `transfer_reference`. A transfer also carries `previous_attempt_id`. No lobby-only selector is accepted as a v3 authorization. |
| `challenge` | The entry registers a fresh attempt and challenge digest with its configured Gyllir through `POST /v1/session/destinations/register`. The request binds the verifier principal, listener, entry, route revision, destination, build, mode and selection or transfer reference. Registration failure ends the attempt before any challenge is written. |
| Approval | The injector approves through `POST /v1/session/destinations/join` with its launch credential, launch ID, attempt ID, challenge, entry and endpoint. It sends the launch credential only to its pinned Gyllir API. No game server receives the bearer. |
| `ready` | The entry consumes once through `POST /v1/session/destinations/consume` with its scoped verifier credential. Pending is never success. The ready frame returns the matching `attempt_id` and the permitted `transfer_ports`, then the socket returns to the native game protocol. |
| Reconnect / transfer | A new socket repeats the full proof. Enhanced transfer accepts packet 178 only from the current session to an allowed public listener of the same entry, validates the server-side transfer ticket and the previous consumed attempt, and requires continuity of launch and profile. |

`POST /v1/session/destinations/register` returns the claimed `destination_id`, `generation`, `public_entry_id`, published `host` and `port`, `mode`, `build` and `transport_revision` together with the unchanged `expires_at`. The entry verifies that result against its live destination before writing the challenge.

### Frame shapes

Every frame is a single UTF-8 JSON object with no unknown or duplicate fields. Exactly one of the two hello authorization forms is present:

```json
{"v":3,"type":"hello","host":"lobby.example","port":5123,"public_entry_id":"main","selection":"<opaque>"}
{"v":3,"type":"hello","host":"lobby.example","port":5123,"public_entry_id":"main","transfer_reference":"<opaque>","previous_attempt_id":"<opaque>"}
{"v":3,"type":"challenge","attempt_id":"<opaque>","challenge":"<opaque>","expires_at":"2026-12-20T08:00:30Z"}
{"v":3,"type":"ready","attempt_id":"<opaque>","transfer_ports":[5124]}
{"v":3,"type":"error","code":"rw_selection_invalid"}
```

`expires_at` is the unchanged registration deadline and is at most 30 seconds after the challenge. Every write operation sends an explicit caller-generated `request_id` idempotency key; a lost reply is retried with the same key and payload. Approval mirrors the exact authorization form and `public_entry_id` from the hello. The injector learns `public_entry_id` from the `DirectoryRow` or `DirectorySelectResult` of its Gyllir browse/select/resolve response; it never guesses or infers it. A response without that field is treated as an incompatible v3 source and the client does not start a v3 attempt. Gyllir 0.8.2 emits `public_entry_id` on every directory row and select/resolve result and the published OpenAPI response schemas require it.

### Normal selection reference

Normal mode keeps native TCP. Its single-use selection is carried in the native preregistration query as `~sel~<selection>`, optionally after the `~ext~` capability prefix from [game session extensions v1](Game-Session-Extensions-v1.md). The authorized entry consumes it through `POST /v1/selections/bind` with its `rw_selection_bind` scope, the actual listener host and port, mode `normal`, a fresh correlation ID and an explicit `request_id`. It strips both the selection reference and capability prefix before writing the trusted backend query. A missing, malformed, expired, wrong-listener or already-used reference ends the connection without stock fallback; the entry never turns a failed selection into a plain room code.

## Error behavior

Version, entry, listener, selection, transfer, generation, mode or build mismatches close the connection without fallback. Expired or replayed references return `rw_attempt_expired` or `rw_attempt_conflict`; unknown, foreign or retired destinations share `rw_selection_invalid`. Gyllir dependency failures return `rw_dependency_unavailable` and never downgrade admission. The entry keeps buffered native bytes only within its bounded admission deadline.
