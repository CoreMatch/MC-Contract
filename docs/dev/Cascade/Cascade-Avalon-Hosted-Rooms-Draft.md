# Hosted rooms with native Rusted Warfare controls

**Status** — Design proposal for Cascade, Avalon and Avalon Helper. The current [backend contract](Cascade-Backend-v1.md), [OpenAPI](../../api/openapi/cascade-backend-v1.yaml) and [player command catalog](Player-Command-Catalog.json) remain in force. This draft does not authorize a wire change or a rollout.

## Agreed player experience

This flow describes **player-created rooms**. A competition service can hold the same room authority without occupying a seat. See the [two 2v2 examples](Cascade-Avalon-Plugin-Middleware-Draft.md#two-ways-to-play-the-same-2v2) for the separate competition entry path.

Players sign in once, use a separate lobby to create or find a game, then play through the stock battleroom. Follow the familiar [Relay creation and invitation flow](https://rustedwarfare.org/wiki/多人游戏/联机教程). Avalon hosts the simulation throughout. The creator qualifies first and gets the stock **remote** host panel after admission. A host change transfers room control while the engine keeps running. Never promote a player to the network server.

1. **Arrive.** Finish sign-in and lobby admission before showing room choices. The lobby never grants game controls or schedules an automatic start. A player can stay there.
2. **Choose.** Show a native text prompt with a short preview of joinable public rooms, their codes and occupancy. Accept a room code directly or `list` for the paginated public list. Offer `new` only when at least one compatible Avalon backend advertises player creation and can accept a reservation. If all capable instances are busy, explain that rooms are full and keep joining available. With no creation capability, omit `new` entirely. With no destinations, report that clearly.
3. **Create.** On `new`, ask the creator to choose public or code-only before reserving anything. A public room appears in the in-game directory once the creator is seated. A code-only room stays unlisted. In both cases provide a shareable code after admission. A friend enters it in the same lobby.
4. **Play.** The host clicks the map, Game Options, player rows, Add AI and Start. Other players see the resulting state and can use the self-service controls allowed by room policy. No chat commands are required for setup or play.
5. **Finish.** One room hosts one match. On settlement, invalidate the code, stop all admissions and return everyone to the independent lobby. Release the instance after cleanup. A new game requires a new room.

Public means listed inside this lobby. Code-only means anyone with the current invitation code who passes admission can join. Neither setting requests an official listing or a stock Direct Join lookup. Keep [external publication](Cascade-Avalon-Command-Routing-Draft.md#avalon-configuration-for-external-room-access) separate.

### Example prompt sequence

The stock prompt accepts one text field. The following two prompts are illustrative. Localize it, reserve distinct values for menu actions and room codes, and paginate within the client display budget.

```text
Create a room with new, or enter a room code to join.
Public rooms    735821  Crossing Large  2/10
                820146  Valley          4/10
list   More rooms       0   Stay in lobby

Room visibility
1   Public, shown in this lobby
2   Code only, share the code with friends
0   Back
```

Use an explicit in-dialog exit because native Cancel can close the connection. Keep a way back to the chooser from the lobby. Retain existing navigation commands where compatible. Login, creation and navigation share one active dialog per connection. Correlate replies to a single prompt and stage. Drop unsolicited, stale or duplicate replies. Never log credentials or interpret a late password as a code.

## Responsibilities and extension points

These are proposed internal boundaries. Names illustrate responsibilities and do not define wire fields.

| Boundary | Owner | Contract |
| --- | --- | --- |
| Lobby interaction | Cascade for negotiated lobby sessions | Serialize native prompts with authentication. Resolve creation, public browsing and code entry only after sign-in. |
| Room directory | Cascade | Build public results from fresh, eligible instances. Resolve invitations separately. Keep backend identity, exact room instance and user-facing code distinct. |
| Placement policy | Cascade | Rank eligible capacity providers. Return an ordered set of candidates without allocating rooms or opening connections. |
| Room allocation | Cascade coordinates, Avalon reserves | Reserve, confirm, release and reconcile by creation request and instance. Each backend enforces its own capacity atomically. |
| Room control | Avalon, per room instance | Serialize membership, host assignment, validated room operations and match transitions. Expose a consistent snapshot to the directory, panel and integrations. |
| Host policy | Avalon | Resolve the room's host independently of the roster source and team strategy. Project a native grant only for a human host. |
| Native protocol adapter | Avalon | Decode recognized stock quick actions into typed operations, and translate domain results into private feedback and refreshed room state. |
| Game runtime adapter | Avalon Helper | Apply the control grant and engine operations. Report actual settings, seats, teams, spectators and game status. Retain simulation authority. |

A room operation carries an instance generation, an authenticated actor, a current grant, an expected revision and typed arguments. Each request has an operation ID shared across retries. Bind human actors to the current player session. Representative operations include selecting a map, applying a rules patch, adding an AI, moving a member, removing a member and starting a match. Resolve target seats to current membership before acting. Keep legacy chat syntax, packet numbers, backend selection and Java engine fields outside the room policy. Use the [common operation service](Cascade-Avalon-Plugin-Middleware-Draft.md#run-one-operation-through-the-middleware) across the panel and competition controls. A plugin subscription grants no host authority.

## Allocation and routing

The following procedure covers player creation. A competition request shares the allocator and reset lifecycle. Bind its reservation to a fixture and service host instead of a seated creator. Allow the service to prepare the empty room before player arrival. An assignment must reach that exact generation and pass admission. It cannot reserve a second instance.

**Agreed capacity model.** Use a pool of reusable single-room Avalon instances. A lobby or fixed game room contributes no player-created capacity. A capable first-release backend has capacity one. Express capacity in room slots so later backends can provide several isolated rooms without changing lobby behavior or placement strategies.

The agreed default is balanced placement. Operators can select fill-first instead. Both strategies use the same admissible capacity snapshot. Neither strategy participates in joins by code, which must reach the exact room selected.

**Proposed selection procedure**

1. Consider only configured, healthy, fresh providers advertising player creation, the requested visibility, usable panel support, an exact reachable route and free capacity. Missing capability data grants no creation capacity. Existing fixed public rooms can remain joinable.
2. The default balanced policy ranks by ascending `(occupied + reserved) / capacity`. Count disjoint leases once, including pending reservations. Rotate equal scores. The configurable fill-first policy follows operator order and skips ineligible or full providers. With capacity one, every available instance scores zero, so tie handling determines distribution.
3. Give each creation attempt an idempotency key. The chosen backend atomically reserves a specific instance for the creator with a finite expiry. Concurrent attempts cannot both take the final slot. On a definite refusal, try the next candidate. After an ambiguous timeout, resolve or expire the original reservation before trying another. Reconcile reservations on proxy restart.
4. Bind the creator to that instance before admitting guests or publishing it. Route via a new stock reconnect through Cascade. A live TCP stream stays on the original backend. Revalidate the session, reservation and instance on arrival. A failed handoff must have a bounded cleanup path even if the initial lobby connection is already gone.
5. Issue a fresh code for each occupancy cycle. Reuse neither a static backend address nor its permanent room identifier as an invitation. Reject stale codes, jump selectors and requests for a prior generation. Deny access through an unqualified jump port or a guessed backend selector. Never fall back to an unrelated room. Avoid returning invitation secrets in list APIs, diagnostics or logs.
6. Retire the code and withdraw discovery before resetting an instance. Clear seats, AI, roles, maps, rules, admission overrides and pending actions. Advertise capacity only after a confirmed clean reset. Quarantine a failed reset.

The proposed slot lifecycle is `available → reserved → waiting → starting → running → closing → resetting → available`. A failed reservation expires and releases any partial state. A denied start returns to waiting. Treat an uncertain start or reset as unavailable until reconciled. For a new reservation on the same process, bind to a new instance generation, even when the backend ID and port are unchanged.

A code-only join needs an explicit invitation resolution path. Today's `JumpRooms` filters hidden rooms, and Avalon's eligibility check requires discoverability. Preserve those checks for public browsing. A code holder still needs normal identity, ban, capacity, room phase and plugin checks.

## Host policy

Choose the host policy at creation. Each instance has at most one active host grant. A change of holder revokes the old grant before any new action can execute. Once authorized, host operations share the same checks, ordering and conflict rules regardless of their origin.

**Player-created rooms.** Each room has exactly one host whenever an eligible human is present. Eligibility requires an active verified account session, completed admission, and a human playing seat. Exclude bots, spectators, pending applicants and signed-out clients. Assign a stable order when each player qualifies. Seat swaps and team changes retain that order.

On departure or loss of eligibility, revoke the old grant and immediately promote the earliest remaining eligible player. A returning player joins the queue again. If nobody qualifies, clear the grant. Serialize the change against settings and Start. Reject queued actions from the previous holder after transfer. Refresh both affected clients, the roster, room owner and plugin views from the same decision.

**Competition rooms.** The authenticated competition service holds the host grant even before players arrive. Players remain guests regardless of entry order. Never invent a player, consume a seat or project a native host flag for the service. A player departure changes membership only. Accept both [active calls and server polling](Cascade-Avalon-Plugin-Middleware-Draft.md#who-holds-the-room-controls). If the service loses contact, preserve its grant during a configurable grace period. After expiry revoke the grant, terminate the room and return all players to the lobby, even during play.

**Both policies.** A host gains room controls only. Keep operator rights independent. Never infer ownership from slot zero, lowest latency, the last packet received, a client-provided flag or an automatic admin assignment. The lobby remains ownerless even when its first player arrives.

## Start conditions and match lifetime

**Agreed rule.** Evaluate start conditions through an extension point. Default to stock rules. Do not impose a two-player minimum, require an opponent or silently add AI. Do not start on boot, on arrival, on filling the room or by timer.

**Proposed execution order**

1. Serialize Start with the preceding edits and any host transfer. Verify the exact live room, current human or service grant, editable phase and confirmed settings. Keep mandatory access checks outside configurable gameplay rules.
2. Run a chain of start conditions against an immutable snapshot of the room, roster, selected map and effective settings. The default defers to the stock engine. The room selects which implementations check team balance or readiness. Skip plugin timeouts. Each configured check can stop the attempt with a reason for the host.
3. Preserve existing map validation and pre-start plugin veto semantics. Recheck the grant, roster and snapshot revision after asynchronous work. Verify the expected lineup inside Helper at execution. Abandon stale attempts. Start the engine once for the accepted revision. Emit the start observation only after success. A timeout with unknown engine outcome requires reconciliation before another attempt.
4. On settlement, close once, withdraw the listing, expire invitations and cancel pending joins. Capture results and replay information before cleanup. Queue notifications under the [bounded delivery policy](Cascade-Avalon-Plugin-Middleware-Draft.md#settlement-and-return) without waiting for acknowledgement. Send each connected player, including spectators, a reconnect to the lobby via Cascade. Report failed returns and provide the normal lobby address as recovery. Never reuse a closing instance as a live destination.
5. Proposed abandonment rule for player-created rooms only — if everyone disconnects before settlement, retire the empty room and stop any remaining AI simulation. A host leaving while other eligible players remain only transfers control. An active match continues without a new start.

## Native controls

| Stock interaction | Required result |
| --- | --- |
| Select map | Resolve the stock selection against the server catalog. Update the preview for everyone before Start. Explain an ambiguous or unavailable map privately and restore the previous selection. |
| Apply Game Options | Apply supported initial credits, income, fog, revealed map, starting units, global AI difficulty, shared control and the remaining stock match toggles. Read back the effective settings and refresh every client. |
| Add or remove AI | Apply the change in the engine and update occupied seats. A full room returns a private explanation. |
| Player row | Support stock remote seat and team changes, permitted self changes, spectator transitions and removal. Resolve the current target and protect administrative privileges. |
| Start | Only the current host initiates play from the panel. Use stock start conditions with no extra minimum player count. Disable countdown starts. Preserve map checks, current host authorization and the [game.start plugin policy](../../api/openapi/avalon-plugin-v1.yaml). A veto or confirmed failure leaves the room editable and gives the host a reason. |

This table covers player-created rooms using the unmodified remote host panel. Local-only controls such as Steam invites, bulk team presets and per-player overrides are outside the baseline. Check desktop and mobile separately. A server-only custom map cannot be assumed to appear in a client's local picker.

### Implementation findings and proposed safeguards

- The desktop client uses the remote control flag in SERVER_INFO (106). The Helper currently derives panel rights from its own admin flag and reports the first slot as host. Go separately assigns admins. Send one authoritative grant from Avalon to the Helper and refresh SERVER_INFO and TEAM_LIST (115) on every transfer. Supply real seat and spectator data for humans.
- The inspected desktop client sends button actions inside CHAT_RECEIVE (140), for example `-qc -start` and `-qc -addai`. Under command cutover these currently become chat broadcasts. After authentication, recognize only supported stock forms before ordinary chat, voting, chat plugins or slash routing. Consume invalid quick actions privately. Plain `-start` remains ordinary chat. A typed copy of a native frame is indistinguishable on the wire, so recheck authority on every operation.
- One Apply click can generate several frames. Preserve their order, acknowledge actual engine state, and prevent Start from overtaking changes. If a change fails, refresh from the last confirmed state and require the host to review it before starting. Ignore duplicate Start while starting or running.
- Reuse existing engine operations where supported. Expand the Helper boundary for grant updates, roster changes, missing options and confirmed readback. Never report success for an unsupported operation. An engine or gateway failure must revoke stale panel grants.

## Contract work before implementation

| Area | Gap and required follow-up |
| --- | --- |
| Backend capability and capacity | Specify additive discovery, reservation, confirmation, cancellation, expiry, reset and reconciliation semantics in the backend OpenAPI. The existing single-room create operation addresses a fixed room and cannot reserve a fresh occupancy cycle. |
| Identity and admission | The [identity JWT](Cascade-Backend-v1.md#identity-jwt) binds a game identity only. Define a trusted session-scoped sign-in signal with expiry and revocation for Avalon. Keep account identifiers and credentials out of the JWT. A one-time guidance acknowledgement cannot serve as continuing authorization. |
| Lobby prompt and routing | Under the current contract, the selected backend owns late room choices. Propose a negotiated mode where Cascade owns the lobby prompt and replies, including unique prompt IDs for packets 117 and 118. Preserve backend handling for existing sessions without this capability. Keep established connections pinned until native reconnect. |
| Private rooms | Specify a non-enumerable invitation resolver, bounded retries and a short-lived player-bound handoff. Keep invitation codes separate from public routing keys. Check all player-facing list and detail paths. |
| Competition control | Define the host identity and binding to one room generation independently of player identity. Represent service ownership without a synthetic player. Specify the control path separately from plugin subscriptions. |
| Helper | Specify supported operations, authoritative control grants, effective settings and actual player slot updates. Verify version compatibility and plan a coordinated upgrade where required. |
| Player commands | Remove native room setup commands and their registered names in a separate coordinated contract change. Include `start` and `addai`. Review the exact [catalog](Player-Command-Catalog.json) scope for `map`, `maps`, `ai`, `credits`, `fog`, `income`, `nukes`, `sharedcontrol`, `startingunits`, `move`, `team` and related names or aliases. Preserve unrelated moderation, navigation, operator console and API use. |

The [slash routing specification](Cascade-Avalon-Command-Routing-Draft.md) currently reserves player names, and both services check the shared catalog. Removing a name requires updating the catalog, affected registrations, both compatibility checks, examples, help, plugin behavior and tests together. Migrate any internal start triggers away from player command dispatch first. Keep qualified plugin behavior explicit. This draft changes none of these contracts.

## Verification

**Evidence so far.** Desktop client inspection identified the stock remote panel, prompt round trip and quick-action framing. Isolated Avalon packet tests reproduced ordinary chat broadcasts for Start, Add AI, credits, seat movement and map selection with command cutover enabled. Separate Relay tests with simulated connections exercised creation, joining and host migration. The three-connection test showed the existing Relay selector can promote the latest sender ahead of the earlier entrant. Those tests do not establish that the proposed hosted flow works on stock clients.

**Release acceptance** uses real stock clients through Cascade and a real Avalon engine. Include a desktop and mobile pairing. Also exercise the following cases in deterministic protocol and policy tests.

| Scenario | Expected behavior |
| --- | --- |
| No capable backend, all busy, stale snapshot | Never offer unsupported creation. Distinguish temporary exhaustion. Keep eligible public rooms and code entry available. |
| Login and selection | No panel in the lobby. Late or repeated prompt replies cannot create a room, disclose a credential or reserve twice. |
| Two players race for the last slot | Exactly one reservation succeeds. A failed jump, repeated request or proxy restart cannot leave a permanent reservation. |
| Placement policy | Check balanced ties across single-room instances and uneven utilization with a simulated multi-room provider. Check ordered filling, outage skipping and recovery. |
| Public and code-only | Verify visibility, valid invitation, full and invalid cases. Expired codes and stale jumps never admit a player into a recycled room. |
| Host succession | Seat A, B and C in order. Move C to the first slot. Disconnect A. B gains controls, C stays a guest and A returns as a guest. Repeat with B spectating or signed out, then during play. |
| Competition control | Prepare an empty room as the service. Admit four players in reverse order. None receives a panel. Exercise a service team change and Start. Deliver the same Start through both channels. Start once. Recover within the grace period, then test expiry during play and reject the old grant after reset. |
| Panel round trip | Change map and options, swap seats and teams, add and remove AI, and start immediately. Verify both clients see the actual engine state. No action text reaches chat, votes or chat plugins. |
| Conditions and failure | Check stock single-player behavior, a custom condition, a plugin veto, a double click and a host departure and a non-host departure during separate pending starts. No automatic start or duplicate engine start occurs. |
| Settlement and reuse | All connected players return to the lobby. The old code fails. The next creator receives a clean room and sole host control. A failed reset leaves capacity unavailable. |
