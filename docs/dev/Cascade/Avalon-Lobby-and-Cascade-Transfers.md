# Avalon lobby and Cascade transfers

**Prerequisite specification · 2026-12-18.** The owner approved the responsibilities below. The example payload, delivery protocol and migration sequence are proposals. The [backend contract](Cascade-Backend-v1.md) and published OpenAPI definitions still govern deployed traffic. This specification precedes the lobby host, agent preferences and [Gyllir discovery](../Armorial-RW/Specification-Draft.md#gyllir-directory-and-invitations) work.

## Responsibilities

Cascade assigns one downstream Avalon as its lobby through `default_backend_id`. An ordinary connection without an explicit destination enters this lobby. Keep its resident Avalon Helper and waiting room. A player who stays in the lobby can chat, use commands and reopen the chooser without starting a match.

| Component | Owns |
| --- | --- |
| Cascade | Public connections, authentication at proxy ingress, active session lookup, the network's backend and room directory, selection of eligible targets, and execution of transfers. It relays game messages and dialogs. |
| Lobby Avalon | Lobby state, localized messages, commands, interactive dialogs, room browsing, creation and join workflows. It asks Cascade to select a destination and displays the outcome. |
| Target Avalon | Local capacity, reservations, exact room instances, visibility, admission, permissions, seats, host grants, match lifecycle and cleanup. Its Helper runs the engine. |
| Standalone Avalon | Direct ingress, authentication, local directory and room operations, admission, and its own Gyllir registration. It runs without Cascade or MatchCoreArena. |
| Gyllir | Internet discovery across publishers, centrally assigned short codes, and Enhanced connection proofs. Cascade publishes its network. A standalone Avalon publishes itself. |
| Cascade plugins and authorized services | Optional routing policy and independent transfer requests. The MatchCoreArena (MCA) plugin owns assignment lookup and mapping. |

Cascade can run without MCA, its credentials, libraries, configuration or services. A proxy still needs a reachable downstream Avalon to admit a player to its lobby. An unavailable lobby must never silently turn an ordinary connection into a join to an unrelated server.

## Authenticate at the entry point

Both products support the same player-facing authentication functions. Select the implementation by deployment. A backend listener expects a trusted proxy. A standalone listener handles clients directly. Failed forwarding must never turn a proxied connection into a standalone one.

| Path | Authentication | Local enforcement |
| --- | --- | --- |
| Via Cascade | Cascade verifies Enhanced connections, handles native account login and claim where applicable, and gates unauthenticated traffic. | Avalon verifies the forwarded session, checks login state before chat, commands and room actions, and enforces local restrictions. Never ask for the player's password again downstream. |
| Direct to standalone Avalon | Avalon performs the same ingress duties itself, including login, claim, chat gating and Enhanced verification. | The same Avalon applies local policy and admission. No proxy identity is required or accepted from a player. |

Normal connections use native TCP. A local account login permits local actions under policy. Only a fresh Enhanced proof establishes Gyllir verification. Preserve a separate stock compatibility path. Never downgrade an unsuccessful Enhanced connection.

### Standalone native account entry

A standalone Avalon configured with native accounts or Gyllir starts in the waiting room. The configured client start policy governs subsequent matches.

A direct Avalon game listener with a configured Core account provider owns `/login`, `/claim` and `/logout`. It consumes credentials through private native input dialogs before any room command or plugin can see the reply. Assign a fresh prompt ID for each stage and consume each reply once. Block protected chat and room commands until the connection has signed in. This path does not consume or infer a Cascade session. The stock Relay flavor is a separate entry path.

The direct native entry selects the Core provider through `standaloneAccounts`. Use a dedicated Core service principal with `ops.credentials.verify`, `ops.users.claim` and `ops.rw.accounts.read`. Avalon obtains its client secret from `AVALON_STANDALONE_CORE_SECRET`. The existing Core credential verification, claim and account-status contracts apply. A claim that returns an existing account still needs the account's correct password and matching identity. Store the local game-ID-to-account link without credentials and never overwrite a link to another account. Require fresh sign-in on a new socket. Recheck account status during authenticated use. Gyllir Enhanced verification and local account authentication use separate trust paths.

### Standalone Gyllir entry

The standalone game listener implements the [v2 socket transport](../Armorial-RW/Socket-Transport-v2.md) for its own lobby. It uses the consumed profile name and a deployment-scoped native game ID for Helper registration. Raw TCP keeps the native registration identity subject to the reserved verified ID namespace. The local room and plugin admission stages apply to both routes. Standalone Avalon serves a [private lobby projection](../../api/openapi/cascade-proxy.yaml#/paths/~1api~1rw~1lobby-projection) for its configured Gyllir directory reader. Gyllir v2 statically configures the source and reserves one durable short code for its stable lobby ID and deployment. The lobby participates in discovery, [short-code resolution](../../api/openapi/armorial-rw-business.yaml#/paths/~1v1~1lobbies~1resolve) and initial proofs when the game listener and Helper are ready and the lobby is open. See the [invitation successor](../Armorial-RW/Online-Lobbies-and-Invitations.md) for room-level discovery and selection.

### Forwarding and changes during a session

Keep three facts separate. Binding the native game ID to the socket, authenticating the account and admitting the player to a room can complete at different times. For example, a stock player can finish registration before answering a login prompt. The five-second pending bind window cannot wait for that answer.

- Preserve the [existing preamble and identity JWT](Cascade-Backend-v1.md#identity-jwt). Its subject identifies the game player. It excludes account UUIDs, login state and permissions. Existing verification of structural claims alone cannot establish the origin of new account assertions.
- Use the [additive forwarded state operation](../../api/openapi/cascade-backend-v1.yaml#/paths/~1sessions~1%7BsessionID%7D~1forwarded-state) bound to the issuing Cascade, destination Avalon, session ID, effective player ID, monotonic revision and expiry. Supply the login state, verification method and locale. Use scoped player references where needed. Keep passwords, bearers, raw Core identifiers and operator grants out of the update, game packets and plugin events.
- Authenticate the sending service and bind the update to the live connection. Keep transport peer and verified client addresses separate. Never apply a player's IP sanction to the proxy's address. An unverified address cannot drive a player IP sanction.
- Propagate successful login, expiry, logout and revocation. Drop stale updates and invalidate outstanding prompts and pending actions after a session or identity change. Reject protected actions until the relevant state is current. A game UUID, cached display name or earlier room membership alone cannot authorize them.

## Commands and native dialogs

At proxy ingress Cascade handles account commands and its own authentication prompts. After login it passes lobby chat, commands and native dialogs to Avalon. In standalone mode the same transition occurs within Avalon. Keep one active prompt per connection. Bind replies to the issuing component, session, stage and prompt ID. Consume the reply once before invoking its handler. Discard delayed, duplicate and cross-stage replies. Never deliver an authentication reply to a plugin or room.

Avalon owns `/rooms`, `/goto`, `/publish`, the `new`, `list` and stay actions, and invitation input. The current room's Avalon also handles navigation back to the lobby. A reserved proxy command or plugin handles only its own registered input. Denied or malformed invocations cannot fall through to a second handler. Maintain the [command catalog](Player-Command-Catalog.json) and negotiate compatible revisions across both services. Plan explicit forwarding aliases for previous qualified command forms during migration.

Cascade opens private login and claim dialogs for the argument-free commands. Native `/logout` clears the remembered sign-in for that account, revokes outstanding entry requests and sends Avalon an anonymous forwarding revision. A hosted room connection closes when its player signs out. Enhanced logout closes the verified game socket. The Gyllir launch credential remains under the player's launcher session controls.

A lobby system host can present actions for an authorized operator, plugin or rule. The owning shell checks the initiator's grant and records both initiator and executor. Presentation grants no authority. Never elect the first lobby player automatically. The [system host specification](../Armorial-RW/Online-Lobbies-and-Invitations.md#system-host-in-the-waiting-room) defines the visible roster, moderation and audit behavior. Player-created rooms retain their creator's grant.

## Create, join and return

1. **Browse.** Avalon asks Cascade for a current view of eligible rooms. Cascade aggregates authenticated backend snapshots, excludes stale or ambiguous routes and preserves each room's owning backend and generation. Avalon controls the text and interaction. A private invitation has a separate lookup path and never appears in browse results.
2. **Create.** The lobby Avalon validates the request and asks Cascade to select a capable Avalon manager. Cascade routes the reservation request to that manager. The manager atomically reserves capacity and starts the game instance and Helper. Reconcile an uncertain outcome against the same manager and request ID before any reselection. Publish the ready route internally only after verifying its generation and reachability.
3. **Join.** A room code, list selection, plugin or authorized service can request a destination. Cascade resolves the registered backend and exact instance. The destination checks admission. Activate a newly created room only after creator admission. Avalon owns the invitation and publication workflow. In Gyllir mode the public entry point obtains the code from Gyllir. It remains stable when the creator publishes the room.
4. **Return.** On closure Avalon withdraws the route and invitations, rejects pending joins, requests return to the designated lobby and reclaims the instance. Cascade performs returns through the same transfer operation. Suppress an immediate loop back to a completed assignment.

For an entry using Gyllir, Cascade uses the [entry-scoped room invitation API](../../api/openapi/armorial-rw-business.yaml#/paths/~1v1~1room-invitations~1upsert). It registers the invitation only after Avalon confirms creator admission, keeps the same assignment when Avalon updates visibility, and retires it when it drops the exact room route. Stock lobby input resolves a code only within the publisher's entry, then follows the same room admission and transfer checks as a list selection. The invitation lease expires if Cascade loses the manager's active instance evidence.

Keep the [player room lifecycle](Cascade-Relay-Rooms-Spec.md) and competition policy independent. A hosted child binds loopback ports on the manager's machine. A remote Cascade uses the registered Avalon manager's pinned mutual TLS control endpoint. The manager binds the private game and control streams to the creating proxy certificate and the live room generation. Both streams close when the reservation ends. Local plaintext managers can continue to use their direct loopback routes.

## Transfer operation

Commands, prompts, the current Avalon, authorized plugins and external services converge on one Cascade operation. Authorized services can call Cascade directly without an online lobby plugin. Separate permission to request a transfer from permission to observe events or veto a route. Limit each caller to its permitted players, source servers, destinations and parameter namespaces. A backend normally acts on its own live sessions. Cross-server control requires an explicit service grant.

The [Cascade transfer API](../../api/openapi/cascade-proxy.yaml) defines the exact room request and caller-scoped receipt. The [Avalon admission lookup](../../api/openapi/cascade-backend-v1.yaml) provides confirmation independently of player guidance. Transfer context is delivered to the authorized target plugin before registration. The first namespace is `tournament`. The requesting plugin may subscribe to the [directed completion event](../../api/openapi/cascade-plugin-v1.yaml). Missed events can be reconciled by receipt lookup.

### Example request

An authorized plugin moves a player from the lobby to an existing instance of room R17. The caller's identity comes from service authentication. The example uses illustrative identifiers.

```json
{
  "requestId": "move-902",
  "sourceSessionId": "a87f320e-d62b-49aa-804e-c7afbad59228",
  "targetBackendId": "avalon-b",
  "room": {
    "code": "R17",
    "createdAt": "2026-12-18T04:00:00Z"
  },
  "extensions": {
    "tournament": {
      "fixture": "round-3",
      "team": "red"
    }
  }
}
```

A server-only transfer omits `room`. If a caller supplies just a room number, resolve and freeze its exact instance before redirecting. Use registered backend identifiers. Reject arbitrary network addresses. A service that starts from a scoped player reference must resolve a single current session and pin it for the request. A delayed request cannot follow the player into a replacement session.

Validate extension ownership, supported schema and size before dispatch. Deliver each namespace only to its authorized receiver. An extension can suggest a team but cannot confer admission, operator status or a host grant. Store parameters server-side. Carry only a short-lived opaque handoff ticket in the client reconnect selector. Redact tickets and private parameters in logs.

### Lifecycle and results

| State | Evidence and action |
| --- | --- |
| Requested | Authenticate the caller and resolve the source session. Deduplicate by caller and request ID. Identical retries return the same receipt. Changed input conflicts. |
| Accepted | Cascade confirms the current player, route, generation, policy and target readiness. Allow one transfer in flight per player session. Recheck after asynchronous decisions. |
| Redirected | Cascade writes native packet 178 pointing to its own public ingress. Preserve the original session reference for correlation across the expected disconnect. |
| Bound | On reconnect validate ticket, expiry, player, destination, generation and connection mode. Consume the ticket once. Bind the fresh target session and deliver the authorized parameters over the trusted service channel before room actions. |
| Admitted | Target Avalon confirms the expected player in the exact room after engine, local and plugin checks. Only this result completes the transfer successfully. |
| Rejected, failed or expired | Return a stable reason to the caller, clear pending state and reconcile reservations. A delayed success from an obsolete attempt cannot replace the current result. |

Expose a receipt lookup for uncertain responses and a completion notification keyed by request ID. Preserve the existing `player.routed` meaning of packet written. A separate admission result must work independently of whether a player sees guidance. Before redirection, failures leave a connected player in place. After redirection, report failure explicitly and offer a bounded return to the lobby when possible. Never count that return as arrival at the requested room.

For Enhanced transfers repeat socket verification against the previous authorized attempt and preserve the native server UUID compatibility check. A hosted child can use the existing public game port for the repeated proof. Its exact destination remains in Cascade's transfer record and is checked against the Avalon manager's reservation. Only the confirmed creator admission activates the room. Authorized service requests address a live hosted child by its registered backend ID and may pin its room generation. A hosted child inherits the native server UUID observed at the source lobby when its manager supports entry identity binding, even if that manager serves a different native UUID. Cascade checks the child’s live handshake against the reservation. Native account sessions must match their original player binding on reconnect. When a fixed downstream Avalon accepts native handoffs for an entry, configure its Helper with that entry's native server UUID. Provision the shared identity on a new downstream before exposing its routes. Independently exposed Avalons keep their own identities. Do not infer continuity from a ticket or a nickname alone. Update the injector's accepted selector forms and Cascade's ingress checks together before using a new selector.

## Matchmaking belongs to a Cascade plugin

Retain automatic assignment lookup after authenticated lobby arrival. Move the MCA client, query credentials, target mapping, timeout, retry policy and assignment interpretation into a separately deployable Cascade plugin. The core exposes generic session events, directory lookup, transfer requests and receipts. Its build and startup must succeed with the MCA module, configuration and service absent.

- Trigger once when both account authentication and lobby admission are confirmed, in either order. Ignore stale responses, transfer arrivals and returns already handled for the same assignment. A manual transfer and a late assignment compete for the same in-flight slot.
- The plugin resolves the assignment's target through the Cascade directory and requests a transfer. Absence, timeout or an unknown target leaves an otherwise connected player in the lobby. The destination still verifies the player's eligibility for that room.
- The plugin uses the [OPS-only RW assignment API](../../api/openapi/matchcorearena-business.yaml#/paths/~1api~1rw~1matchmaking~1assignment~1%7BcoreUuid%7D) and passes the Core account UUID from the authenticated arrival. MCA resolves that account to the existing matchmaking participant UID.
- Migrate existing MCA-enabled deployments with the plugin installed, granted and active by default. Hand over the trigger once. Avoid duplicate queries from the old built-in and the plugin. Losing the plugin must leave ordinary Cascade routing available.

The separately built `MCA-Cascade/cmd/mca-cascade` process negotiates `player.lobby_ready`. Its signed acknowledgement queues the assignment lookup. The plugin submits the received session and arrival reference with the mapped backend and assignment room. Cascade resolves the current room generation, consults `player.route` vetoes, and emits `player.routed` only after redirect. The routed observation contains the public endpoint. The receipt independently records the admission outcome.

The plugin configuration binds `pluginId` to the Cascade manifest grant and transfer principal, `proxyId` to the sending Cascade, `cascadeURL` and `mcaURL` to the two services, and `targets` to the MCA join target-to-backend mapping. `listen` is the signed callback listener and `timeoutMS` sets the assignment query deadline. Give the plugin its HMAC key through `MCA_CASCADE_SIGNING_KEY`, its MCA OPS credential through `MCA_CASCADE_ASSIGNMENT_TOKEN`, and its scoped Cascade bearer through `MCA_CASCADE_TRANSFER_TOKEN`.

In `Plugins.json` the recipient has `lobbyReady: true` and the matching `transferPrincipal`. The dedicated `transfer_tokens` entry uses `lobby_arrivals: true` with `request` scope and restricted `sources` and `targets`. A deployment with legacy matchmaking enabled must migrate the old endpoint, credential, timeout and target mapping into the plugin and retire `mca.enabled` and `RWGIN_MCA_ENABLED` at cutover. A stale enabled legacy setting fails configuration validation. Ordinary Cascade deployments require no matchmaking configuration.

## Design references and migration

| Reference | Application to RW |
| --- | --- |
| [Velocity modern forwarding](https://docs.papermc.io/velocity/player-information-forwarding/) and [Paper's integrity check](https://github.com/PaperMC/Paper/blob/2e86cf03f6fbeb79bed754f70d06abdfcfc0b3f3/paper-server/src/main/java/com/destroystokyo/paper/proxy/VelocityProxy.java#L40-L70) | Authenticate at ingress and verify forwarded identity before use. RW also needs updates after native registration because login can occur later. |
| [Paper login validation](https://github.com/PaperMC/Paper/blob/2e86cf03f6fbeb79bed754f70d06abdfcfc0b3f3/paper-api/src/main/java/io/papermc/paper/event/connection/PlayerConnectionValidateLoginEvent.java#L12-L24) | Keep target policy authoritative through final admission. |
| [Velocity connection request](https://github.com/PaperMC/Velocity/blob/843a47e2a38325309cd66133149fc9a984f76bb8/proxy/src/main/java/com/velocitypowered/proxy/connection/client/ConnectedPlayer.java#L1443-L1496) and [transition handler](https://github.com/PaperMC/Velocity/blob/843a47e2a38325309cd66133149fc9a984f76bb8/proxy/src/main/java/com/velocitypowered/proxy/connection/backend/TransitionSessionHandler.java#L91-L158) | Serialize requests and distinguish redirection from arrival. RW reconnects the client and must correlate two sockets. |
| [Paper plugin messaging](https://docs.papermc.io/paper/dev/plugin-messaging/) and [Velocity message handling](https://docs.papermc.io/velocity/dev/plugin-messaging/) | Retain backend-initiated transfers. Use authenticated service requests so external callers can act independently of game packets. |

Before implementation, specify the additive interfaces in [Cascade proxy](../../api/openapi/cascade-proxy.yaml), [Avalon backend](../../api/openapi/cascade-backend-v1.yaml), [Cascade plugins](../../api/openapi/cascade-plugin-v1.yaml) and [Avalon plugins](../../api/openapi/avalon-plugin-v1.yaml). Existing callback contracts do not authorize calls in the reverse direction. Specify service scopes, event and receipt schemas, size limits, deadlines and registered errors there.

Negotiate capabilities first. Move prompt ownership and command registration together for each compatible deployment. Existing sessions finish with their original owner. New sessions have one owner for each phase. Drain outstanding transfers and reservations before reverting ownership. Keep current wire semantics for existing consumers.

## Acceptance

| Exercise | Required observation |
| --- | --- |
| Cascade without MCA | Launch with no MCA dependency. Enter the designated Avalon with its resident Helper, stay, reopen the chooser, create, join, publish, close and return. No MCA requests occur. |
| Standalone Avalon | Stop Cascade and MCA. Verify native login and claim, chat gating, Gyllir publication, code resolution and Enhanced proof directly with Avalon. |
| Proxy authentication | Login once. Exercise delayed login, duplicate prompts, a stale reply across phases, logout, replay and wrong destination. No credentials reach lobby handlers or plugins. Local bans still apply. |
| Two managers | Race the last slot, lose a reservation reply, replace a room under the same number and disconnect the creator. Confirm one reservation, correct cleanup and no stale admission. |
| Independent callers | Exercise command, dialog, Avalon plugin, Cascade plugin and direct external request. Confirm delivery of allowed parameters only. Reject wrong scopes and expired or reused tickets. |
| Competing requests | Race automatic assignment against manual navigation and an external transfer. Observe one winner, one redirect and one confirmed target membership. Reject obsolete results. |
| Failure after redirect | Deny admission at the destination or disconnect before seating. The receipt cannot report success. Check recovery and absence of transfer loops in Normal, Enhanced and stock compatibility paths. |

## Implementation and handoff · 2026-12-19

Production runs [Avalon `3657a64`](https://github.com/CoreMatch/Avalon/commit/3657a64) and [Cascade `233ee1a`](https://github.com/CoreMatch/Cascade/commit/233ee1a). Grail deliveries `ci-c858e17782cbadc7498846728434add2a4d5c5b9` and `ci-9d494f13f97e84e34c39b1e7349b3bfedc035362` passed health and smoke checks. Two stock build 176 clients used the production public entry to sign in, reopen the Avalon chooser, create and publish a room, join by code and return to the designated lobby after the creator disconnected. The guest was denied publication and the retired invitation was rejected. Gyllir still resolved the stable lobby code `W5856` to the Normal endpoint and advertised Enhanced separately. Temporary production accounts were removed after verification.

| Area | Implemented and verified |
| --- | --- |
| Lobby and room ownership | The designated Avalon and its resident Helper own the waiting room and chooser. Cascade aggregates eligible routes and performs the handoff. The hosted Avalon authorizes `/publish` for the admitted creator, and the manager checks the exact active generation before changing visibility. The private code survives publication and expires on closure. |
| Standalone Avalon | With Cascade and MCA absent, a real standalone Avalon and its Helper passed native account claim, login, chat gating and logout. The bundled build 176 JVM and injector joined directly using a Gyllir short code and a consumed Enhanced proof. |
| Exact transfers | The scoped service API resolves a live source session and an exact room generation. Receipt success follows the target's independent admission confirmation. Real stock clients covered an admitted external transfer and a rejected transfer, then returned to the lobby using the recovery guidance. The rejected attempt stayed failed. |
| Multiple managers | Two real local managers competed for the final slot. Losing a reservation response reused the same request and reservation. A manager test also reused the same room number with a different generation and rejected obsolete access. |
| Cross-host routes | Cascade and the second Avalon manager ran in separate network namespaces. Two real stock clients created and used the remote child through the manager's pinned TLS streams. A different trusted certificate and a stale generation were refused. Closure terminated existing streams and made the old route unavailable. Production was regressed through its existing public entry. The isolated test supplied the second manager. |
| Admitted-room navigation | A real build 176 client entered a target Avalon room, reopened `/rooms` in that Avalon, selected the designated lobby and returned to its chooser without another redirect. Production repeated the flow through a hosted room, and the isolated two-manager run returned across managers. Cascade still performs the transfer while the room Avalon owns validation and interaction. |
| Avalon plugin callers | A signed `player.join` event triggered a scoped request using the event’s game player ID. The authorized destination plugin acknowledged the exact `tournament` context once before admission. The receipt matched the context’s room generation. The room code in an Avalon plugin event belongs to the engine. The transfer uses Cascade’s registered backend and generation. |
| Automatic assignment | The real signed [MCA-Cascade plugin `cb9b53f`](https://github.com/CoreMatch/MCA-Cascade/commit/cb9b53f) ran against a fixture assignment endpoint. Automatic assignment, player `/goto` and an external request competed for the same admitted source. One redirect and one target seat resulted, and the losing service request conflicted. The target arrival triggered no additional assignment. |
| Enhanced transfer denial | Real Gyllir, Cascade, two Avalons and the bundled modified client exercised a target that advertised a different native identity from the authorized route. The client consumed a fresh handoff proof, received Enhanced lobby recovery guidance and kept a failed receipt. A fresh Enhanced lobby selection consumed a new proof and restored membership with no further redirect. |
| Gyllir-only matchmaking | The MCA assignment client accepts only a compact Core account UUID and rejects Gyllir profile IDs, placeholder IDs and all-zero IDs before issuing HTTP. A Gyllir-only arrival therefore leaves the player in the lobby and does not infer an account binding. Supporting automatic assignment for an unlinked profile would require a separately authorized account-resolution contract. |
| Proxy authentication | A connection-level acceptance test exercised one live dialog sequence through delayed login, duplicate and cross-stage replies, prompt replacement, successful sign-in, logout and replay. Every authentication reply remained at ingress, credentials were absent from session state after use, stale replies could not change the stage, and prohibited chat was gated. A second contract test rejected updates addressed to another destination. Avalon's connection test proved forwarded sanctions never use the proxy peer address. |

### Remaining implementation and verification

- Complete the real-client failure matrix for a modified client in Gyllir Normal mode. Destination disconnect before admission now reports mode-specific lobby guidance, records one failed transfer, rejects obsolete admission and is covered for native and Enhanced guidance. Verify the Gyllir Normal presentation and absence of a native reconnect loop with the bundled client.
- Decide whether automatic matchmaking must cover Gyllir-only profiles. The current behavior is deliberate and verified: without an explicit authorized resolution contract, those arrivals stay in the lobby and no Core account is inferred or added to native packets or general plugin events.
- Where a production deployment adds a remote room manager, register its pinned TLS endpoints and verify the same public create, join and return flow through that deployment. The tunnel requires no new feature flag. Keep this spec's acceptance rows open until the corresponding checks have passed.
