# Relay-style player rooms

**Status** — Player flow and delivery order approved. This specification defines the intended behavior for Cascade, Avalon and Avalon Helper. The [hosted rooms design](Cascade-Avalon-Hosted-Rooms-Draft.md) supplies the supporting lifecycle and plugin design. Its earlier visibility, host succession and capacity proposals are superseded for player-created rooms. The [current backend contract](Cascade-Backend-v1.md) governs traffic until any new service interfaces are approved.

For the next revision, [Avalon lobby and Cascade transfers](Avalon-Lobby-and-Cascade-Transfers.md) takes precedence on component ownership. Lobby Avalon handles the chooser and player requests. Cascade maintains the directory, selects a manager and executes transfers. The target Avalon owns reservations and admission. Keep the permanent lobby Helper and the player-room lifecycle below.

For Gyllir deployments the [online lobby specification](../Armorial-RW/Online-Lobbies-and-Invitations.md) governs code ownership, issuer registration, direct joins and display. The stock flow below remains available within one public entry. The issuer assigns codes after creator admission. Every admitted stock player receives the private invitation.

## Player experience

Use the stock Rusted Warfare client throughout. The lobby at `www.lan:5123` already offers a native text prompt after sign-in. Extend that prompt with the Relay convention of typing `new` to create or entering an invitation code to join. The local interaction reference is Avalon's `internal/net/netconnectprotocol/realize/gameversionrelay.go::idCustom` and its existing Relay prompts. Command aliases, custom codes, modded variants and official server-list publication require separate scope confirmation.

| Situation | What the player sees or does |
| --- | --- |
| Enter the lobby | Require Armorial sign-in before creating or joining a player room. Display the available actions in the first room prompt, even when there are zero public rooms. |
| Create | When capacity is available, show `new  Create a room`. Create a code-only room directly and show progress while its instance starts. Start with an unlisted room for every new invitation. |
| Browse or join | Enter the code directly or use `list` when there are more public rooms. A public entry shows the room code, title and occupancy. A code-only room can be joined by invitation and stays out of the public list. After admission, the host can enter `/publish` to list the existing room in the Cascade lobby. Keep its original invitation and notify the host when the listing is live. Provide an explicit action to stay in the lobby and a way to reopen the chooser. |
| Enter the battleroom | After the creator is seated, show the invitation code privately. The creator receives the stock remote host panel. Other players see the stock battleroom and use the controls permitted for their role. |
| Set up and start | The host picks a map, changes game options, adds or removes AI, moves players or teams and starts from the stock panel. Confirm changes against the engine and refresh the battleroom. Report a rejected operation privately. Apply stock start rules in rooms without additional policy. |
| Lose a room or a slot | Explain when all compatible slots are occupied and keep joining available. For a bad code, show a retry prompt. For a failed handoff, return the player to the chooser when possible and provide the normal lobby address if reconnect is needed. |
| Finish | After one match, expire the invitation, return connected players to the lobby and reclaim the instance. If the host leaves before or during the match, close the room and return the remaining players. Starting another match requires creating another room. |

Reserve prompt actions so they cannot collide with room codes. Match action names case-insensitively and trim surrounding whitespace. Localize the instructions in English and Chinese. Keep one active native prompt per connection. Bind each reply to its prompt ID and stage so that replayed replies cannot create another room or be interpreted as login information.

## Allocation and game control

1. Avalon reports the health and capacity of its hosted-room manager. Cascade derives available creation actions from that report. Omit `new` when no Avalon manager supports player creation. If all available slots are in use, explain that state and keep public browsing and code joining available. Avalon counts starting, active and closing instances until cleanup is confirmed.
2. Avalon reserves capacity atomically with a finite lifetime, then starts a dedicated Avalon instance and its Helper. Cascade waits for the manager to verify that the game and control endpoints and room state are ready before routing players. Bind the reservation to the verified creator, a creation request ID and a fresh room generation. Resolve an uncertain reservation outcome before trying again. A repeated prompt reply or a retry cannot reserve a second slot.
3. Reconnect through Cascade using an exact, authorized handoff. Confirm the creator's seat before activating the room and issuing its invitation. Associate each invitation with the room generation so that a code or jump for a previous room cannot enter a reused slot.
4. Avalon owns membership, the current host grant and the sequence of game operations. Avalon Helper owns the simulation and confirms the effective state. Serialize changes to permissions, seats, settings and Start. Reject delayed actions carrying a revoked grant or an obsolete revision.
5. The creator is the only human host. A confirmed host departure closes the room and revokes the grant. Close once if host departure races with normal settlement. Stop the simulation if necessary and classify an unfinished match as abandoned.
6. Withdraw the room and its invitation before returning players. Cascade sends the return jump to connected clients. Avalon's manager stops the room instance and Helper and releases temporary resources after process exit. Avalon reconciles incomplete cleanup after interruption before advertising affected capacity. Capture any terminal result before cleanup. Pending or retried result delivery is tied to the completed match and cannot mutate the next room.

