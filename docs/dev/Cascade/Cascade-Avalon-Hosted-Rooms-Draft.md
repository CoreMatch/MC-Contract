<a name="hosted-rooms-with-native-rusted-warfare-controls"></a>

# Rusted Warfare hosted rooms, controls and plugins

**Design draft for Cascade, Avalon and Avalon Helper.** One room hosts one match. A player or competition service holds the room controls. Both use the same operations and plugin checks. Avalon runs the match through Helper and Cascade returns players to the lobby.

The current [backend contract](Cascade-Backend-v1.md), [backend OpenAPI](../../api/openapi/cascade-backend-v1.yaml), [Cascade plugin](../../api/openapi/cascade-plugin-v1.yaml), [Avalon plugin](../../api/openapi/avalon-plugin-v1.yaml) and [player command catalog](Player-Command-Catalog.json) remain in force. The interfaces and pseudocode below are proposals. This draft authorizes no wire change or rollout.

| To understand | Start here |
| --- | --- |
| How players get into a match | [Two 2v2 examples](#two-ways-to-play-the-same-2v2) · [Lobby prompts](#agreed-player-experience) · [Native controls](#native-controls) |
| How the servers share work | [Responsibilities](#responsibilities-and-extension-points) · [Allocation](#allocation-and-routing) · [Host policy](#host-policy) |
| How a decision becomes an engine action | [Operations](#run-one-operation-through-the-middleware) · [Start](#start-conditions-and-match-lifetime) · [Settlement](#settlement-and-return) |
| How to extend a room | [Plugin interfaces](#plugin-interfaces) · [Failure behavior](#failure-behavior) · [SDK and local tests](#write-and-test-one-plugin) |
| What remains to implement | [Findings](#where-the-current-path-breaks) · [Contracts](#contract-work-before-implementation) · [Verification](#verification) |

The [Relay-style player rooms specification](Cascade-Relay-Rooms-Spec.md) records the approved player flow and delivery order. Its decisions take precedence for player visibility, host departure and on-demand allocation.

The [approved plugin policy](Cascade-Avalon-Plugin-Spec.md#approved-first-release-decisions) governs first-release competition control, required checks and result delivery.

## Two ways to play the same 2v2

Both examples initially pair A and B against C and D. The four-player rule belongs to these fixtures. Ordinary rooms retain stock start rules.

| Step | Players organize in the lobby | A competition service hosts a draw |
| --- | --- | --- |
| Create | A signs in, selects `new` and chooses visibility. Cascade reserves one instance. | The competition service requests a room for one fixture. Bind its host authority and resolve a versioned draw before inviting players. Repeated requests for this fixture resolve to one reservation. |
| Admit | A shares the code. B, C and D join through the lobby. | D arrives first, then B, A and C. Resolve each verified identity against the draw. Reject an unlisted player requesting a playing seat. |
| Assign control | A is the first admitted, signed-in, seated human. | The competition service already holds the grant without a seat. D and all other players remain guests. |
| Form teams | A uses the player rows. The manual strategy proposes AB against CD. | The service submits AB against CD from the draw. Confirm the resulting teams through Helper regardless of arrival order. |
| Request Start | A clicks Start. A local check requires two teams of two. | The service calls Start after checking the confirmed lineup against the draw. No client click or simulated player is involved. |
| Lose C after requesting Start, before commit | Discard the pending decision. The example permits E to take the empty place. | Discard the pending decision. E cannot replace C under this draw. C can reconnect with a new session. |
| Finish | A confirms A and B against D and E and clicks Start again. Record the actual starters, settle and return all connected players. | After C rejoins, the service makes a fresh Start request. Correlate the outcome to the draw even if C disconnects again. |

**What the two paths separate.** The roster answers who may play. A seat records who is here. A team plan assigns players to sides. A start check decides whether this particular lineup can begin.

The second path is a design fixture. The current [Arena API](../../api/openapi/matchcorearena-business.yaml) and `MCA-Cascade/assignment.go::ParseAssignmentResponse` give Cascade an individual assignment including group, team and destination. They supply neither a complete RW roster nor proof of readiness. Never reconstruct a draw by counting arrivals. Exercise this path with a fixture provider until an actual source, identity mapping and delivery contract are selected.

## Agreed player experience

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

Each service owns its part of the workflow. Keep the domain interfaces usable in a server with no plugin transport installed.

```text
lobby creation / competition request -> roster source -> placement -> reservation
lobby code / assignment -> Cascade handoff -> Avalon admission -> confirmed membership
host policy -> current grant -> human panel or competition service
    -> Avalon operation -> proposed change -> checks -> guarded Helper apply -> readback
    -> confirmed fact -> local projection / external notification
terminal engine report
    -> Avalon settlement -> Cascade return -> lobby admission
```

| Boundary | Owner | Responsibility |
| --- | --- | --- |
| Entry and directory | Cascade | Serialize sign-in and lobby prompts. Resolve invitations separately from public browsing. Keep backend ID, exact room generation and user-facing code distinct. |
| Placement and allocation | Cascade and Avalon | Cascade ranks eligible providers and coordinates reservations. Avalon enforces capacity atomically and owns each reservation. |
| Admission and room state | Avalon | Serialize membership, grants, edits and match transitions. Supply one confirmed snapshot to the directory, clients and plugins. |
| Control adapters | Cascade and Avalon | Cascade routes trusted service requests. Avalon decodes stock quick actions. Both paths submit typed operations and return private feedback or receipts. |
| Game runtime | Avalon Helper | Apply grants and engine operations. Report effective settings, seats, teams, spectators and game status. Retain simulation authority. |

Keep packet numbers, chat syntax, backend selection and Java engine fields outside room policy.

### Plugin interfaces

Choose the host policy, roster source and team strategy independently. The roster source returns an open membership rule or a versioned set of participant references with optional team hints. A team strategy uses the roster, confirmed seats and requested edits to propose a plan. A host can submit an explicit plan directly. Avalon resolves seats and checks engine constraints.

Use three kinds of interface. The room defines the inputs and replies. Built-in implementations and external adapters implement the same interfaces. Only the external adapter knows about signed HTTP requests.

| Interface | Composition | Example binding |
| --- | --- | --- |
| Provider | Select one implementation for one answer. | Resolve the roster from a fixture. Use a local planner or an external planner for teams. |
| Check | Attach zero or more implementations at a decision point. Each can continue or refuse with a reason. Checks cannot mutate the proposal. | Check fixture membership before admitting a playing seat. Check team balance on a proposed change or compare the confirmed lineup immediately before Start. |
| Observer | Notify any number of subscribers after a fact is confirmed. Ignore business decisions in the reply. | Publish actual admission, applied teams, successful start, settlement or lobby arrival. |

A room that only needs a custom start rule registers one check. It inherits the existing roster, teams, host, engine and return behavior. An external plugin can implement that check without seeing the raw network packet, controlling the Helper or receiving unrelated events.

A room binds a versioned configuration of host policy, providers, checks and observers. Resolve the binding against operator grants and backend capabilities before reservation. Pass a trusted binding reference and roster revision across the handoff. The client cannot choose a weaker binding by changing entry paths. Reject ambiguous providers and incompatible versions. Do not silently change the rules of a live room on plugin reload. Revocation takes effect immediately and invalidates outstanding decisions.

## Allocation and routing

**Agreed capacity model.** Use a pool of reusable single-room Avalon instances. A lobby or fixed game room contributes no player-created capacity. A capable first-release backend has capacity one. Express capacity in room slots so later backends can provide several isolated rooms without changing lobby behavior or placement strategies.

Cascade accepts one active entry attempt per verified session. A late assignment lookup cannot override a manual selection. New rooms use placement. A code or assignment always resolves to one exact generation and cannot allocate another room.

**Proposed selection procedure**

1. Consider only configured, healthy, fresh providers with free capacity, an exact reachable route and support for the requested room policy. Player creation requires the requested visibility and a usable remote panel. Competition creation requires service control. Missing capability data grants no creation capacity. Existing fixed public rooms can remain joinable.
2. The default balanced policy ranks by ascending `(occupied + reserved) / capacity`. Count disjoint leases once, including pending reservations. Rotate equal scores. The configurable fill-first policy follows operator order and skips ineligible or full providers. With capacity one, every available instance scores zero, so tie handling determines distribution.
3. Give each creation attempt an idempotency key. Resolve concurrent competition requests for one fixture to a single reservation across players, retries and roster revisions. The chosen backend atomically reserves a specific instance with a finite expiry. Concurrent attempts cannot both take the final slot. On a definite refusal, try the next candidate. After an ambiguous timeout, resolve or expire the original reservation before trying another. Reconcile reservations on proxy restart.
4. Bind the creating player before admitting guests or publishing the room. For a competition, bind the fixture and service host so it can prepare an empty room. Route players via a new stock reconnect through Cascade. A live TCP stream stays on the original backend. Revalidate the session, reservation and instance on arrival. A failed handoff must have a bounded cleanup path even if the initial lobby connection is already gone.
5. Issue a fresh code for each occupancy cycle. Reuse neither a static backend address nor its permanent room identifier as an invitation. Reject stale codes, jump selectors and requests for a prior generation. Deny access through an unqualified jump port or a guessed backend selector. Never fall back to an unrelated room. Avoid returning invitation secrets in list APIs, diagnostics or logs.
The proposed slot lifecycle is `available → reserved → waiting → starting → running → closing → resetting → available`. A failed reservation expires and releases any partial state. A denied start returns to waiting. Treat an uncertain start or reset as unavailable until reconciled. For a new reservation on the same process, bind to a new instance generation, even when the backend ID and port are unchanged.

A code-only join needs an explicit invitation resolution path. Today's `JumpRooms` filters hidden rooms, and Avalon's eligibility check requires discoverability. Preserve those checks for public browsing. A code holder still needs normal identity, ban, capacity, room phase and plugin checks.

On arrival, verify the handoff, membership rule, requested role and capacity. Keep applicants out of host election and start counts until admission and engine readback agree. Bind each participant to one live session and their confirmed role and seat. A reconnect invalidates the old session. Release provisional state on failure.

## Host policy

Choose the host policy at creation. Each instance has at most one active host grant. A change of holder revokes the old grant before any new action can execute. Once authorized, host operations share the same checks, ordering and conflict rules regardless of their origin.

**Player-created rooms.** Each room has exactly one host whenever an eligible human is present. Eligibility requires an active verified account session, completed admission, and a human playing seat. Exclude bots, spectators, pending applicants and signed-out clients. Assign a stable order when each player qualifies. Seat swaps and team changes retain that order.

On departure or loss of eligibility, revoke the old grant and immediately promote the earliest remaining eligible player. A returning player joins the queue again. If nobody qualifies, clear the grant. Serialize the change against settings and Start. Reject queued actions from the previous holder after transfer. Refresh both affected clients, the roster, room owner and plugin views from the same decision. An active match continues through a host transfer without a new start.

**Competition rooms.** The authenticated competition service holds the host grant even before players arrive. Players remain guests regardless of entry order. Never invent a player, consume a seat or project a native host flag for the service. A player departure changes membership only. A plugin subscription alone never grants host authority.

**Both policies.** A host gains room controls only. Keep operator rights independent. Never infer ownership from slot zero, lowest latency, the last packet received, a client-provided flag or an automatic admin assignment. Lobby players never acquire ownership by entry order. The [Avalon lobby specification](Avalon-Lobby-and-Cascade-Transfers.md#commands-and-native-dialogs) separates the system host shown to clients from the authority of the initiating operator or rule.

### Control adapters

The [current Cascade facade](../../api/openapi/cascade-proxy.yaml) forwards creation and settings through `internal/proxy/server.go::CreateRoom` and `RoomRequest`. Its room code cannot establish a scoped host grant, operation identity or expected revision. Use a separate control capability for active calls and server polling. Both submit the same operations as the native panel.

| Adapter | Before creation | After binding |
| --- | --- | --- |
| Active control client | An authorized competition client requests creation through Cascade using a fixture key and creation request ID. | The SDK submits operations against a specific room generation. It can read confirmed state and query an uncertain outcome. |
| Server polling | Cascade polls a configured competition endpoint for pending work, including creation, under the same creation authority. | Supply the last confirmed revision and operation receipts. Accept a next instruction, a repeat of an unacknowledged instruction or an explicit idle response. A timeout provides no instruction. |
| Native panel | Cascade authenticates the creator through the lobby. | Avalon resolves the current human grant and translates recognized stock actions. A guest cannot invoke a host action. |

### Competition service availability

Give the service a renewable presence lease. A verified renewal through either channel, including a healthy idle poll response, keeps it present. Loss of one channel alone cannot end the room. On loss of presence start an operator-configured grace period. Keep the current game running and never transfer control to a player.

On timely reconnection, resume from confirmed state. At expiry revoke the grant and enter closing once, even mid-match. Stop the simulation, mark an unfinished match abandoned and return everyone. Normal settlement racing expiry must produce one terminal outcome. Reject stale renewals. Keep this timer separate from any individual plugin deadline.

## Native controls

| Stock interaction | Required result |
| --- | --- |
| Select map | Resolve the stock selection against the server catalog. Update the preview for everyone before Start. Explain an ambiguous or unavailable map privately and restore the previous selection. |
| Apply Game Options | Apply supported initial credits, income, fog, revealed map, starting units, global AI difficulty, shared control and the remaining stock match toggles. Read back the effective settings and refresh every client. |
| Add or remove AI | Apply the change in the engine and update occupied seats. A full room returns a private explanation. |
| Player row | Support stock remote seat and team changes, permitted self changes, spectator transitions and removal. Resolve the current target and protect administrative privileges. |
| Start | Only the current human host can request [Start](#start-conditions-and-match-lifetime) from the panel. A veto or confirmed failure leaves the room editable and gives the host a reason. |

This table covers player-created rooms using the unmodified remote host panel. Local-only controls such as Steam invites, bulk team presets and per-player overrides are outside the baseline. Check desktop and mobile separately. A server-only custom map cannot be assumed to appear in a client's local picker.

### Implementation findings and proposed safeguards

- The desktop client uses the remote control flag in SERVER_INFO (106). The Helper currently derives panel rights from its own admin flag and reports the first slot as host. Go separately assigns admins. Send one authoritative grant from Avalon to the Helper and refresh SERVER_INFO and TEAM_LIST (115) on every transfer. Supply real seat and spectator data for humans.
- The inspected desktop client sends button actions inside CHAT_RECEIVE (140), for example `-qc -start` and `-qc -addai`. Under command cutover these currently become chat broadcasts. After authentication, recognize only supported stock forms before ordinary chat, voting, chat plugins or slash routing. Consume invalid quick actions privately. Plain `-start` remains ordinary chat. A typed copy of a native frame is indistinguishable on the wire, so recheck authority on every operation.
- One Apply click can generate several frames. Preserve their order, acknowledge actual engine state, and prevent Start from overtaking changes. If a change fails, refresh from the last confirmed state and require the host to review it before starting. Ignore duplicate Start while starting or running.
- Reuse existing engine operations where supported. Expand the Helper boundary for grant updates, roster changes, missing options and confirmed readback. Never report success for an unsupported operation. An engine or gateway failure must revoke stale panel grants.

## Run one operation through the middleware

Use the same operation service for native clicks, competition calls, permitted self-service edits and administrative adapters. Each adapter authenticates its actor and decodes input. The service enforces the operation's actual authority. No new player setup commands are needed.

**One conflict rule.** Resolve the exact lease through Cascade for remote calls. Each operation carries the room generation, authenticated actor, applicable grant version, operation ID, expected revision and typed arguments. Keep origin metadata for diagnostics only. No decision branches on a packet, push or poll origin. Enabled checks can reject any proposed operation within their scope. An allow cannot override a denial.

* Use the same operation ID when the client and poll response carry the same instruction. Record pending and final outcomes per generation. A repeat with identical content receives the pending status or saved outcome. Refuse reuse with different content.
* For two distinct edits against revision 18, serialize commits. The first confirmed edit advances the revision. The other must refresh and resubmit. Apply the same rule to competing Start requests. Do not retry a timed-out engine call blindly.

1. **Resolve.** Resolve player targets to participants. Check instance generation, current principal and grant, phase and supported operation. Require a live verified player session only for a human actor. Serialize preceding edits. Copy the relevant state with its revision. Reuse the operation ID across all checks for this attempt.
2. **Propose.** Accept the submitted team plan or construct a typed change for other operations. Validate all returned fields. Keep a complete plan together. A partial engine update requires readback and reconciliation before Start.
3. **Check.** Run the configured checks against the same proposal in declared order, stopping on refusal. Preserve the parallel behavior of each existing v1 consultation as one step. Supply a shared deadline and cap each call. Keep locks, the Helper event reader and the simulation thread free during network calls. Continue to process membership loss and revocation.
4. **Commit.** Re-enter the room serializer. Verify generation, revision, grant, applicable session, roster version, engine readiness and phase again. Invalidate approvals on relevant state changes. For Start, claim the transition once and require Helper to compare the expected engine state with the actual lineup at execution. A mismatch cancels the attempt. A departure after a confirmed start is an in-game departure.
5. **Confirm.** Correlate the engine receipt to the operation. Refresh clients from actual state, then publish success. On a definite refusal restore the confirmed view and explain privately. On an unknown outcome stop conflicting operations and query the engine before retrying. Discard late replies from prior attempts or occupants.

Keep generic room checks away from the high-frequency `unit.operation` and `factory.build` paths. They have separate latency budgets and describe player intent. They cannot prove an engine effect.

### Failure behavior

**Skip every timed-out plugin in the decision path.** Continue to the next configured check. A late answer cannot change a decision. Treat an unavailable plugin or invalid response as no verdict, following the applicable v1 rules. Record the reason. Respect the existing delivery retry policy for asynchronous notifications.

Skipping a callback cannot manufacture input. If planning times out, keep an explicit host plan or use the configured local strategy. If a fixture has no roster yet, the competition service can submit it later. Never convert a scheduled match to open entry, guess missing teams or synthesize a Start request. A lost engine receipt means the outcome is unknown and requires reconciliation.

Use explicit stages and a configured order within each stage. Numeric priority conventions differ even between [Velocity](https://docs.papermc.io/velocity/dev/event-api/) and [Paper](https://docs.papermc.io/paper/dev/event-listeners/). Record a missing response separately from a refusal.

## Start conditions and match lifetime

**Agreed rule.** Evaluate start conditions through an extension point. Default to stock rules. Do not impose a two-player minimum, require an opponent or silently add AI. Do not start on boot, on arrival, on filling the room or by timer.

Start uses the [common operation sequence](#run-one-operation-through-the-middleware). Only the current host can request it. Finish preceding edits and any host transfer first. Check the selected map and confirmed settings. Give configured conditions an immutable snapshot of the room, roster, map and effective settings. Preserve the [pre-start veto](../../api/openapi/avalon-plugin-v1.yaml). On refusal, leave the room editable and explain why to the host. Emit the start observation only after engine confirmation.

**Race example.** A clicks Start with four players at revision 18. During the check, C leaves and the room advances to 19. Even an explicit allow for 18 produces zero engine calls and zero start observations. After a replacement or reconnect, a fresh host action is required. If C left before the click, the proposal is current and the selected rules decide whether three can play. With no such rule, defer to stock behavior.

Allocate one match ID for the start transition and retain it through uncertain engine outcomes. At confirmed start freeze participant references, teams and the engine identity mapping. Keep names, seats and transient connection IDs out of identity comparisons.

**Open proposal for player-created rooms.** If everyone disconnects before settlement, retire the empty room and stop any remaining AI simulation.

## Settlement and return

1. Close once on the first terminal report or forced termination. Withdraw the listing, expire the code and cancel pending joins. Capture results and replay information before clearing engine state. Coalesce duplicate reports for the same match. Distinguish a win, draw, abandonment and unknown outcome. A missing result or ambiguous name cannot award a win. Keep replay availability separate. If the room closes before any match starts, skip result delivery and proceed to lobby return.
2. Enqueue the result using Avalon's bounded per-plugin delivery queue. Preserve retry and restart replay for retained records. Capacity eviction and expiry are accepted losses. Expose drop counts and reasons. There is no guarantee that an offline consumer will learn every result. Never block lobby return or slot reuse on an acknowledgement.
3. Keep one event ID across retries. Deduplicate deliveries by event ID and score once per match using the match ID in the proposed result view. A late delivery can update an old match record only. It cannot address the next room on that instance.
4. Mark any fixture finished so a stale assignment cannot send players back. Send each connected player, including spectators, back through Cascade. Track jump sent, lobby admission and failure separately. Report a failed return and supply the normal lobby address. Bound the wait for handoffs.
5. Revoke the grant, drain the old generation and reset Helper. Clear seats, AI, roles, maps, rules, admission overrides and pending actions. Advertise capacity only after a confirmed clean reset. Quarantine a failed reset.

## Write and test one plugin

Provide one developer SDK across Cascade and Avalon. Keep separate protocol adapters for signatures, manifests, versions and sender identity. Generate transport types from approved OpenAPI. The SDK projects each request into a typed, read-only context, validates replies and supplies deadline handling, test signing, deduplication helpers and sanitized traces. Keep the host control client and poll handler separate from plugin callback registration, even in the same SDK. Plugins remain independent HTTP processes. No dependency on the Go server or JVM is needed.

These example handlers can run independently. A roster provider may also run inside the competition process. A plugin offering a lineup check does not receive authority to start a game.

```text
roster(fixture)
    return draws.read(fixture.key, fixture.rosterRevision)

teams(view, intent)
    return planFromDraw(view.expected, view.seated, intent)

checkStart(view)
    if view.confirmedParticipantsByTeam != view.expectedParticipantsByTeam
        return deny("Restore the scheduled lineup before starting")
    return allow()

onSettlement(result)
    store.recordOnce(result.eventId, result.matchId, result.participants, result.outcome)
    acknowledge()
```

The competition service can send the following illustrative instruction through either control adapter. Resolve players by stable participant references. Do not invoke Start from inside a veto callback.

```text
room = createOnce(fixture.key, requestId, roster(fixture))
view = room.waitForSeatedParticipants(fixture.rosterRevision)
plan = teams(view, fixture.intent)
edit = room.submit(op1, view.revision, setTeams(plan))
state = room.awaitConfirmed(edit)
if state.confirmedParticipantsByTeam == fixture.expectedParticipantsByTeam
    start = instruction(op2, room.grant, state.revision, startMatch)
    sendOrReturnOnPoll(start)
```

Build the local runner from the same decision code and fixtures as the servers. Support a simulated clock, a fake Helper with explicit receipts, a signed HTTP plugin process and deterministic replay. Report the stage, responsible implementation, input revision, decision, elapsed budget, engine effect count and resulting facts. Redact credentials, invitation codes and unnecessary identity data. A test should be able to pause one stage, inject a disconnect and assert the absence of a side effect.

## Where the current path breaks

**Evidence so far.** Desktop client inspection identified the stock remote panel, prompt round trip and quick-action framing. Isolated Avalon packet tests reproduced ordinary chat broadcasts for Start, Add AI, credits, seat movement and map selection with command cutover enabled. Separate Relay tests with simulated connections exercised creation, joining and host migration. The three-connection test showed the existing Relay selector can promote the latest sender ahead of the earlier entrant. Those tests do not establish that the proposed hosted flow works on stock clients.

The following are implementation findings from Cascade `237e61b`, Avalon `657937a` and Helper `ce231de5`. Both event catalog checks passed. The additional probes used isolated test inputs.

| Boundary | Evidence | Consequence for the design |
| --- | --- | --- |
| Entry | Cascade `internal/proxy/mcaroute.go::routeWithAdmission` handles assignment routing. `session.go::commandGoto` takes a separate path. `player.registered` indicates an identity binding and `player.routed` records a jump write. | Require verified sign-in separately. Share destination selection across entry paths and wait for actual admission. |
| Creation | Avalon `internal/app/bootstrap.go`, `internal/net/gateway/rooms.go::createRoom` and `gameversionrelay.go` use `room.create` for server boot, an existing room and peer relay creation. | None proves a new hosted occupancy was reserved or activated. Give these facts separate meanings. |
| Membership | Helper `GoBridge.kt::profileJson` derives host from position. In Avalon `internal/net/gameserver/registry.go::handleHelperEvent`, four simulated human joins yielded four plugin slots of zero. A `player.join` veto can remove a player after engine entry. | Confirm actual seats, spectators and teams. Keep applicants out of host election and start counts until admission completes. |
| Start | In the current player command path, set the minimum to four, pause the HTTP `game.start` check, remove one of four and release an allow response. Avalon started with three. | Move the check out of the text handler. Bind every approval to its input and revalidate at execution. |
| Result | `GameHessData.kt::getGameOverData` uses names. The engine polling path and `ServerRoom.cleanData` can expose different amounts of state. Forced endings may lack a result. | Preserve the starting identities before teardown. Treat unknown results explicitly. |
| Delivery | With capacity two in Avalon `internal/plugin/outbox.go`, enqueue an unacknowledged result, two transient chats and another result. Reopening the log recovered only the second result. | Expose drops when the shared queue fills. Test restart behavior both below capacity and after eviction. |
| Reuse | The real JVM test `TestE2ERealGameToSettlement` with two AI players produced a result, then panicked on disconnect through `(*Backend).ConnClose` after `AttachBackend(nil)`. Clearing the interface itself in a temporary test overlay passed. | Test shutdown and stale callbacks before advertising reuse. The overlay is diagnostic only. |

## Contract work before implementation

| Area | Gap and required follow-up |
| --- | --- |
| Backend capability and capacity | Specify additive discovery, reservation, confirmation, cancellation, expiry, trusted handoff, confirmed arrival, reset and reconciliation semantics in the backend OpenAPI. The existing single-room create operation addresses a fixed room and cannot reserve a fresh occupancy cycle. |
| Identity and admission | The [identity JWT](Cascade-Backend-v1.md#identity-jwt) binds a game identity only. Define a trusted session-scoped sign-in signal with expiry and revocation for Avalon. Keep account identifiers and credentials out of the JWT. A one-time guidance acknowledgement cannot serve as continuing authorization. |
| Lobby prompt and routing | Under the current contract, the selected backend owns late room choices. Propose a negotiated mode where Cascade owns the lobby prompt and replies, including unique prompt IDs for packets 117 and 118. Preserve backend handling for existing sessions without this capability. Keep established connections pinned until native reconnect. |
| Private rooms | Specify a non-enumerable invitation resolver, bounded retries and a short-lived player-bound handoff. Keep invitation codes separate from public routing keys. Check all player-facing list and detail paths. |
| Competition control | Define the host identity and binding to one room generation independently of player identity. Represent service ownership without a synthetic player. Define creation authority, scoped renewal, operations, receipts and polling in a separate control contract. |
| Plugins | Specify roster resolution in Cascade and versioned decisions, observations and settlement in Avalon. Include successful and failed examples. |
| Helper | Specify supported operations, authoritative control grants, effective settings, actual player slot updates, revision checks and result readback. Verify version compatibility and plan a coordinated upgrade where required. |
| Player commands | Remove native room setup commands and their registered names in a separate coordinated contract change. Include `start` and `addai`. Review the exact [catalog](Player-Command-Catalog.json) scope for `map`, `maps`, `ai`, `credits`, `fog`, `income`, `nukes`, `sharedcontrol`, `startingunits`, `move`, `team` and related names or aliases. Preserve unrelated moderation, navigation, operator console and API use. |

The [slash routing specification](Cascade-Avalon-Command-Routing-Draft.md) currently reserves player names, and both services check the shared catalog. Removing a name requires updating the catalog, affected registrations, both compatibility checks, examples, help, plugin behavior and tests together. Migrate any internal start triggers away from player command dispatch first. Keep qualified plugin behavior explicit. This draft changes none of these contracts.

### Compatibility and delivery order

1. Turn the findings above into regression tests. Establish Helper seat, grant, engine revision and result readback. Verify safe detach and reset. Implement the in-process room operations and both fixture strategies without external dependencies.
2. Specify the [contract changes](#contract-work-before-implementation) in the respective OpenAPI definitions and Helper protocol before implementing transport. Generate the SDK and replay fixtures against those revisions.
3. Preserve existing signed v1 dispatch, grants and failure behavior. Keep `player.route` scoped to assignment routing, `room.create` scoped to its existing uses and `game.start` veto distinct from the confirmed observation. Adapt the existing pre-start veto into the common service before separately retiring player setup commands. Never count the same plugin twice for one decision through legacy and new registrations.
4. Compare decisions offline first. Enable the new binding per compatible room. Stop accepting new bindings on rollback, drain existing generations under their pinned rules and continue bounded delivery of retained results. Require behavior tests alongside both event catalog drift checks.

## Verification

Use deterministic protocol and policy tests for the scenarios below. Release acceptance also requires four stock clients through Cascade with a real Avalon engine and Helper. Include desktop and mobile. Run both examples from login through lobby re-entry, shutdown and a second clean occupancy.

| Scenario | Expected behavior |
| --- | --- |
| No capable backend, all busy, stale snapshot | Never offer unsupported creation. Distinguish temporary exhaustion. Keep eligible public rooms and code entry available. |
| Login and selection | No panel in the lobby. Late or repeated prompt replies cannot create a room, disclose a credential or reserve twice. |
| Two players race for the last slot | Exactly one reservation succeeds. A failed jump, repeated request or proxy restart cannot leave a permanent reservation. |
| Placement policy | Check balanced ties across single-room instances and uneven utilization with a simulated multi-room provider. Check ordered filling, outage skipping and recovery. |
| Public and code-only | Verify visibility, valid invitation, full and invalid cases. Expired codes and stale jumps never admit a player into a recycled room. |
| Entry and reuse | Race duplicate fixture creation, a late assignment and a manual choice. Reserve once, reject stale handoffs and never bounce returned players. An unconfirmed player cannot acquire a human grant. |
| Host succession | Seat A, B and C in order. Move C to the first slot. Disconnect A. B gains controls, C stays a guest and A returns as a guest. Repeat with B spectating or signed out, then during play. |
| Competition control | Prepare an empty room as the service. Admit four players in reverse order. None receives a panel. Exercise a service team change and Start. Reject the old grant after reset. |
| Competing instructions | Deliver the same Start by push and poll. Expect one effect. Change its payload under the same ID and expect rejection. Race distinct edits at the same revision. Verify the first confirmed edit wins regardless of transport. |
| Service presence | Drop one channel, then both. Test return within grace and expiry while waiting and running. Race expiry with settlement. No human gains control. Each room closes at most once. |
| Independent policies | Run open and scheduled rosters with manual and automatic team plans. Verify seat, participant and team separately. In a test, swap only the host policy and verify the roster source grants no control. |
| Panel round trip | Change map and options, swap seats and teams, add and remove AI, and start immediately. Verify both clients see the actual engine state. No action text reaches chat, votes or chat plugins. |
| Panel and checks | Exercise a self move, host move, unsupported setting, AI, stale slot, duplicate click, lost grant, explicit denial, timeout with unchanged state, malformed response and late allow. Check that an unchanged valid start can proceed on plugin timeout. Assert the exact engine call count and private feedback. |
| Start conditions | With no plugin, test stock single-player behavior. Add a custom check. Disconnect the host or a guest during separate pending starts. Neither stale approval may start a match. Check that automatic and duplicate starts never occur. |
| Failure and replay | Interrupt after engine apply and before a delivery acknowledgement. Replay retained events with the same IDs. Force queue overflow and expiry. Verify counted drops and timely return to the lobby. Deliver a prior generation's callback after reuse. Verify no duplicate match, score or new-room mutation. |
| Settlement and reuse | All connected players return to the lobby. The old code fails. The next creator receives a clean room and sole host control. A failed reset leaves capacity unavailable. |
