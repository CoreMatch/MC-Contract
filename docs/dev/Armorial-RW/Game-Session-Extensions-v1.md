# Game session extensions v1

**Contract revision · 2026-12-20 · invitation display implemented in Cascade and RW-Mod-Injector; waiting-room system host and Helper capability pending.** This document fixes the two negotiated capabilities required by the [online lobby follow-up](Online-Lobbies-and-Invitations.md): the waiting-room system host presentation and invitation display. Both are optional negotiated extensions of the native Rusted Warfare build 176 protocol. Unaware peers never receive extension bytes.

## Extension packet type

The invitation state extension uses packet type `3998` (`PACKET_SESSION_INVITATION_STATE`), direction server to client only. Its body is exactly one UTF-8 JSON object of 1 through 1024 bytes without a BOM, trailing data or non-JSON prefix; the native four-byte frame already carries the length.

Packet type selection was checked against the build 176 packet inventory in `rw/Avalon/internal/io/packettype/packettype.go` and `rw/Avalon-Helper/Server-Core/src/main/java/io/github/corematch/avalonhelper/io/packet/type/PacketType.kt`. Build 176 uses `0`, `4`, `10`, `20`, `30`, `31`, `35`, `106`, `108`–`113`, `115`, `117`, `118`, `120`, `122`, `140`, `141`, `150`–`152`, `160`, `161`, `163`, `170`, `172`–`176` and `178`, plus the custom debug/extension ranges `2000`, `2001`, `3000`, `3001`, `3010` and `3999`. Type `3998` is free in build 176 immediately below `STATUS_RESULT` (`3999`) and above every native range. Re-check this inventory whenever the supported build changes. The capability name remains the compatibility gate; a peer never relies on the numeric value alone.

## Capability negotiation and stripping

A modified client advertises the capability in the native preregistration packet (type 160) query field, independently of any route selector. The query may begin with the reserved prefix `~ext~` followed by one or more comma-separated capability tokens. When a route selector follows, it is separated by one ASCII space:

```
~ext~session_invitation_state_v1
~ext~session_invitation_state_v1 ~hosted~<key>
```

The entry parses and removes the `~ext~...` segment before interpreting the remainder as the route selector or forwarding a trusted backend query. Unknown tokens are ignored and never treated as a route. A stock client never sends the prefix and an entry never invents it on the server-to-server side.

The entry emits packet type `3998` only to a connection that negotiated `session_invitation_state_v1`. It drops any inbound type `3998` from the client, never forwards the extension to a backend or to an unaware peer, and strips any backend extension bytes from an unaware peer. Support is never inferred from build number, username, verification mode or the presence of a route selector.

## Invitation state message

The body is a single strictly decoded object with no unknown or duplicate fields:

```json
{"v":1,"nonce":"<opaque>","destination":"<opaque>","generation":"<opaque>","revision":1,"state":"active","code":"A1234","lease_ms":30000,"system_host":{"waiting_room":true,"native_row":true}}
{"v":1,"nonce":"<opaque>","destination":"<opaque>","generation":"<opaque>","revision":2,"state":"cleared"}
```

| Field | Rule |
| --- | --- |
| `v` | Integer revision `1`. Any other value is rejected and clears unsafe state. |
| `nonce` | Opaque printable correlation value of 22 through 128 ASCII characters, fresh for the live socket. State with a different nonce or from an old socket is rejected even when the room matches. |
| `destination` | Opaque public destination identity matching `^[A-Z2-7]{26}$`. Never a backend code, address or internal identifier. |
| `generation` | Exact instance generation of 1 through 128 printable characters established at admission. |
| `revision` | Integer of at least 1, monotonically increasing for this connection. Duplicates and older updates are ignored. A clear supersedes all earlier assignments. |
| `state` | `active` or `cleared`. |
| `code` | Required only for `active`: canonical `^[A-Z][0-9]{4}$`. Forbidden for `cleared`. |
| `lease_ms` | Required only for `active`: integer from 1 through 600000. Forbidden for `cleared`. The client applies a local monotonic deadline no later than receipt plus this value and never displays past the authority expiry. |
| `system_host` | Optional object, forbidden for `cleared` when unknown, with boolean `waiting_room` and `native_row`, plus `label` (1 through 64 printable UTF-16 units) required when `waiting_room` is true and `native_row` is false. It is presentation only. |

The entry sends an initial snapshot after admission, the assignment when activation completes, renewals before expiry and an immediate clear on withdrawal. It omits `system_host` when it has no Helper report. The client clears state before changing rooms and on expiry, withdrawal, disconnect, failed handoff or exit, and restores only from fresh current state. It never uses the metadata for a proof, automatic navigation, permission or command. Normal TCP provides no cryptographic assurance about the peer. Modified clients append one localized invitation line to the native upper-right `infoDiv`; unknown or stock clients receive the same active code privately once per assignment through the existing private message path, with renewals deduplicated and genuine replacements notified again.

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

The matching Gyllir HTTP operations are defined in [the published OpenAPI contract](../../api/openapi/armorial-rw-business.yaml): `POST /v1/publishers/register`, `POST /v1/publishers/upsert`, `POST /v1/publishers/withdraw`, `GET /v1/directory/browse`, `POST /v1/directory/select`, `POST /v1/invitations/resolve`, `POST /v1/selections/bind`, `POST /v1/session/destinations/register`, `POST /v1/session/destinations/consume` and `POST /v1/session/destinations/join`. Gyllir 0.8.2 implements these handlers and their `x-planned` markers are removed. Cascade `f778458` and `ea74010` implement the entry-side capability negotiation, packet type `3998` delivery, stripping and stock private-message behavior; standalone Avalon `948668e` implements the v3 entry; RW-Mod-Injector `9d7e1ba` implements the client parser, local deadline, cleanup and native upper-right `infoDiv` line. The waiting-room system host presentation remains pending.
