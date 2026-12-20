# Online RW lobbies, profile startup and Gyllir invitations

> **Status note · 2026-12-20.** SamuelClient v0.4.0 is the sole released desktop launcher and RW provider. Where this specification says "both providers", "launcher and Arena profile creation" or "the normally installed launcher", read SamuelClient only: the standalone launcher is withdrawn and MatchCore Arena Client no longer launches or profiles Rusted Warfare. The target behaviors, contracts and acceptance below remain in force.

**Follow-up specification · 2026-12-18 · target behavior for desktop build 176.** This document follows [Avalon lobby and Cascade transfers](../Cascade/Avalon-Lobby-and-Cascade-Transfers.md). It defines the release across Armorial-Gyllir, RW launch providers, RW-Mod-Injector, Cascade, Avalon and Avalon Helper. The behaviors below apply by default to their respective entry points. Protocol revisions, message shapes and numeric limits proposed here are design inputs for implementation. The [published HTTP contract](../../api/openapi/armorial-rw-business.yaml), [backend v1](../Cascade/Cascade-Backend-v1.md) and [socket v2](Socket-Transport-v2.md) continue to govern existing peers. This document makes no claim of deployment.

## Scope and authority

Follow the [independent Gyllir authority decision](https://github.com/CoreMatch/Armorial-Gyllir/blob/main/knowledge/0001-independent-rw-authority.md). Each participating client and public server selects the same issuer independently. Gyllir owns online profiles, the internet directory, invitation allocation and Enhanced proofs. Cascade owns the directory and target selection inside its network. Avalon owns lobby interaction, room creation, admission and local rules. Keep these boundaries even when one machine runs every process.

| Entry | Authentication and routing | Presentation and execution |
| --- | --- | --- |
| Cascade with downstream Avalon | Cascade authenticates ingress, forwards verified session changes, selects a backend and executes transfers. Only Cascade publishes the network. | The designated Avalon runs the waiting room with its resident Helper. Each destination Avalon controls its own seats, rules and host grants. |
| Standalone Avalon | Avalon handles direct login, claim, chat gating, verification, local selection and publication itself. | Use the same lobby, room, moderation and invitation behavior without a proxy. A standalone match room keeps its own host policy. |
| Independent Original client | Stock compatibility ingress retains local authentication and native TCP. No online bearer, issuer selection or verified profile is inferred. | Native roster, private invitation message and local lobby prompt. No interception of stock Direct Join. |

Normal remains the default online mode and uses native game TCP. Enhanced verifies each connection. Neither depends on MatchCoreArena. Assignment lookup belongs exclusively to a Cascade plugin. Authorized services may request a transfer directly under the prerequisite. Their requests cannot grant admission or a host role. Keep the proxy operational without MCA configuration, credentials or libraries.

## System host in the waiting room

### Role and lifetime

Bind one system actor to each active default waiting-room generation. Select that role explicitly from the designated lobby and room identity. A child process can inherit a lobby flag. That flag, slot zero, absence of a creator or the first connection alone cannot select this behavior. At startup establish the actor before admitting humans. Rebuild its presentation after a Helper restart. On reassignment retire the old generation, cancel pending actions against it and create the new actor before advertising readiness.

Avalon owns the actor. It has a server-controlled localized display name and a stable internal reference within the generation. Reserve its visible label against impersonation in that roster. It has no socket, account, UUID used for admission, reconnect token, engine team, simulation participant, capacity reservation or plugin player session. Exclude it from occupancy, player queries, readiness, team balance, vote counts, match records and empty-room cleanup. Keep the real waiting-room Helper and its existing capacity. Ten available human seats remain ten.

Disable automatic first-player administration and succession in the waiting room, including reconnect and leave paths. Disable slot-zero host inference in Helper exports for this role. Keep explicit operator privileges in the shells. Never send an ordinary lobby player a host grant because they joined first, are an operator or share the actor's label. A player-created room still grants the authenticated creator its remote host panel, closes on creator departure and follows the [one-match lifecycle](../Cascade/Cascade-Relay-Rooms-Spec.md).

### Native presentation

1. Supply the room role, generation and actor label to Helper through a negotiated trusted capability. Expose the role separately from human administrator flags. Require a matching generation before emitting a roster.
2. In the waiting-state `TEAM_LIST` (115) writer preserve the recipient slot, real player indices, compression, versioned fields and trailing room settings. Clear human HOST indicators for the waiting room. Append one presentation-only record after the real slot range, including when all real slots are occupied. Use the native host marker and a valid native ping representation. Keep the index stable across ordinary joins and departures. Never create a corresponding engine player or send a become-server packet.
3. Keep the `SERVER_INFO` host panel grant independent of the roster marker. Deny actions that reference the synthetic index or attempt to move, kick, reconnect as, command or replace the actor. Resolve human targets from current server-side identities. Reject stale indices. Disable match start and team manipulation in the waiting room.
4. Keep the build 176 ceiling of 100 serialized slots. Where the serialized range already reaches that ceiling, reuse an empty display position if available. At saturation preserve every human and omit the extra row for stock peers. Show the host in system feedback and use a separate UI row on capable clients in this case. Never send 101 slots, remap a human or reduce real admission capacity. Advertise whether the native row is present to prevent duplicates.
5. On a room change discard the old roster and presentation metadata. A reconnect must initialize the native player table. If a path reuses the table, explicitly clear the synthetic record before the first target roster. Never include it in a match, replay or save.

**Implementation evidence.** Helper's `PlayerConnectX.kt` already rewrites both packet types. Review `GoBridge.kt` host inference and Avalon's `playermanage.go` and `room/event.go` auto-admin paths together. In an isolated bundled JVM, build 176 accepted 11 and 100 slots, rejected 101 and formatted a marked entry as `42 (HOST)`. Receiving a smaller count alone left the larger table allocated. The connection reset cleared the synthetic entry before later initialization of game assets failed in the probe. This evidence covers individual engine methods. Full packet rendering, transitions and saturation still require client tests.

### Moderation

Every accepted lobby management operation, including kick, ban, unban, mute, restrictions and their reversals, uses the same actor. Cover native requests, commands, console, plugins, authorized services and automated rules. Authentication failures before lobby admission, network failures and routine transfers retain their actual causes. Keep management of other rooms subject to their own policy.

| Phase | Required behavior |
| --- | --- |
| Authorize | The shell owning the action authenticates the initiator and checks the existing grant, scope, current session and target. A plugin or service acts under its own delegated scope. Downstream enforcement may deny the request. Never use the system actor as a source of permissions. |
| Dispatch | Correlate one action ID with initiator, executor, scope, room generation, target identity, sanction, reason and duration. Bind online actions to the current target session. Bind offline reversals to the stored sanction. Recheck after asynchronous hooks. Reject conflicting replays. |
| Enforce | The owning shell applies the sanction once and invokes the corresponding real enforcement path. Persist a ban before disconnecting. A proxy-wide sanction is enforced at ingress. A local sanction stays local. Use the trusted client address for an IP sanction. If absent, reject the IP operation and never substitute the proxy peer. |
| Present | Attribute the native action notice and applicable disconnect reason to the system host. Use server-generated output with escaped text. Preserve private reasons and the existing audience policy. A client chat message cannot trigger an action. |
| Audit | Record the real initiator and system executor, authority, action ID, target reference, scope, result and time, including denied attempts and partial failures. Restrict that record to authorized readers. Return the original outcome on a retry. Reconcile a persisted sanction if disconnect failed. Never announce an unconfirmed success. |

## Online profile startup

### Lossless names

Use one name validator for both launcher and Arena profile creation, rename and selection, Gyllir grant checks and agent preflight. Keep existing Unicode validity, control-character and edge-whitespace checks. Count UTF-16 code units as Java does. Require 2 through 20 inclusive and exact equality after both the build 176 multiplayer input transformation and registration sanitizer. In particular reject ASCII spaces, leading periods and leading hyphens. Never trim, replace, truncate or transliterate a submitted name silently. Apply the same checks to decoded preference values. Keep directory label rules separate.

| Input | Expected result |
| --- | --- |
| `玩家`, `A-B`, `A.B`, `星🐬` | Unchanged and eligible. A supplementary character contributes two UTF-16 units. |
| `A`, 21 ASCII letters, 19 ASCII letters followed by one supplementary character | Length rejection. |
| `A B`, `.Pilot`, `-Pilot`, leading or trailing whitespace | Reject and explain the change RW would make. |

Keep incompatible existing profiles visible to their owner and editable through both providers. Mark the reason and open rename for the selected profile before granting a new online launch. Preserve its UUID, ownership, default selection and history. Cancellation leaves the profile unchanged and stops that launch. Never select a sibling automatically. Allow unrelated valid profiles to launch. A stale provider or direct injector cannot bypass validation. Keep the current read representation able to decode historical names. Version the stricter write and grant behavior before enforcement. An OpenAPI character count alone cannot express the Java limit.

### Before game main

Follow [credential input v1](Credential-Input-v1.md) for all launch providers. Keep its six-field frame and trusted root. The agent must complete these steps synchronously during `premain`.

1. Validate the online launch with the configured issuer, checking origin, expiry, build, selected profile and launch binding. Retain the validated `data.selected_profile.id` and `.name` alongside the deadline. Reject a missing, zero, malformed or different ID and any incompatible name before opening preferences. Never take the authoritative name from launcher arguments or cached local text.
2. Select the separate file by installation, issuer and immutable profile ID. Prevent path aliasing to Original or another profile. Serialize concurrent use of the same writable profile or report the conflict before mutation. On first use inherit ordinary options and key bindings from Original when present. Use stock defaults for a clean installation. Keep Original untouched even during startup, failure and recovery.
3. Parse native escaping and the settings section. Reject corrupt or ambiguous identity entries. Insert missing values or replace differing ones only. Set `lastNetworkPlayerName` to the exact name and `networkClientId` to the same 128 bits rendered as a lowercase hyphenated UUID. Preserve unrelated settings. Avoid a write if equal. Stage changes in the same directory, verify the decoded values, atomically replace and read back. Retain a recoverable last good file on interruption.
4. Install and verify the settings load, save, machine-change and registration hooks before readiness. Redirect all online preferences I/O. A stale `networkClientIdMachineKey` must never rotate the selected UUID. Keep machine data local and leave `networkServerId` under native control. Make the online nickname field read-only, including focus loss, paste and alternate save paths. Enforce the same values in memory on first join and reconnect. Other options remain editable.
5. Emit the existing readiness line once and then enter RW main. On validation, isolation, parsing, write or hook failure, show a localized actionable reason, release resources and stop before readiness and main. Never fall through to Original. Store no bearer, challenge or machine identifier in diagnostics. Never persist online credentials in RW settings.

Pin the validated identity for the run. On detecting a changed canonical binding, require a new launch before another online connection. A rename on the next launch updates the same file. A disabled or revoked profile cannot obtain a fresh proof. Normal TCP cannot attest to online profile ownership or enforce remote revocation by itself. The native digest still uses the selected client UUID and the native server UUID. Keep Enhanced's issuer- and deployment-scoped effective identity distinct from that digest and from local account login.

**Implementation evidence · 2026-12-20.** Lossless name checks ship in Gyllir `8022970`, SamuelClient `f93d8fb` and RW-Mod-Injector `00ec3e0`. The injector's premain validates the launch's `selected_profile`, installs and verifies the build 176 hooks before touching game classes, creates the per-installation, per-issuer and per-profile preferences file, and stops before readiness on any failure. A real bundled build 176 JVM probe (`scripts/probe-preferences.sh`) verified on Linux that the isolated file loaded with the canonical name and profile UUID, Original stayed byte-identical, a stale machine key did not rotate the UUID, unrelated settings survived a native save, and the nickname field stayed read-only with edited values reverted on alternate save paths. Self-tests cover Unicode, supplementary-character lengths, edge whitespace, missing identity insertion, duplicate entries, locking and recovery backups. This covers the profile startup slice only; full release acceptance remains open.

## Gyllir directory and code authority

### Registration and ownership

One public entry represents a Cascade deployment or a standalone Avalon. A downstream Avalon sends inventory and state changes to its Cascade only. The publisher exposes the reachable game ingress and holds the authority to translate public destination references into trusted internal bindings. Never register a downstream port, child loopback address, service URL, operator secret or reservation handle as a public route.

Authenticate the publisher as a service scoped to the issuer, deployment, publisher type, permitted stable lobby IDs and allowed public endpoints. Validate DNS names, ports, advertised capabilities and build against that grant. Publication, Enhanced verification and transfer initiation are separate permissions. Reject an unrecognized endpoint or a publisher attempting to replace another owner's registration. Credential rotation preserves the authorized owner. Revocation immediately removes eligibility and invalidates pending selections. Gyllir never fetches arbitrary publisher-supplied URLs.

| Record | Key and lifetime | Required state |
| --- | --- | --- |
| Publisher | Issuer and deployment, durable through restarts | Principal binding, kind, approved endpoints, current writer epoch, health and last accepted revision |
| Lobby | Issuer, publisher and stable public lobby ID | Durable code reservation, current route generation, localized label, endpoint, build, mode and lease |
| Room | Publisher, opaque destination ID and unique room generation | Parent public entry, exact route binding held by publisher, access policy, live state and renewable code lease |
| Selection | Random opaque reference for one resolved join | Issuer, publisher, destination, generation, route revision, endpoint, mode, build, source, expiry and consumption state |
| Transfer | Prerequisite's server-side request and ticket | Source session, actor, player, target instance, authorized parameters, mode, deadline and final outcome |

A new writer obtains a higher epoch through an authenticated takeover. Fence the previous writer. Accept monotonic revisions within an epoch. Equal revision and identical content return the original result. Reject changed content at the same revision. Keep withdrawal tombstones so delayed heartbeats cannot resurrect a closed generation. On restart reconcile against the authoritative live inventory before accepting joins. A partial or failed inventory read cannot delete an unrelated publisher's entries.

### Allocation, renewal and expiry

- Accept exactly one ASCII letter and four ASCII digits. Trim surrounding whitespace and uppercase the ASCII letter. Preserve leading zeros. Allocate uniformly from the issuer's available pool of 260,000 values. Publishers cannot supply a preferred code. Enforce unique ownership of each code and one active code per destination transactionally across replicas. Retry collisions within a bounded budget, then report unavailability. Never evict an existing assignment.
- A lobby code belongs to the stable public lobby ID. Keep its durable reservation across lease expiry, restarts, address changes under the same authority and replacement of the downstream lobby. While offline it cannot resolve. On rebinding, invalidate old selections and require a fresh registration before the same text resolves to the new generation. Decommission explicitly before releasing the reservation.
- A room code belongs to one generation. A repeated request for that live generation returns the existing assignment. A visibility change preserves it. Closing, disabling external access or losing the authoritative instance invalidates it. During a temporary outage suspend resolution. A verified renewal of the same generation may reclaim its reserved code before retirement. A recreated room must obtain a new assignment.
- Proposed timing uses a 5-second heartbeat and a 15-second freshness deadline measured by Gyllir, with immediate withdrawal on explicit closure. Treat the deadline as exclusive. A route is usable only while the publisher, destination and underlying route evidence are all fresh. Never extend stale backend evidence by sending a healthy proxy heartbeat.
- Proposed reuse policy quarantines retired codes for at least 24 hours and beyond the last outstanding lease, cache, proof, selection and transfer deadline. Exclude the last code for a reused slot on its next generation. A finite short code can eventually be reassigned. Never treat a saved string as permanent proof of a room's identity. Show the freshly resolved destination before dialing and bind every issued selection to the exact generation.
- Persist ownership, epoch, assignments, expiry, quarantine and consumption consistently. Use server time and atomic comparisons for races. Loss of authoritative state stops new allocation and resolution until reconciled. No locally minted substitute, official fallback or second active allocator is permitted.

### Public visibility and admission

| Destination | Internet list | Code lookup | Additional checks |
| --- | --- | --- | --- |
| Healthy public lobby | Yes | Yes | Current lobby route accepts new arrivals |
| Newly admitted creator's room | No | Yes after registration | Confirm the creator is seated first |
| Published player room | Yes | Yes, unchanged code | Current host has successfully published |
| Delegated room | Only `code-and-lobby` | `code-only` or `code-and-lobby` | Explicit access policy and exact instance binding |
| Disabled, missing delegated policy, closing or retired | No | No | Invalidate pending joins |
| Full, stale, incompatible or no longer joinable | No eligible row | No new join | Keep reservation according to its lifecycle |

Use [exact-room binding](../Cascade/Cascade-Backend-v1.md#exact-room-binding-for-publication), including the expected room code and creation time or an equally strong negotiated generation. Reject ambiguity, missing instance support or a route that only reaches a generic backend. Keep the backend's internal room code separate from the public invitation. Evaluate lobby fullness separately from child-room eligibility. A full waiting room cannot prevent a direct join to an open child through a healthy ingress. A failed ingress prevents all routes through it.

Respect `chatDiscoverable` separately for in-game browsing. Exclude private player rooms from every browse, count, search, autocomplete and page result. Never expose a code in anonymous internet rows. A host's `/publish` request changes the same live instance. Recheck ownership, generation and authorization at commit. Report success only after Gyllir acknowledges the listing and Avalon confirms its state. On an uncertain result reconcile by request ID. Do not allocate a new code or report the room private until withdrawal is confirmed. On a visibility reduction immediately reject joins from stale public selections even if the code path remains allowed.

### Service operations for the next contract revision

These are logical operations and field requirements for the versioned OpenAPI work. Existing paths retain their published schemas. Apply the unified business response envelope with `data` on success and `meta.request_id` for tracing. Reject unknown privileged fields, malformed IDs, conflicting duplicates and oversized input. All service writes are authenticated and idempotent by principal and request ID. Keep codes and selection handles out of URLs, analytics and access logs.

| Operation | Caller and input | Result |
| --- | --- | --- |
| Register or resume | Level 2 publisher, deployment, public lobby ID, endpoint, supported protocol revisions, build and mode | Authorized writer epoch, reservation, deadline and renewal interval |
| Upsert or renew | Level 2 publisher, epoch, revision, destination, generation, state, capacity, occupancy, access, label, route revision and evidence age | Accepted revision, expiry and private active assignment for the owner where applicable |
| Withdraw or reconcile | Level 2 owner, epoch, identity, generation and expected revision | Terminal or suspended state, authoritative accepted revision and outstanding owned records for recovery |
| Browse | Level 0, build, supported capabilities and optional opaque cursor | Issuer, observation time, expiry, snapshot ID, eligible rows and next cursor |
| Select public row | Level 0, snapshot, row ID, observed generation, mode, endpoint and build | Fresh matching destination and single-use selection or stale result |
| Resolve invitation | Level 0 online adapter with code and build, or Level 2 entry with authenticated publisher scope for stock input | Eligible destination and selection. The scoped variant returns no foreign result or owner information |
| Bind selection | Level 2 designated entry, opaque selection, actual endpoint, connection mode and request correlation | Atomically claimed exact destination for this connection only. No identity grant |
| Prove Enhanced destination | Scoped verifier registration and consumption plus the existing launch credential on client approval only | Fresh socket-bound approval for the selected destination or authorized transfer |

The last operation preserves the [existing credential audiences](Credential-Input-v1.md). A level 1 human bearer cannot substitute for a launch or service credential. Use the [registered errors](../../api/error-codes.md) for invalid input (`rw_request_invalid`), authorization (`rw_auth_refused`), unavailable selection (`rw_selection_invalid`), expired or conflicting attempts (`rw_attempt_expired`, `rw_attempt_conflict`) and unavailable dependencies (`rw_dependency_unavailable`). Use localized UI detail where safe. Throttle repeated misses by source, publisher and session where available. Bound concurrent lookups and outstanding handles. Do not reveal a foreign or private room through distinct missing-code responses. A short code is discoverable by guessing and provides no security guarantee beyond unlisted discovery. Retain bans, passwords, plugin policy and all admission checks.

### Native internet list

Refresh on Multiplayer open, explicit Refresh and page navigation. Keep a bounded snapshot with stable ordering and a unique destination tie-breaker. Proposed limits are 64 rows and 64 KiB per page. Bind each cursor to the issuer, snapshot, filters and expiry. Restart refresh on expiry. Never silently truncate a deployment to the first page. Keep the existing 15 UTF-16 unit label bound and encode row text safely for the native list. Include an opaque row ID, kind, public server label, destination label, generation, public host and port, occupancy, capacity, game build, mode and supported transport revision. Exclude player data, internal IDs and private routes.

Apply only the latest refresh on the UI thread. Preserve independent LAN rows. Remove managed rows on failure and distinguish a valid empty list from an unavailable authority. A partial failure removes affected destinations only. Bind selection to the row identity even when rooms share a host, port or title. Revalidate on confirmation. A stale row cannot silently redirect to another generation. The v1 lobby-only projection stays available to existing readers with its original size, schema and filtering rules.

**Implementation evidence · 2026-12-20.** The Gyllir 0.8.0 contract and backend slice are implemented. Gyllir `f8c9e35` implements the ten publisher directory, selection and v3 destination operations and `d9e430e` adds their integration, concurrency and contract tests; Armorial-Core `b49cd0c` registers the `rw_selection_bind` service scope with the existing resource-bound scopes. The implementation reuses `rw_lobby_codes`, `rw_attempts`, `rw_launches`, `rw_tokens` and the shared transaction lock, and adds publisher, destination, selection, directory snapshot, v3 attempt and bounded idempotency tables with schema initialization. On Linux with Go 1.26.4 and a fresh disposable MariaDB 12.3.2 database (`ARMORIAL_RW_TEST_DSN`), `go build ./...`, `go vet ./...` and `go test -race -count=1 ./...` passed, covering publisher takeover/fencing, monotonic revisions, equal-revision idempotency and conflict, request-id replay and retention, withdrawal tombstones/reconciliation, 24-hour code quarantine and non-reuse, visibility and capability filtering, browse pagination and cursors, single-use selection binding races, v3 attempt registration/approval/consumption, pending 202 responses, profile-once consumption, v2 transfer fallback, expiry and launch revocation; the existing v1/v2 integration tests passed on the same fresh database. The OpenAPI validity, business API drift, field and consumer URL checks passed. This covers the Gyllir service contract and backend slice only. Cascade, Avalon and RW-Mod-Injector v3 integration, native internet-list client work, the waiting-room system host, Helper v5 and full release acceptance remain open and were not exercised against a deployed target environment.

**Implementation evidence · 2026-12-20 (Cascade publisher and RW-Mod-Injector client slice).** Cascade `f778458` registers and renews itself with the Gyllir publisher endpoints using a 5 s heartbeat, epoch fencing, monotonic revisions, request-id retry state, tombstones and immediate withdrawal on hosted-room closure, publishing the default lobby and hosted-room destinations with the three-state access policy and a stable public lobby identity. It binds Normal `~sel~` references through `/v1/selections/bind`, implements the v3 Enhanced hello/challenge/ready stages with listener/entry/selection/transfer checks, and negotiates/strips `session_invitation_state_v1` while emitting packet type `3998` to capable clients and a single private code message per assignment to stock clients. RW-Mod-Injector `9d7e1ba` pages `/v1/directory/browse` with snapshot/expiry/64-row validation, selects rows through `/v1/directory/select`, resolves Direct Join codes through `/v1/invitations/resolve`, negotiates Normal/v2/v3 selection dialing, consumes packet type `3998` into one localized line in `Multiplayer.refreshUI`, and blocks the official master-server surface in Gyllir mode. `go build ./...`, `go vet ./...` and `go test -run '^$' ./...` passed in Cascade; the injector compiled against the CI stub classpath with `javac --release 8` and its self-test sources compiled. Full tests, real-client and target-environment acceptance remain open.

**Implementation evidence · 2026-12-20 (Gyllir 0.8.2 contract alignment).** Gyllir `1a888d7` emits `public_entry_id` on every directory row, row selection and invitation resolve result; `253a25d` returns the claimed `destination_id`, `generation`, `public_entry_id`, published `host`/`port`, `mode`, `build` and `transport_revision` with the deadline from `/v1/session/destinations/register`; and `f732928` allows an authorized publisher to replace a stable `public_lobby` generation in place at a higher revision or new writer epoch while invalidating pending selections from the previous route and preserving tombstones, monotonic revisions, rejection of non-lobby generation changes and the durable lobby code reservation. Cascade `ea74010` validates and consumes the registration destination fields and removes the fail-closed dependency gap, while `872bcda` derives the public lobby generation from the downstream lobby instance creation time and rebinds it in place without withdrawing the stable destination. Avalon standalone `948668e` validates the registration result against its published destination and generation, and `b77ffbe` follows downstream lobby generation changes in its publisher. `go build ./...` and `go vet ./...` passed in Armorial-Gyllir, Cascade and Avalon; `go test -run '^$'` compiled the affected packages, and the OpenAPI validity check passed. Full test suites, MySQL integration, real-client and target-environment acceptance remain open and were not run for this alignment slice.

## Joining and transferring

### Input dispatch

Intercept `Root.joinServerFromPopup` and equivalent reconnect and saved-address paths before native Relay expansion. Dispatch an exact normalized invitation to the configured Gyllir only. Report malformed Relay-shaped input locally. Preserve literal host and port, IPv4, bracketed IPv6 and LAN behavior independently. Reject official Relay aliases, stock lookup tokens and user-entered internal selectors. Never treat a code miss as a host, perform an official DNS lookup or retry another transport. Store no invitation or ticket in native address history. Explicit raw addresses confer no Gyllir identity and cannot downgrade a failed Enhanced attempt.

The stock lobby prompt is local to its public entry. Pass the code through the authenticated entry-scoped resolver. A code from another Cascade or standalone Avalon receives the same unavailable message as an unknown code. Never reveal its address, redirect or forward local credentials. The modified Direct Join path can resolve across public entries of the same issuer through a new user-initiated connection. It carries no previous entry's account session or operator privileges.

### Exact join sequence

1. Resolve a code or revalidate a public row over the trusted issuer connection. Confirm label, entry, endpoint, mode and build. Pin the selected generation. Allocate a random, short-lived one-use selection with at least 128 bits of entropy. Proposed lifetime is 30 seconds to begin the connection. Discard rejected, cancelled or superseded selections. Begin a fresh resolution after expiry.
2. **Normal.** Dial the exact public endpoint using native TCP. Carry only an opaque versioned selection reference in the optional preregistration query. Consume it at the authorized entry and strip it before setting the trusted backend query. Never put a bearer, reusable code, credential, raw backend name or creator grant in that selector. Native transport offers no confidentiality or verified online identity. A stolen reference cannot substitute for login.
3. **Enhanced.** Use a new negotiated transport revision for exact destinations. Require the proof below before native registration. Carry the validated selection in connection state. Reject a native query that attempts to replace the selection. Never require private rooms to be listed publicly to pass verification.
4. Bind a pending intent at ingress to the live connection, route, generation, source and selected mode. Complete any required account login or claim using the prerequisite's prompt ownership rules. Keep the intent under a separate bounded authentication deadline. Cancel on disconnect, identity change, denial or timeout. Resume exactly once after success. Do not seat the player in the waiting room, run the chooser or let an automatic plugin assignment override an explicit selection.
5. Recheck current lease, access path, endpoint, identity policy and instance after login. For proxy ingress use the exact backend bind and authenticated session forwarding. Standalone applies equivalent checks locally. Target Avalon alone decides final capacity, bans, passwords, plugin rules and engine admission. A selection, lookup or successful proof reserves no seat.
6. On confirmed admission send the current invitation state. On refusal close the pending route, release reservations and show the reason. Keep an existing source session when possible. Never silently select a different destination. An explicit return after a completed match follows the prerequisite.

### Enhanced exact-destination transport

Keep v2 lobby framing unchanged. Propose v3 using the [same bounded TLS framing](Socket-Transport-v2.md) for both publisher types. Advertise the revision per eligible route. Reject unsupported revisions before dialing. A v3 session cannot fall back to v2, Normal or Original.

| Stage | Required binding |
| --- | --- |
| Hello | Version, actual public host and port, stable public entry ID and exactly one initial selection or authorized transfer reference. Transfers also supply the previous consumed attempt ID. |
| Register | The authorized verifier claims the selection or validates the transfer, checks listener and generation and registers a fresh attempt and challenge digest with Gyllir. Bind issuer, deployment, route revision, destination, build and mode. |
| Challenge and approval | The adapter checks the current socket and expected destination. Send the launch credential only to its pinned Gyllir. Bind approval to the attempt, challenge, selected reference, launch and profile. No game server receives the bearer. |
| Consume and ready | Atomically consume once for the original verifier. Recheck route, launch and account eligibility. Pending is never success. Return the matching attempt ID and allowed transfer ports. Preserve buffered native bytes. Close on mismatch, timeout or replay. |
| Reconnect | Accept packet 178 only from the current session to an allowed public listener of the same entry. Validate the server-side transfer ticket and repeat the proof on the new socket. Require continuity of profile and launch. |

Replace the current lobby-only initial eligibility test for this revision with exact selection validation. The issuer can verify a private destination using its active code resolution without exposing the room in browse results. Validate both the adapter and ingress selector parsers together. Existing `~goto~` and `~hosted~` handling cannot by itself authorize an Enhanced join. Extend the trusted transfer operation to cover hosted creators, guests, plugin requests, authorized services and return trips. Retain all server-side parameters and their namespace checks. Only the authorized destination receives them.

### Creation, publication and return

Avalon opens the localized chooser and accepts `new`, `list`, stay, commands, dialogs and plugin requests. Cascade selects an eligible manager and coordinates the [reservation lifecycle](../Cascade/Avalon-Lobby-and-Cascade-Transfers.md#create-join-and-return). Standalone selects locally. Transfer the creator on a scoped reservation before an invitation exists. Use the authenticated internal route for Enhanced creator proof. Never expose a temporary public listing. After target admission obtain the private assignment and notify the creator. If registration is uncertain, reconcile the same request before retrying. On definitive failure to activate a new invitation room, report failure, return the creator and reclaim the instance. Do not strand a newly created room without an invitation.

Guests use the same admission path. On creator departure or match completion stop new admissions first, revoke the assignment and cancel pending joins. Record withdrawals for retry if Gyllir is unreachable. Return players using the normal authorized transfer path, then reclaim the instance. An existing admitted game may continue through a directory outage. Expire stale UI state and refuse new operations that need Gyllir, including fresh Enhanced proofs. A failed return gives a clear reconnect instruction. Never transfer to a different entry automatically.

## Invitation display

### Connection state

Use a small negotiated game extension after native admission. It must also work over Normal TCP, through a native lobby prompt, on direct standalone connections and after a plugin transfer. The Direct Join text is insufficient because creators, guests and transferred players may never type the code. Avalon supplies the current room identity and presentation. The public entry attaches the issuer's assignment for that exact room. The proxy relays the result to the corresponding client. Standalone combines both roles locally.

Proposed wire design for review with the game protocol contract follows and is fixed in [game session extensions v1](Game-Session-Extensions-v1.md); the Enhanced transport revision is fixed in [socket transport v3](Socket-Transport-v3.md). Negotiate a versioned capability in preregistration independently of the route query. Strip the extension before handing a stock packet to an unaware peer. Never infer support from build number, username or verification mode. Allocate a collision-checked extension packet type in the protocol contract before implementation. Cap a state message at 1 KiB. Require a single, strictly decoded object. No client-supplied state message can change the room.

| Field | Meaning |
| --- | --- |
| Version and connection nonce | Negotiated revision and fresh correlation value for the live socket. Reject state from an old socket even if the room matches. |
| Destination and generation | Opaque public identity and exact instance established at admission. No backend code or address. |
| Revision | Monotonically increasing for this connection. Ignore duplicates and older updates. A clear supersedes prior assignments. |
| State and remaining lifetime | Active with canonical code and positive bounded lease time, or cleared with no code. Apply a local monotonic deadline. Never display past the known authority expiry. |
| System host presentation | Whether this is the designated waiting room, whether its native row exists and the escaped label for the saturation case only. |

Send an initial snapshot on admission, the assignment when activation completes, renewals before expiry and an immediate clear on withdrawal. Reject invalid lengths, unsupported versions, mismatched generations and impossible lifetimes. Clear unsafe state. Accept metadata only from the current server connection. Normal provides no cryptographic assurance about the peer. Never use presentation metadata for a proof, automatic navigation, permission or command.

### User experience

- **Modified client.** In `Multiplayer.refreshUI` append one localized invitation line to the native upper-right `infoDiv` alongside `j.ad.at()`. Preserve map and game details, wrapping and refresh behavior. Show the same active code to the creator and every admitted guest or spectator. Keep it stable during publication and ordinary roster refresh. Clear it before changing rooms, on expiry, withdrawal, disconnect, failed handoff and exit. Restore only from fresh current state. Never set local server or Relay flags.
- **Stock client.** Send the same active code privately after admission or delayed activation. Deduplicate repeated lease renewals. Notify again on a genuine replacement. Do not broadcast, include the code in a kick message or expose it to a player whose admission failed. Existing chat history cannot be recalled. A withdrawn code must stop working at resolution and admission. Retain the localized Avalon prompt and its retry flow.
- **Both.** Keep Chinese and English messages for creation progress, private and public state, invalid name, unavailable invitation, incompatible build, full room, failed verification and recovery. Preserve login dialog priority and one active prompt per session. Chat text resembling an invitation never changes the upper-right display.

## Independence and failure handling

In Gyllir mode intercept the entire official service surface before network activity. Cover internet list and lookup, Relay expansion and reconnect, host add/update/remove, self-address discovery, error reports, background retries and shutdown cleanup. Use the configured issuer for supported operations. Keep unsupported desktop publication or diagnostics local and report unavailability where the user requested an operation. Only authorized Cascade and standalone Avalon deployments can publish. Keep the [stock publication adapter](../../api/openapi/cascade-publication-v1.yaml) outside this mode. Do not merge official rows, transmit an invitation to an official resolver or perform official DNS resolution. Independent Original launches retain their own behavior.

| Failure | Required outcome |
| --- | --- |
| Authority unavailable at startup | Stop before online readiness. Preserve both configuration files on failed validation. |
| Issuer, endpoint, generation or mode mismatch | Reject, discard the selection and require a fresh user action. |
| Lost heartbeat, writer conflict or incomplete recovery | Hide affected routes at expiry or immediate explicit revocation. Fence stale writers. Keep unrelated publishers usable. |
| Unknown, foreign at stock entry, retired or malformed code | Offer retry without disclosing private state or making a fallback request. |
| Live capacity, ban or plugin rejection | Keep local enforcement authoritative. Release pending state and report an appropriate reason to the player. |
| Missing lobby Helper capability | Mark the affected waiting room unready. Preserve existing human grants elsewhere. Never elect a substitute human or advertise a broken lobby. |
| Activation, publication or transfer reply lost | Recover by idempotency key and exact generation. Do not create a second room, issue a second assignment or report a redirect as admission. |
| Current socket lost | Cancel its pending prompts, selections and display state. Preserve only the bounded server-side handoff explicitly authorized for a reconnect. |

Record request IDs, operation, publisher, generation, mode, outcome and elapsed time where appropriate. Track registration freshness, capacity, code pool pressure, failed activations, failed handoffs and denied moderation. Keep invitation strings, private room labels, credentials, tickets, challenges, machine data and native registration identifiers out of general logs and metrics. Keep scoped moderation audit separate. Apply expiry and bounded storage to pending state.

## Compatibility and delivery order

1. **Prerequisite.** Establish Avalon lobby ownership, trusted forwarding, standalone authentication, exact binding and confirmed transfers. Verify the designated lobby with a real Helper and no MCA. Preserve current creator controls.
2. **Contract revisions.** Define the directory operations and scoped service grants in versioned OpenAPI, stricter profile write constraints with legacy read support, exact Enhanced proof revision, Helper role negotiation and game metadata encoding. Keep current strict readers unchanged. Register any new errors and check drift before implementation. Require capability agreement before publishing the corresponding route.
3. **Profile migration.** Ship rename support to both providers before enforcing lossless names. Validate old and new profile read cases. Ship the agent, isolated preferences and protected online nickname together. Never rewrite Original in an upgrade or rollback.
4. **Entry and directory migration.** Provision durable issuer ownership and recoverable allocation state. Upgrade Helper, Avalon and Cascade as a compatible set. Reconcile live inventories. Drain existing locally issued invitations and old handoffs before switching an entry to the issuer namespace. Never reinterpret a live local code under another authority. Deduplicate legacy lobby projections against the stable owner. Keep old lobby-only readers on their existing view.
5. **Client integration.** Deliver native list paging, Direct Join dispatch, Normal selection, Enhanced proofs, transfer support, private stock feedback and the upper-right line together. Enable the features by default for participating deployments and online launches. Keep Normal as the default and preserve an explicitly selected Enhanced requirement. No launcher-specific opt-in is needed.
6. **Rollback.** Withdraw unsupported capabilities and stop issuing affected selections before reverting readers or writers. Drain active handoffs or fail them explicitly. Preserve lobby reservations, tombstones, profile files and existing bans. Do not restart a local allocator, reconnect to official services or convert Enhanced admissions into Normal.

## Release acceptance

Use the normally installed launcher and desktop game with the bundled JVM, real Gyllir persistence, real Avalon Helper and the designated Cascade entry at `www.lan:5123`. Also exercise a second independent entry with standalone Avalon. Verify via normal player actions and observable server state. Repeat online entry tests in Normal and Enhanced and keep an unmodified client for compatibility. Synthetic method probes count only as supporting evidence.

| Area | Required evidence |
| --- | --- |
| Host presence | On empty, first join, full ten-human lobby, operator login, departure, reconnect and Helper restart, both clients see one host and the server counts only humans. Exercise 99 and 100 serialized positions, including saturation. Check no synthetic engine unit, session, slot displacement or accidental panel. |
| Moderation | Authorized shell command, plugin and console actions show the same actor. Verify kick, ban, refused rejoin, reversal, denied action, duplicate delivery and stale target. Inspect both identities in restricted audit. A proxy peer and unrelated players remain unaffected. |
| Room isolation | Create a room, join as guest, change teams and start a real match. Confirm the fake host is absent, only the creator controls the panel and the system host returns once on lobby return. Exercise creator departure and immediate slot reuse. |
| Names and migration | Test Unicode, supplementary characters, lengths 1, 2, 20 and 21, spaces, punctuation and old invalid profiles in both providers. Rename preserves UUID. Cancelling, stale providers and invalid responses cannot start RW. Attempt nickname edits and verify registration after focus loss. |
| Preferences | Compare Original byte-for-byte before and after launch, crash and profile switch. Check clean installation, unchanged file, missing key, altered UUID, stale machine key, unrelated options, concurrent launches, invalid files, permission errors and failed hooks. Verify readiness order, first registration digest and Enhanced identity independently. |
| Directory | Register both publisher types under one issuer. Page through more than 64 rows, race refreshes and inject one stale publisher. Check private exclusions, caller scope, duplicate labels, shared endpoints, writer takeover, collision races, exhaustion, quarantine and multi-replica recovery. |
| Stable lobby | Restart the entry and replace its downstream lobby. Observe the same reserved code, no offline resolution and rejection of all selections from the previous route. A different owner cannot reclaim it. |
| Exact destination | Compare public row and code, then enter a private room by code. Test a full lobby with an open child, changed access after selection, final-seat race, delayed login, forged selector, replay and a reused room number. No unintended public lobby admission or private disclosure. |
| Transfer | Create and join through commands, prompt, local plugin and direct authorized service. Verify target parameters, fresh Enhanced proofs on each socket, creator admission before publication, and correct return. Repeat with MCA absent. Test stale prior attempt, wrong issuer and downgrade rejection. |
| Display | Observe creator, guest and spectator via Direct Join, list and transfer. Capture native upper-right text with existing room details. Verify renewal, delayed activation, withdrawal, stale metadata, fake chat, disconnect, publication and no residual code on room change. Stock clients get one private message per assignment. |
| Entry boundary | Enter the other publisher's code in the stock lobby and observe the same result as unknown. Enter it from modified Direct Join and verify a new entry session. Test lowercase and padded input, `A0001`, invalid shapes, saved addresses and LAN. |
| Independence | Capture DNS and outbound connections from startup through refresh, create, failure, diagnostics and shutdown. Verify zero official service traffic in Gyllir mode, including during issuer outage. Launch Original independently and verify its original settings. |

Retain redacted test evidence with build versions, topology, selected mode and outcome. Record failed or unrun cases explicitly. A specification review, successful build or isolated fixture does not establish release acceptance.
