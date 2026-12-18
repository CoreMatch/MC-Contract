# Hosted room plugins and competition control

**Status** — First-release policy approved for the second delivery phase of [Relay-style player rooms](Cascade-Relay-Rooms-Spec.md#confirmed-delivery-scope). The [Cascade plugin contract](../../api/openapi/cascade-plugin-v1.yaml) and [Avalon plugin contract](../../api/openapi/avalon-plugin-v1.yaml) define the current wire behavior. This document builds on the [hosted rooms design](Cascade-Avalon-Hosted-Rooms-Draft.md#plugin-interfaces).

The [transfer specification](Avalon-Lobby-and-Cascade-Transfers.md#transfer-operation) covers direct requests by authorized services and plugins. It also moves automatic MCA assignment lookup into a [separate Cascade plugin](Avalon-Lobby-and-Cascade-Transfers.md#matchmaking-belongs-to-a-cascade-plugin). Existing callback and competition grants remain scoped to their original purposes.

## Current contracts and implementation

| Area | Verified baseline | Implication |
| --- | --- | --- |
| Cascade callbacks | `cascade-plugin/v1` 1.1.0 has manifest negotiation, signed requests and replies, player commands, and routing callbacks. `player.route` evaluates an existing assignment. | A routing subscription conveys neither a full fixture roster nor authority to control a room. |
| Avalon callbacks | `avalon-plugin/v1` 1.3.0 already has `room.create`, `player.join`, `game.start` and `game.over`. `game.start` has a pre-start verdict and a post-start observation. Authorized v1 veto callbacks fail open on timeout or malformed replies. | Preserve the current interpretation of both start modes. An optional new policy can require an affirmative decision for a specifically configured competition rule. |
| Hosted room coverage | The managed panel Start path already calls `AdmitGameStart`. The current local launcher creates an isolated data directory, stages game assets and server settings, then deletes the directory on exit. It does not stage `data/Plugins.json`. A process-local Avalon outbox would also be removed with that directory. | Configure the scope of hosted policies explicitly. A result that needs to survive room reclamation must be handed to storage owned by a longer-lived service. |
| Existing result payload | Avalon `game.over` can carry `result: null`. Outcomes and statistics use names. The signed delivery queue retries retained events, and its configured age and capacity can limit recovery. | A scoring consumer needs a match identity, participant identities fixed at start, a terminal outcome and a way to reconcile uncertain results. |
| Existing Arena integration | The [Arena assignment endpoint](../../api/openapi/matchcorearena-business.yaml) deliberately omits membership lists. The same contract defines revisioned room control for BedWars, with separate requests to start and confirmation that a game actually started. | The BedWars design provides a local precedent. Confirm the source of a versioned Rusted Warfare roster before using Arena as a competition authority. |

Implementation references at review time include Avalon `internal/hosted/local.go::LocalConfig.launch`, `internal/hosted/local.go::LocalConfig.prepare`, `internal/net/gameserver/hosted.go::GameVersionServer.handleHostedPanel`, `internal/plugin/config.go::PluginsFile` and `internal/plugin/hub.go::Hub.EmitGameOver`, and Cascade `internal/proxy/mcaroute.go::session.maybeRouteToMatch`.

## Research findings

- Paper exposes a read-only monitoring stage. Velocity supports ordered listeners, asynchronous completion and explicit event results. Both inform a design with a bounded verdict before the server changes state and observations from confirmed state afterward. Reusing the existing v1 veto stage preserves the ordering and failure semantics that current plugins rely on. [Paper listeners](https://docs.papermc.io/paper/dev/event-listeners/) · [Velocity events](https://docs.papermc.io/velocity/dev/event-api/)
- CloudEvents identifies a delivery with producer identity plus event ID. Stripe documents duplicate deliveries, bounded retry and recovery through a read API. Use a stable event ID for delivery deduplication and a separate match ID to apply a scored outcome once. These are design references for the existing signed HTTP envelope. [CloudEvents 1.0.2](https://github.com/cloudevents/spec/blob/v1.0.2/cloudevents/spec.md#id) · [Stripe webhook delivery](https://docs.stripe.com/webhooks#event-delivery-behaviors) · [Stripe duplicate events](https://docs.stripe.com/webhooks#handle-duplicate-events)

## Proposed contract boundaries

| Participant | Responsibility |
| --- | --- |
| Competition authority | Own a fixture ID and revisioned roster with stable participant references. An explicitly authorized service can reserve a competition room and submit room operations for that reservation without occupying a player seat. |
| Cascade | Authenticate the control caller, enforce its reservation scope, route authorized players and return them to the lobby. Keep control operations and plugin callback registration independently authorized. |
| Avalon | Own the room generation, confirmed participants and room revision. Evaluate the assigned policy, serialize edits and Start, and produce the terminal result. Bind enabled providers, checks and observers to one negotiated policy version at reservation time. |
| Avalon Helper | Apply ordered engine edits and report effective seats, teams, game state and outcome. Avalon confirms an operation only after it observes the resulting state. |
| Plugin | A provider supplies a typed value such as a roster or team plan. A check returns a verdict for a specific proposal and revision. An observer consumes a confirmed fact. Registration advertises capability and version. Operator grants determine which capability is usable. |

### Control and decisions

- The competition service supplies the fixture and versioned roster. Use a local 2v2 fixture during development. An Arena adapter can supply the same input after an authoritative RW roster source is available.
- First-release control uses authenticated push. The competition service calls room creation and control operations and fetches receipts for pending or uncertain operations.
- A creation retry uses the same fixture identity and request ID. Resolve an uncertain response by reading the reservation or operation receipt. A subsequent operation binds the room generation, active grant, operation ID, expected revision and typed arguments. Reusing an operation ID with different arguments returns a conflict. Authorize separately for creation, control and renewal.
- Native player controls and competition service controls feed the same operations and enforce their respective room grants. A verdict identifies the checked revision. If the roster, grant or relevant engine state changes before commit, discard the verdict and require a fresh operation. A successful confirmation advances the revision and emits one observation.
- Use one bounded deadline across the decision. A required competition check must affirm Start for the current revision. A timeout or unavailable decision leaves the room waiting and gives the service a reason in the operation receipt. Count explicit denials, timeouts and unavailable inputs separately. Ordinary rooms and existing v1 callbacks retain their fail-open behavior on callback failures.
- Provide one developer SDK surface, with separate Cascade and Avalon protocol adapters. The draft proposes an initial Go reference SDK with language-neutral OpenAPI schemas, signed request and acknowledgement fixtures, a read-only callback context, deadlined handlers and result deduplication helpers. The control client belongs to a separate SDK package and uses its own authorizations.

### Settlement and delivery

- Freeze match ID, room generation, fixture ID where applicable, confirmed participants and teams at start. A result carries the match identity, terminal reason and outcome. Represent a win, draw, abandonment and unknown outcome explicitly. Keep an unknown outcome out of automatic scoring until it is reconciled. Restrict payloads to scoped participant references and omit credentials and invitation codes.
- Use Avalon's bounded retry semantics for both competition and ordinary result delivery. Keep the managed-room outbox in a longer-lived service outside temporary room directories. Persist accepted queue records before acknowledging the handoff. Retained records survive room cleanup and delivery-worker restart. Preserve one event ID across retries and use match ID for scoring idempotency. A duplicate report cannot change a final outcome. Corrections, if required, need a separately authorized revision with an audit trail.
- Run delivery independently from lobby return and room cleanup. Queue capacity and retention limits apply. A recipient may miss a result after eviction or expiry, and a failed handoff can prevent it from entering the queue. Count and log those cases separately. The first-release recovery window is the retry queue's configured retention and capacity.

## Acceptance cases

| Scenario | Required evidence |
| --- | --- |
| Legacy plugin in a room with the new middleware | Existing signed v1 callbacks still accept their negotiated payloads. A legacy plugin is consulted once per attempt. |
| Competition creation and first start | Repeated fixture requests reserve one generation. No player seat is granted to the service. An authorized service can apply a team plan and start with confirmed seats. A guest or observer cannot do either. |
| Start check races a roster change | While a check is pending, a seated player leaves. The stale approval produces zero Start calls and zero confirmed-start observations. |
| Timeouts and retries | A required competition check times out and leaves the room waiting. The same timeout under v1 behavior permits a valid ordinary-room start. A control retry after an uncertain reply returns the existing receipt and cannot apply the operation twice. |
| Room closes while its scoring recipient is offline | Reclaim the room and restart the delivery worker. Deliver a retained result after the recipient returns and record one scoring effect across duplicate attempts. Force queue capacity eviction, retention expiry and a failed handoff separately, and verify the corresponding counters and logs. |
| Result identity and corrections | Two players may share a display name. Scoring still uses participant references fixed at start. An unknown outcome does not award a win. A stale report cannot affect another room generation. |

## Approved first-release decisions

| Decision | Approved on 2026-12-16 |
| --- | --- |
| Competition authority and roster (`1A`) | The competition service submits the fixture with its versioned roster. |
| Service control transport (`2A`) | Authenticated push for room creation, operations and receipt lookup. |
| Missing competition verdict (`3A`) | A missing required competition verdict leaves the room waiting. Ordinary rooms and legacy plugins keep fail-open behavior. |
| Settlement delivery (`4B`) | Use a bounded, expiring retry queue for both room types. Surface result loss due to eviction, expiry or failed handoff. |

Specify the additive wire changes in OpenAPI and agree on acceptance fixtures before updating the runtime or publishing the SDK.

Registration executed on 2026-12-16 (contract-first, all new surfaces marked `x-planned` and unmarked per endpoint as the runtimes land):

- [Avalon plugin contract](../../api/openapi/avalon-plugin-v1.yaml) 1.4.0 — planned `room.operation.check` (revision-bound verdicts, required checks fail closed only under a bound competition policy) and `match.settled` (deliver tier, explicit win/draw/abandoned/unknown outcome, starters frozen at start, matchId scoring key). No plugin provider callback is added: the fixture and versioned roster arrive through the control surface per decision `1A`.
- [Cascade management API](../../api/openapi/cascade-proxy.yaml) 1.4.0 — planned `/api/competition/*` control surface per decision `2A` (create, reservation read, typed operations, receipt lookup, scoped renew, close) with per-principal scope grants and the registered `cascade_competition_*` codes in [error-codes.md](../../api/error-codes.md).
- [Cascade backend contract](../../api/openapi/cascade-backend-v1.yaml) 1.11.0 — planned service-hosted reservations (`hostKind`, frozen `competition` block), grant-bound operation submission, operation receipts with per-check verdict accounting, and presence renewal.
- Acceptance fixtures — [first-release-competition](../../api/fixtures/first-release-competition/README.md) with signed request/verdict/settlement and control success/failure examples; regenerate via `scripts/gen-competition-fixtures.py`.
- Drift checkers — both plugin event drift scripts now honor `x-planned` with two-sided self-tests (planned green, unplanned red).

Runtime landed on 2026-12-16; the `x-planned` markers on those surfaces were removed and the drift checks run unexempted:

- Cascade `/api/competition/*` — bearer principal/scope auth (default-deny), idempotent create (principal+requestId with body digest), reservation projection without join codes or credentials, receipt passthrough, `cascade_competition_*` mapping (repo Cascade).
- Avalon competition runtime — service-hosted reservations (frozen fixture/roster/policyVersion, generation/revision/grantVersion/expiresAt echo with `creatorId`), single-operation middleware (bound checks with a shared deadline, at-most-once dispatch, stale verdicts discarded with zero engine calls, required-check absence ends `waiting`), matchId allocated and persisted before the engine handoff, `room.operation.check` and `match.settled` events with a manager-replayed persistent outbox (repo Avalon, knowledge 0013/0014).
- Reservation-surface backend error codes registered in the backend contract (RESERVATION_NOT_FOUND / GENERATION_MISMATCH / REVISION_STALE / GRANT_REVOKED / OPERATION_ID_CONFLICT / INVALID_OPERATION / INVALID_PARTICIPANTS / CAPACITY_UNAVAILABLE), plus the `creatorId` reservation echo the Cascade facade authorizes against.
- Known first-release Avalon limits: the typed-operation pipeline accepts `start` (other names answer 400 `INVALID_OPERATION` until wired), `grantVersion` stays 1 until a grant issuer exists, and participant `joined` is an upper bound (no live seat report from the hosted child).
