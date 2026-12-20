# Arena RW private transport v1

> **Superseded · 2026-12-20.** The Arena desktop launch channel and its Arena binding flow are retired with [the lobby draft](RW-Arena-Lobby-Draft.md); MatchCore Arena Client v0.1.0 no longer bundles or launches the Rusted Warfare adapter. The bounded JSON framing and TLS rules below are inherited by [Gyllir socket transport v2](../Armorial-RW/Socket-Transport-v2.md); the desktop launch channel, `lobbies.read`, `connection.approve` and `game.status` messages are historical only.

Implementation contract for the optional Linux launch in the [lobby draft](RW-Arena-Lobby-Draft.md). It does not change stock game or Avalon backend packets.

## Framing and limits

Both control streams use a four-byte unsigned big-endian length and then exactly that many bytes of UTF-8 JSON. Accept only one object per frame, without duplicate or unknown properties, trailing data, or invalid UTF-8. Frames are limited to 4096 bytes, except a local `lobbies.result` frame, which is limited to 65536 bytes. Each frame has integer `v: 1` and string `type`. An unsupported version, oversized frame, read deadline, premature EOF, or out-of-order message is terminal; do not reread as stock traffic. Correlation values are the canonical unpadded base64url encoding of 32 random bytes.

## Game connection

The enhanced adapter requires TLS 1.2 or newer, checks the certificate and DNS name against its selected destination, and sends the first application frame only after a completed handshake. No plaintext retry. Cascade distinguishes TLS from ordinary RW preregistration before reading a game frame and preserves the entire stock prefix. Verify certificate acceptance with the installed JVM on staging before shipping; temporary CA fixtures are loopback tests only.

| Sender | `type` | Other required fields |
| --- | --- | --- |
| Adapter | `hello` | `lobby_id`, selected destination `host` and `port`; optional `previous_attempt_id` on an authenticated transfer only |
| Cascade | `challenge` | `attempt_id`, `challenge`, `expires_at` (UTC RFC 3339); `challenge` is valid for this socket only |
| Cascade | `ready` | `attempt_id`, `transfer_ports` (unique integer ports on the same DNS name, at most 64) |
| Cascade | `error` | `code` (stable `rw_*` code); then close |

Handshake and initial `hello` have a five-second combined budget. `hello` is not proof of destination: Cascade compares it with its configured public hostname, effective listener port, lobby and route. Cascade registers the challenge before sending it. The adapter forwards it only through its authenticated local channel. Cascade waits for a successful one-time consume before sending `ready`; allow at most 30 seconds from registration. After `ready`, stop reading or writing control frames and use unmodified RW game frames on the same TLS socket. Preserve buffered bytes at the transition, and do not dial Avalon before approval. Use the stock kick/disconnect surface for failures after `ready`; report first-use consent from the user-scoped Arena status API, not from game chat.

For a transfer, the adapter accepts the stock reconnect instruction only from the current verified TLS socket and only for the same DNS name plus a port advertised in `ready`. Arena independently checks the configured deployment's private port allow-list and the previous consumed attempt's subject, launch, and original lobby. A fresh `hello` carries `previous_attempt_id`; Cascade registers it for the new exact socket, whose port must match the selected ingress. Register and approve must agree on that correlation. Existing reconnect selectors and admission rules still apply. Plain LAN or Direct Join never enters this flow.

## Desktop launch channel

Arena binds IPv4 loopback on a kernel-assigned port and passes a single length-prefixed `bootstrap` frame over child stdin containing `port`, `launch_id`, and a one-use random `secret`. Never put the secret or an Arena credential into process arguments, the environment, or diagnostics. The child connects only to `127.0.0.1`, presents `launch.authenticate` with `launch_id` and `secret`, and receives `launch.ready` only after the desktop checks the launch and pinned session. The adapter must install and verify its native hooks before presenting authentication. Allow one accepted peer and a five-second bootstrap budget. Keep the authenticated socket for the lifetime of the approved launch. Use constant-time secret comparison and close on process exit, logout or account switch. Scope requests to the same launch; provide no generic proxy or shell operations.

Subsequent calls have a unique `request_id`; responses echo it and contain either the listed success fields or an `error` field with a stable code. Do not log correlation values other than the HTTP envelope's `meta.request_id`.

| Request `type` | Required request fields | Response `type` and fields |
| --- | --- | --- |
| `lobbies.read` | `request_id` | `lobbies.result`: `data` matching the [public directory](../../api/openapi/matchcorearena-business.yaml) |
| `connection.approve` | `request_id`, `attempt_id`, `challenge`, `lobby_id`, `host`, `port`; `previous_attempt_id` for a transfer | `connection.result`: no additional success fields |
| `game.status` | `request_id`, `state` (`connected`, `disconnected`, `failed`); `attempt_id` when known | `game.status.result`: no additional success fields |

Use 5 seconds as the total directory refresh budget. On disconnect of an approved but not admitted attempt, Arena may look up its own consent status using the known attempt and launch IDs; the adapter never sends the user's identity or a binding approval. A confirmed consent can trigger one desktop-to-adapter `connection.retry` message with `attempt_id`, `lobby_id`, `host`, and `port` after a fresh eligible snapshot. It refers to the original game selection; it is not a free-form address action, and the retry obtains a new challenge.
