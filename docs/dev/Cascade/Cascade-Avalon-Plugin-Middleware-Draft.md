# RW room middleware and out-of-process plugins

**Design draft** for Cascade, Avalon and Avalon Helper. The [hosted room flow](Cascade-Avalon-Hosted-Rooms-Draft.md) defines what players see. This proposal follows two matches through the servers to identify the decisions a plugin could supply. Names below illustrate internal interfaces. The existing [Cascade plugin](../../api/openapi/cascade-plugin-v1.yaml), [Avalon plugin](../../api/openapi/avalon-plugin-v1.yaml) and [backend](../../api/openapi/cascade-backend-v1.yaml) contracts remain in force.

## Two ways to play the same 2v2

Both examples end with A and B against C and D. The four-player rule belongs to these fixtures. Ordinary rooms retain stock start rules.

| Step | Players organize in the lobby | A competition service hosts a draw |
| --- | --- | --- |
| Create | A signs in, selects `new` and chooses visibility. Cascade reserves one instance. | The competition service requests a room for one fixture. Bind its host authority and resolve a versioned draw before inviting players. Repeated requests for this fixture resolve to one reservation. |
| Admit | A shares the code. B, C and D join through the lobby. | D arrives first, then B, A and C. Resolve each verified identity against the draw. Reject an unlisted player requesting a playing seat. |
| Assign control | A is the first admitted, signed-in, seated human. | The competition service already holds the grant without a seat. D and all other players remain guests. |
| Form teams | A uses the player rows. The manual strategy proposes AB against CD. | The service submits AB against CD from the draw. Confirm the resulting teams through Helper regardless of arrival order. |
| Request Start | A clicks Start. A local check requires two teams of two. | The service calls Start after checking the confirmed lineup against the draw. No client click or simulated player is involved. |
| Lose C after requesting Start, before commit | Discard the pending decision. The example permits E to take the empty place. | Discard the pending decision. E cannot replace C under this draw. C can reconnect with a new session. |
| Finish | After a fresh host click, record the actual starters, settle and return all connected players. | After C rejoins, the service makes a fresh Start request. Correlate the outcome to the draw even if C disconnects again. |

**What the two paths separate.** The roster answers who may play. A seat records who is here. A team plan assigns players to sides. A start check decides whether this particular lineup can begin. Swap just the team strategy and run the draw with teams explicitly chosen by the service. Swap just the roster source and run an open room with automatic balancing. Both changes preserve host selection, routing and settlement. Separately run the same draw under a human host in a test to prove that a roster source cannot grant room control.

The second path is a design fixture. The current [Arena API](../../api/openapi/matchcorearena-business.yaml) and `MCA-Cascade/assignment.go::ParseAssignmentResponse` give Cascade an individual assignment including group, team and destination. They supply neither a complete RW roster nor proof of readiness. Never reconstruct a draw by counting arrivals. Exercise this path with a fixture provider until an actual source, identity mapping and delivery contract are selected.

## Where the current path breaks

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

## Derive the interfaces from the two traces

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

