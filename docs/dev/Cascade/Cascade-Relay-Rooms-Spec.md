# Relay-style player rooms

**Status** — Proposed. The owner decisions below are pending. This specification describes the intended behavior for Cascade, Avalon and Avalon Helper. The [hosted rooms design](Cascade-Avalon-Hosted-Rooms-Draft.md) supplies the detailed lifecycle and plugin design. The [current backend contract](Cascade-Backend-v1.md) governs traffic until any new service interfaces are approved.

## Player experience

Use the stock Rusted Warfare client throughout. The lobby at `www.lan:5123` already offers a native text prompt after sign-in. Extend that prompt with the Relay convention of typing `new` to create or entering an invitation code to join. The local interaction reference is Avalon's `internal/net/netconnectprotocol/realize/gameversionrelay.go::idCustom` and its existing Relay prompts. Command aliases, custom codes, modded variants and official server-list publication require separate scope confirmation.

| Situation | What the player sees or does |
| --- | --- |
| Enter the lobby | Complete the existing sign-in flow. Display the available actions in the first room prompt, even when there are zero public rooms. |
| Create | When capacity is available, show `new  Create a room`. The recommended next prompt offers public and code-only visibility, with `0` to return to the chooser. Create the room only after the applicable choices are complete. |
| Browse or join | Enter the code directly or use `list` when there are more public rooms. A public entry shows the room code, title and occupancy. A code-only room can be joined by invitation and stays out of the public list. Provide an explicit action to stay in the lobby and a way to reopen the chooser. |
| Enter the battleroom | After the creator is seated, show the invitation code privately. The creator receives the stock remote host panel. Other players see the stock battleroom and use the controls permitted for their role. |
| Set up and start | The host picks a map, changes game options, adds or removes AI, moves players or teams and starts from the stock panel. Confirm changes against the engine and refresh the battleroom. Report a rejected operation privately. Apply stock start rules in rooms without additional policy. |
| Lose a room or a slot | Explain when all compatible slots are occupied and keep joining available. For a bad code, show a retry prompt. For a failed handoff, return the player to the chooser when possible and provide the normal lobby address if reconnect is needed. |
| Finish | Under the recommended one-match lifecycle, expire the invitation, return connected players to the lobby and reset the instance before another room can claim it. |

Reserve prompt actions so they cannot collide with room codes. Match action names case-insensitively and trim surrounding whitespace. Localize the instructions in English and Chinese. Keep one active native prompt per connection. Bind each reply to its prompt ID and stage so that replayed replies cannot create another room or be interpreted as login information.

## Allocation and game control

1. Cascade derives available creation actions from healthy backends with compatible capabilities and free capacity. If no backend supports player creation, omit `new`. If capable backends are temporarily full, explain that state and keep public browsing and code joining available.
2. Create through an atomic reservation with a finite lifetime. Bind it to the verified creator, a creation request ID and a fresh room generation. Resolve an uncertain reservation outcome before selecting another backend. A repeated prompt reply or a retry cannot reserve a second slot.
3. Reconnect through Cascade using an exact, authorized handoff. Confirm the creator's seat before activating the room and issuing its invitation. Associate each invitation with the room generation so that a code or jump for a previous room cannot enter a reused slot.
4. Avalon owns membership, the current host grant and the sequence of game operations. Avalon Helper owns the simulation and confirms the effective state. Serialize changes to permissions, seats, settings and Start. Reject delayed actions carrying a revoked grant or an obsolete revision.
5. Under the recommended transfer policy, the earliest remaining eligible human player becomes host when the holder loses eligibility. Eligibility requires a confirmed human playing seat and an active verified identity. Apply the transfer to the same battleroom state without restarting the game. A returning player rejoins the eligibility order when seated again.
6. Reconcile expired reservations, interrupted starts, and uncertain resets before advertising affected capacity. Capture any terminal result before reset. Pending or retried result delivery is tied to the completed match and cannot mutate the next room.

## Delivery and acceptance

| Checkpoint | Acceptance |
| --- | --- |
| Room entry and creation | A stock client enters the lobby, sees `new` when a compatible slot is available, creates a room, gets a shareable code and arrives as host. Two users racing for the final slot produce one reservation. Back, retry and late replies preserve existing sessions. |
| Invitation and controls | A second client joins by code. Verify public and code-only discovery, bad and stale codes, full rooms, all supported stock host controls, rejected guest actions and host transfer. Check live engine state as well as both clients' screens. |
| Match and reuse | Start from the native panel, complete a match, return connected players to the same public lobby and create a clean second room. Exercise disconnect, duplicate completion, stale handoff and failed reset. Run end to end with four stock desktop and mobile clients through Cascade and a real Avalon Helper. |
| Competition and plugins, if approved | Exercise fixture reservation, service hosting without a player seat, shared operation and policy checks, confirmed event delivery, and deduplication across reconnects. Use the [competition and plugin design](Cascade-Avalon-Hosted-Rooms-Draft.md#plugin-interfaces) for the detailed fixtures and acceptance cases. |

After the decisions below are confirmed, specify changes at the Cascade–Avalon and Avalon–Helper boundaries before using them in production traffic. Preserve existing room selection and match assignment routes during the rollout. Validate the configured capacity and client flow in a staging environment before enabling player creation on `www.lan:5123`.

## Owner decisions

| Decision | Recommended starting point | Other options |
| --- | --- | --- |
| Creation prompt | `new` opens a public or code-only choice before reserving capacity. | One-step creation with code-only or public as the default and a separate action for the other visibility. |
| Login | Keep Armorial sign-in for both creation and joining. | Allow code-only guest joins, or allow guests to create rooms as well. |
| Room lifetime and host departure | One match per room. Transfer to the next eligible human while players remain. Reclaim an empty room. | Keep the same room and code for rematches, or close the room when its host leaves. |
| Delivery scope | Deliver the complete player flow first, then competition hosting, the plugin SDK and result delivery. | Release both together, or scope this project to player rooms. |
| Room capacity | Reuse a configured pool of Avalon and Helper instances, one live room per instance. | Provision instances on demand, or defer the capacity choice until after the player flow is approved. |
