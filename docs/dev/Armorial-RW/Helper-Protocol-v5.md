# Avalon Helper protocol v5

**Contract revision · 2026-12-20 · Avalon and Avalon-Helper upgraded together.** This revision implements the waiting-room system host presentation defined by [game session extensions v1](Game-Session-Extensions-v1.md#waiting-room-system-host-capability). The wire protocol is strictly versioned: Avalon speaks `v: 5` and a v4 Helper is rejected at handshake rather than run in compatibility mode. The authoritative encoding lives in `rw/Avalon/internal/game/external/protocol.go` and the Helper implementation in `rw/Avalon-Helper`.

## Differences from v4

| Area | v4 | v5 |
| --- | --- | --- |
| Envelope `v` | `4` | `5`. Every request, response, packet, event and fatal frame carries `5`; any other version fails the handshake or message decode. |
| `hello` | No capabilities | Request carries `capabilities`; response carries `capabilities`. Avalon advertises `waiting_room_host_v1` and requires the Helper to advertise it before a designated waiting room becomes ready. |
| `room.create` | `room`, `maxPlayer` | Optional `generation` records the owning room generation. A different room or generation discards old roster presentation metadata; repeating the same identity stays idempotent. |
| `room.waitingHost` | Not present | New operation. `role` is `waiting_room_host` (requires `generation` and `label`) or `ordinary` (clears presentation). A generation that does not match the last `room.create` is rejected with `ok: false`. The response carries `native_row`. |
| `waiting.host` event | Not present | New Helper event with payload `{role, generation, label, native_row}`. It reports the current synthetic roster presentation, including when `room.start` or a room change clears it. |
| Waiting-room roster | Human `HOST` markers and `SERVER_INFO` panel followed human admin flags | Human `HOST` indicators are cleared in the waiting room and one presentation-only system host record is appended after the real slot range. `SERVER_INFO` host panel grant stays independent. |
| Waiting-room actions | Match start and team controls available to admins | `room.start`, team operations and requests naming the synthetic index are rejected while the system host capability is active. |

## `waiting_room_host_v1` handshake

Go -> Helper:

```json
{"v":5,"id":1,"gen":1,"op":"hello","capabilities":["waiting_room_host_v1"]}
```

Helper -> Go:

```json
{"v":5,"type":"response","gen":1,"id":1,"ok":true,"rooms":1,"capabilities":["waiting_room_host_v1"]}
```

The designated waiting room binds one system actor to each active room generation before admitting humans. Avalon applies the presentation with `room.waitingHost` after `room.create` (and again after a Helper generation restart). If the Helper lacks the capability, the generation mismatches, or the Helper is otherwise unavailable, Avalon marks the waiting room unready instead of admitting players to a broken lobby. Non-waiting rooms omit `room.waitingHost` or send `role: "ordinary"`.

```json
{"v":5,"id":2,"gen":1,"op":"room.waitingHost","room":"r1","role":"waiting_room_host","generation":"r1:2026-12-20T08:00:00Z","label":"System host"}
```

The response reports whether the native `TEAM_LIST` row exists:

```json
{"v":5,"type":"response","gen":1,"id":2,"ok":true,"native_row":true}
```

The Helper later emits state changes as they occur:

```json
{"v":5,"type":"event","gen":1,"event":"waiting.host","data":{"role":"waiting_room_host","generation":"r1:2026-12-20T08:00:00Z","label":"System host","native_row":true}}
```

## Presentation rules

- The role is separate from human administrator flags. The server controls the localized label (escaped for the native roster); deployment configuration may override it. Ordinary players cannot obtain the host marker by joining first, holding operator flags or sharing the label; the label is reserved against roster impersonation.
- Waiting-state `TEAM_LIST` (115) preserves the recipient slot, real player indices, compression, versioned fields and trailing room settings. The synthetic record is appended after the real slot range, uses the native host marker and a valid ping representation, keeps a stable index across ordinary joins and departures, and never creates an engine player or sends a become-server packet.
- The native serialized ceiling is 100 slots. Where the range reaches that ceiling the Helper reuses an empty display position when available; at saturation it omits the extra row for stock peers and reports `native_row: false` so capable clients can show a separate system row. It never sends 101 slots, remaps a human or reduces admission capacity.
- On room change or reconnect the Helper discards the old roster/presentation metadata and clears the synthetic record before the next target roster. The synthetic record never enters a match, replay or save.
- Requests that name the synthetic index, move, kick, reconnect as, command or replace the actor are denied. Human targets resolve from current server-side identities and stale indices are rejected. Match start and team manipulation are disabled in the waiting room.

## Compatibility and rollback

v5 is intentionally not backward compatible with v4. Upgrade Avalon and Avalon-Helper as one compatible set. Before reverting either side, withdraw affected waiting-room capability/readiness and drain or fail active handoffs; never mix a v4 Helper with a v5 Avalon while the waiting room carries players. Existing protocol v2-ext operations keep their names and payloads.
