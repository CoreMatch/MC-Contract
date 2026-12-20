# Game session extensions v1

**Contract revision · 2026-12-20 · proposed, implementation pending.** This document fixes the two negotiated capabilities required by the [online lobby follow-up](Online-Lobbies-and-Invitations.md): the waiting-room system host presentation and invitation display. Both are optional negotiated extensions of the native Rusted Warfare build 176 protocol. Unaware peers never receive extension bytes.

## Waiting-room system host capability

The designated lobby and room identity binds one system actor to each default waiting-room generation. The lobby shell supplies the role, generation and localized actor label to its resident Helper through a negotiated trusted Helper capability:

| Field | Meaning |
| --- | --- |
| `role` | `waiting_room_host` for the designated waiting room; omitted or `ordinary` elsewhere. |
| `generation` | Opaque generation chosen by the owning Avalon. A Helper emits the synthetic roster presentation only when its local generation matches. |
| `label` | Server-controlled localized display label, already escaped for the native roster. |
| `native_row` | Whether the Helper appended the native host marker row in the current `TEAM_LIST`. |

The capability is negotiated at Helper handshake as `waiting_room_host_v1`. The Helper exposes the role separately from human administrator flags. It preserves recipient slot, real player indices, compression, versioned fields and trailing room settings in waiting-state `TEAM_LIST` (115). Human `HOST` indicators are cleared in the waiting room. The presentation-only record is appended after the real slot range even when all slots are occupied, uses the native host marker and a valid ping representation, keeps a stable index across ordinary joins and departures, and never creates an engine player or sends a become-server packet. At the build 176 ceiling of 100 serialized slots the Helper reuses an empty display position when available; otherwise it omits the extra row for stock peers and reports `native_row: false`. The separate `SERVER_INFO` (106) host-panel grant remains independent. Requests naming the synthetic index are denied.

## Invitation display capability

The game client negotiates `session_invitation_state_v1` during preregistration independently of any route selector. The proxy strips the extension before handing a packet to an unaware peer. Support is never inferred from build number, username or verification mode.

A state message is a single strictly decoded object of at most 1 KiB with the following fields:

| Field | Meaning |
| --- | --- |
| `v` | Revision `1`. |
| `nonce` | Fresh correlation value for the live socket. State from an old socket is rejected even when the room matches. |
| `destination` | Opaque public destination identity and exact instance generation established at admission. Never a backend code or address. |
| `revision` | Monotonically increasing per connection. Duplicates and older updates are ignored. A clear supersedes all earlier assignments. |
| `state` | `active` with `code` (canonical `^[A-Z][0-9]{4}$`) and positive bounded `lease_ms`; or `cleared`. |
| `system_host` | Optional object: `waiting_room` boolean, `native_row` boolean, and `label` for the saturation row. Presentation only. |

The client applies a local monotonic deadline, never displays past the known authority expiry, clears state before changing rooms and on expiry, withdrawal, disconnect, failed handoff or exit, and restores only from fresh current state. It never uses the metadata for a proof, automatic navigation, permission or command. Normal TCP provides no cryptographic assurance about the peer. Modified clients append one localized invitation line to the native upper-right `infoDiv`; unknown or stock clients receive the same active code privately once per assignment through the existing private message path, with renewals deduplicated and genuine replacements notified again.

## Service operations

The matching Gyllir HTTP operations are defined in [the published OpenAPI contract](../../api/openapi/armorial-rw-business.yaml): `POST /v1/publishers/register`, `POST /v1/publishers/upsert`, `POST /v1/publishers/withdraw`, `GET /v1/directory/browse`, `POST /v1/directory/select`, `POST /v1/invitations/resolve`, `POST /v1/selections/bind`, `POST /v1/session/destinations/register`, `POST /v1/session/destinations/consume` and `POST /v1/session/destinations/join`. Gyllir 0.8.0 implements these handlers and their `x-planned` markers are removed. Cascade, Avalon and RW-Mod-Injector socket/client integration remains pending.
