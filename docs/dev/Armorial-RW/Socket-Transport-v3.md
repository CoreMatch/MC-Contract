# Gyllir socket transport v3

**Contract revision · 2026-12-20 · Gyllir service operations implemented; entry and client integration pending.** This revision extends [socket transport v2](Socket-Transport-v2.md) for the [online lobby follow-up](Online-Lobbies-and-Invitations.md#enhanced-exact-destination-transport). It selects one exact public destination (a waiting lobby, a player room, a delegated room or an authorized transfer) through Gyllir instead of only a stable lobby ID. Existing v2 connections remain unchanged. A v3 session never falls back to v2, Normal or Original. Gyllir 0.8.0 implements `register`, `consume` and `join`; the Cascade/Avalon entry and RW-Mod-Injector client stages remain pending.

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

## Error behavior

Version, entry, listener, selection, transfer, generation, mode or build mismatches close the connection without fallback. Expired or replayed references return `rw_attempt_expired` or `rw_attempt_conflict`; unknown, foreign or retired destinations share `rw_selection_invalid`. Gyllir dependency failures return `rw_dependency_unavailable` and never downgrade admission. The entry keeps buffered native bytes only within its bounded admission deadline.
