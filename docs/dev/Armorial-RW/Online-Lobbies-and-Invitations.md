# Online RW lobbies, profile startup and Gyllir invitations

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