The existing Avalon server process hosts one room. Run the permanent lobby and each on-demand room as distinct Avalon instances. Keep the hosted-room manager on the Avalon side. Cascade requests reservations over the trusted control boundary and owns the player-facing flow.

### On-demand endpoint discovery

The Avalon manager gives each playable instance its own data root and backend ID. Configure `port: 0`, `cascadeGameBindIP: "127.0.0.1"` and `cascadeControlAddr: "127.0.0.1:0"` to let the OS assign both private ports. With `cascadeReportEndpoints: true`, Avalon atomically writes `data/CascadeEndpoints.json` with `backendId`, `gameAddress` and `controlAddress` after binding both TCP listeners. The addresses include their assigned ports. The manager verifies the backend ID and both loopback addresses, then checks `/v1/health` and the exact room snapshot before marking the instance ready. The file describes bound listeners. Readiness still comes from the control plane.

The manager control interface uses a generation-specific reservation ID. A creation request supplies Cascade's verified creator ID and an idempotency key. The response supplies the reservation ID and current state. An identical retry resolves to the same reservation, including while it is starting. A conflicting retry fails. Only a ready reservation includes its private game and control addresses and exact room creation time. A ready reservation grants the creator a bounded window to complete admission. Ordinary players can join only after the creator has been admitted. Closing is idempotent and withdraws the room from use before stopping its process. Cascade keeps the public invitation separate from the private reservation ID and endpoints.

### Remote host projection

Helper accepts `conn.remoteHost` as an additive v4 operation. The request uses the existing `room`, `conn` and `gen` fields and requires a Boolean `host` field. It replaces the projected host flag on that connection. A missing or unknown connection fails. `true` enables the native remote host panel and host marker. `false` clears both. Neither value grants administrator rights or authorizes a game operation. Connections that have never received this operation retain the existing display behavior.

For hosted rooms Avalon sends `host: false` before forwarding registration, then sends `host: true` only for the confirmed creator's connection. Avalon independently checks the authenticated actor and active room grant when it handles a panel action. When a Helper rejects the operation, Avalon fails the hosted path. A legacy Helper remains compatible with rooms that use its existing display behavior.

`room.hostedSettings` adds built-in map selection, AI difficulty and the revealed-map option to the v4 settings transport. It uses the existing `settings` object with optional `defaultMapFile`, `aiDifficulty` and `revealedMap` fields. Avalon resolves a stock map name or filename against its catalog. Helper accepts only a built-in map filename and refreshes the battleroom after a successful change. Existing rooms using `room.settings` retain its current behavior.

`conn.hostedSeat` applies an authorized seat or team change in a waiting room. It uses `room`, `conn` and `gen`, and a `seat` object containing at least one of `destination` or `team`. `target` optionally selects another player by zero-based engine slot and requires the caller's host grant. With no target, the operation changes the caller's own seat or team. Self-service cannot displace an occupied seat. Negative team values `-1` and `-3` select automatic team assignment and spectator mode respectively. After applying, Helper refreshes the native roster and emits the current position and team of connected players.

## Delivery and acceptance

| Checkpoint | Acceptance |
| --- | --- |
| Room entry and creation | A stock client enters the lobby, sees `new` when a compatible slot is available, creates a room, gets a shareable code and arrives as host. Two users racing for the final slot produce one reservation. Back, retry and late replies preserve existing sessions. |
| Invitation and controls | A second client joins by code. Verify that creation starts unlisted, only the current host can publish it, and publication preserves the invitation. Verify bad and stale codes, full rooms, all supported stock host controls and rejected guest actions. Check live engine state as well as both clients' screens. |
| Match and reuse | Start from the native panel, complete a match, return connected players to the same public lobby and create a clean second room. Exercise host departure before and during a match, duplicate completion, stale handoff, slow startup and failed cleanup. Run end to end with four stock desktop and mobile clients through Cascade and a real Avalon Helper. |
| Competition and plugins, second delivery phase | Exercise fixture reservation, service hosting without a player seat, shared operation and policy checks, confirmed event delivery, and deduplication across reconnects. Use the [competition and plugin design](Cascade-Avalon-Hosted-Rooms-Draft.md#plugin-interfaces) for the detailed fixtures and acceptance cases. |

Specify changes at the Cascade–Avalon and Avalon–Helper boundaries before using them in production traffic. Preserve existing room selection and match assignment routes during the rollout. Validate the configured capacity and client flow in a staging environment before enabling player creation on `www.lan:5123`.

## Confirmed delivery scope

Deliver the complete player-room flow first. Follow it with competition service control, a plugin SDK and result delivery. The initial player rollout uses one on-demand Avalon plus Helper instance per room. The command spelling `/publish` is the proposed implementation name for the approved manual publication action. Publication in this flow is limited to the Cascade lobby directory.