| Decision | Input | Output and authority |
| --- | --- | --- |
| Entry selection in Cascade | Verified session, current lobby choice, possible assignment | One active attempt. A late lookup cannot replace a selected destination. Consume a finished fixture on return so a stale lookup cannot send players back. |
| Roster source | Creation context or trusted fixture reference | An open membership rule or a versioned set of participant references with optional team hints. Bind a single revision to the attempt. An unavailable draw cannot silently become an open room. |
| Placement in Cascade | Eligible capacity and approved room requirements | Ranked candidates under the [existing placement proposal](Cascade-Avalon-Hosted-Rooms-Draft.md#allocation-and-routing). Only the allocator acquires a lease. A fixture key identifies one occurrence across participants, retries and source revisions. |
| Admission in Avalon | Verified handoff, exact lease, expected roster, requested role and current occupancy | Check eligibility, then bind a participant to one live session and confirmed seat. A failed join frees provisional state. A reconnect invalidates the old session. |
| Host policy in Avalon | Room binding, authenticated service or admitted players, current grant | Choose one principal and grant generation. Only human grants project into a native panel. A service consumes no player slot. |
| Team strategy for the host | Expected roster, actual seats and teams, proposed edit or membership change | Produce a plan for the host to submit. Accept explicit host choices without another business approval by the planner. Avalon resolves current seats and checks engine constraints. |
| Operation checks | Operation, actor, immutable state and proposed effect | Return a decision with a private reason. Register checks per operation and stage. A check has no write access. |
| Runtime and observers | Approved operation, then confirmed state | Helper applies engine changes. Avalon publishes confirmed facts. Observers cannot veto a completed operation. |

Use three kinds of interface. The room defines the inputs and replies. Built-in implementations and external adapters implement the same interfaces. Only the external adapter knows about signed HTTP requests.

| Interface | Composition | Example binding |
| --- | --- | --- |
| Provider | Select one implementation for one answer. | Resolve the roster from a fixture. Use a local planner or an external planner for teams. |
| Check | Attach zero or more implementations at a decision point. Each can continue or refuse with a reason. | Check fixture membership before admitting a playing seat. Check team balance on a proposed change or compare the confirmed lineup immediately before Start. |
| Observer | Notify any number of subscribers after a fact is confirmed. Ignore business decisions in the reply. | Publish actual admission, applied teams, successful start, settlement or lobby arrival. |

A room that only needs a custom start rule registers one check. It inherits the existing roster, teams, host, engine and return behavior. An external plugin can implement that check without seeing the raw network packet, controlling the Helper or receiving unrelated events.

A room binds a versioned configuration of host policy, providers, checks and observers. Resolve the binding against operator grants and backend capabilities before reservation. Pass a trusted binding reference and roster revision across the handoff. The client cannot choose a weaker binding by changing entry paths. Reject ambiguous providers and incompatible versions. Do not silently change the rules of a live room on plugin reload. Revocation takes effect immediately and invalidates outstanding decisions.


## Who holds the room controls

A host is the holder of the room's current authority. For a player-created room, the [human succession rule](Cascade-Avalon-Hosted-Rooms-Draft.md#host-policy) selects a verified seated player. For a competition room, bind the trusted competition service at creation. It can prepare an empty room and submit a team plan without seeking a player's approval. No player inherits this grant. A plugin subscription alone never confers it.

The [current Cascade facade](../../api/openapi/cascade-proxy.yaml) forwards creation and settings through `internal/proxy/server.go::CreateRoom` and `RoomRequest`. Its room code cannot establish a scoped host grant, operation identity or expected revision. Use a separate control capability. Support both ways of issuing the same instruction.

| Adapter | Before creation | After binding |
| --- | --- | --- |
| Active control client | An authorized competition client requests creation through Cascade using a fixture key and creation request ID. | The SDK submits operations against a specific room generation. It can read confirmed state and query an uncertain outcome. |
| Server polling | Cascade polls a configured competition endpoint for pending work, including creation, under the same creation authority. | Supply the last confirmed revision and operation receipts. Accept a next instruction, a repeat of an unacknowledged instruction or an explicit idle response. A timeout provides no instruction. |
| Native panel | Cascade authenticates the creator through the lobby. | Avalon resolves the current human grant and translates recognized stock actions. A guest cannot invoke a host action. |

**One conflict rule.** Authenticate the caller in the adapter. Resolve the exact lease through Cascade for remote calls. Avalon accepts the current host's authority and processes a typed operation containing the generation, grant version, operation ID, expected revision and arguments. Keep origin metadata for diagnostics only. No decision branches on a packet, push or poll origin. Enabled checks can reject any proposed operation within their scope. An allow cannot override a denial.

* Use the same operation ID when the client and poll response carry the same instruction. Record pending and final outcomes per generation. A repeat with identical content receives the pending status or saved outcome. Refuse reuse with different content.
* For two distinct edits against revision 18, serialize commits. The first confirmed edit advances the revision. The other must refresh and resubmit. Apply the same rule to competing Start requests. Do not retry a timed-out engine call blindly.
* Give the service a renewable presence lease. A verified renewal through either channel, including a healthy idle poll response, keeps it present. Loss of one channel alone cannot end the room. On loss of presence start an operator-configured grace period. Keep the current game running and never transfer control to a player.
* On timely reconnection, resume from confirmed state. At expiry revoke the grant and enter closing once, even mid-match. Stop the simulation, mark an unfinished match abandoned and return everyone. Normal settlement racing expiry must produce one terminal outcome. Reject stale renewals. Keep this timer separate from any individual plugin deadline.

## Run one operation through the middleware

Use the same operation service for native clicks, competition calls, permitted self-service edits and administrative adapters. Each adapter authenticates its actor and decodes input. The service enforces the operation's actual authority. No new player setup commands are needed.

1. **Resolve.** Resolve player targets to participants. Check instance generation, current principal and grant, phase and supported operation. Require a live verified player session only for a human actor. Serialize preceding edits. Copy the relevant state with its revision. Reuse the operation ID across all checks for this attempt.
2. **Propose.** Accept the submitted team plan or construct a typed change for other operations. Validate all returned fields. Keep a complete plan together. A partial engine update requires readback and reconciliation before Start.
3. **Check.** Run the configured checks against the same proposal in declared order, stopping on refusal. Preserve the parallel behavior of each existing v1 consultation as one step. Supply a shared deadline and cap each call. Keep locks, the Helper event reader and the simulation thread free during network calls. Continue to process membership loss and revocation.
4. **Commit.** Re-enter the room serializer. Verify generation, revision, grant, applicable session, roster version, engine readiness and phase again. Invalidate approvals on relevant state changes. For Start, claim the transition once and require Helper to compare the expected engine state with the actual lineup at execution. A mismatch cancels the attempt. A departure after a confirmed start is an in-game departure.
5. **Confirm.** Correlate the engine receipt to the operation. Refresh clients from actual state, then publish success. On a definite refusal restore the confirmed view and explain privately. On an unknown outcome stop conflicting operations and query the engine before retrying. Discard late replies from prior attempts or occupants.

**Race example.** A clicks Start with four players at revision 18. During the check C leaves and the room advances to 19. Even an explicit allow for 18 produces zero engine calls and zero start observations. After a replacement or reconnect, a fresh host action is required. If C left before the click, the proposal is current and the selected rules decide whether three can play. With no such rule, defer to stock behavior. These are different cases.

Keep generic room checks away from the high-frequency `unit.operation` and `factory.build` paths. They have separate latency budgets and describe player intent. They cannot prove an engine effect.

## Failure behavior

**Skip every timed-out plugin in the decision path.** Continue to the next configured check. A late answer cannot change a decision. Treat an unavailable plugin or invalid response as no verdict, following the applicable v1 rules. Record the reason. Respect the existing delivery retry policy for asynchronous notifications.

Skipping a callback cannot manufacture input. If planning times out, keep an explicit host plan or use the configured local strategy. If a fixture has no roster yet, the competition service can submit it later. Never convert a scheduled match to open entry, guess missing teams or synthesize a Start request. A lost engine receipt means the outcome is unknown and requires reconciliation.

Use explicit stages and a configured order within each stage. Numeric priority conventions differ even between [Velocity](https://docs.papermc.io/velocity/dev/event-api/) and [Paper](https://docs.papermc.io/paper/dev/event-listeners/). Record a missing response separately from a refusal.

## Settlement and return

1. Allocate one match ID for a start transition and retain it through uncertain engine outcomes. At confirmed start freeze participant references, teams and the engine identity mapping. Keep names, seats and transient connection IDs out of identity comparisons.
2. On the first terminal report close admissions, withdraw the listing and expire the code. Capture results before clearing engine state. Coalesce duplicate reports for the same match. Distinguish a win, draw, abandonment and unknown outcome. A missing result or ambiguous name cannot award a win. Keep replay availability separate.
3. Enqueue the result using Avalon's bounded per-plugin delivery queue. Preserve retry and restart replay for retained records. Capacity eviction and expiry are accepted losses. Expose drop counts and reasons. There is no guarantee that an offline consumer will learn every result. Never block lobby return or slot reuse on an acknowledgement.
4. Send each connected player, including spectators, back through Cascade. Track jump sent, lobby admission and failure separately. Supply the normal lobby destination on failure. Bound the wait for handoffs. Revoke the grant, drain the old generation and verify Helper reset before reuse.
5. Keep one event ID across retries. Deduplicate deliveries by event ID and score once per match using the match ID in the proposed result view. A late delivery can update an old match record only. It cannot address the next room on that instance.

## Write and test one plugin

Provide one developer SDK across Cascade and Avalon. Keep separate protocol adapters for signatures, manifests, versions and sender identity. Generate transport types from approved OpenAPI. The SDK projects each request into a typed, read-only context, validates replies and supplies deadline handling, test signing, deduplication helpers and sanitized traces. Keep the host control client and poll handler separate from plugin callback registration, even in the same SDK. Plugins remain independent HTTP processes. No dependency on the Go server or JVM is needed.

These example handlers can run independently. A roster provider may also run inside the competition process. A plugin offering a lineup check does not receive authority to start a game.

```text
roster(fixture)
    return draws.read(fixture.key, fixture.revision)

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
confirmed = room.awaitConfirmed(edit)
if confirmed.participantsByTeam == fixture.expectedParticipantsByTeam
    start = instruction(op2, room.grant, confirmed.revision, startMatch)
    sendOrReturnOnPoll(start)
```

Build the local runner from the same decision code and fixtures as the servers. Support a simulated clock, a fake Helper with explicit receipts, a signed HTTP plugin process and deterministic replay. Report the stage, responsible implementation, input revision, decision, elapsed budget, engine effect count and resulting facts. Redact credentials, invitation codes and unnecessary identity data. A test should be able to pause one stage, inject a disconnect and assert the absence of a side effect.

| Test group | Required assertions |
| --- | --- |
| Four combinations | Run both traces and both crossed strategies. Verify seat, participant and team separately. With no plugin, start a stock room without a tournament minimum. |
| Entry and reuse | Race duplicate fixture creation, a late assignment and a manual choice. Reserve once, reject stale handoffs and never bounce returned players. An unconfirmed player cannot acquire a human grant. |
| Competing instructions | Deliver the same Start by push and poll. Expect one effect. Change its payload under the same ID and expect rejection. Race distinct edits at the same revision. Verify the first confirmed edit wins regardless of transport. |
| Service presence | Drop one channel, then both. Test return within grace and expiry while waiting and running. Race expiry with settlement. No human gains control. Each room closes at most once. |
| Panel and checks | Exercise a self move, host move, unsupported setting, AI, stale slot, duplicate click, lost grant, explicit denial, timeout with unchanged state, malformed response and late allow. Check that an unchanged valid start can proceed on plugin timeout. Assert the exact engine call count and private feedback. |
| Failure and replay | Interrupt after engine apply and before a delivery acknowledgement. Replay retained events with the same IDs. Force queue overflow and expiry. Verify counted drops and timely return to the lobby. Deliver a prior generation's callback after reuse. Verify no duplicate match, score or new-room mutation. |
| Release | Run the real Helper shutdown and reset path. Use four stock clients through Cascade with desktop and mobile coverage. Verify both flows from login through lobby re-entry and a second clean occupancy. |

## Compatibility and delivery order

1. Turn the findings above into regression tests. Establish Helper seat, grant, engine revision and result readback. Verify safe detach and reset. Implement the in-process room operations and both fixture strategies without external dependencies.
2. Specify the new capabilities in the respective OpenAPI contracts before implementing transport. Cover trusted handoff and arrival in the backend contract, roster resolution in Cascade, and versioned decisions, observations and settlement in Avalon. Define creation authority, scoped renewal, operations, receipts and polling in a distinct control contract. Include positive and failure examples. Specify the Helper changes alongside them. Generate the SDK and replay fixtures against those revisions.
3. Preserve existing signed v1 dispatch, grants and failure behavior. Keep `player.route` scoped to assignment routing, `room.create` scoped to its existing uses and `game.start` veto distinct from the confirmed observation. Adapt the existing pre-start veto into the common service before separately retiring player setup commands. Never count the same plugin twice for one decision through legacy and new registrations.
4. Compare decisions offline first. Enable the new binding per compatible room. Stop accepting new bindings on rollback, drain existing generations under their pinned rules and continue bounded delivery of retained results. Require behavior tests alongside both event catalog drift checks.
