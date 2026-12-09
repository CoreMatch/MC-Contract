# Cascade and Avalon Slash Command Routing

**Status: Draft for review.** This specification defines the proposed player command contract shared by Cascade, Avalon, and their plugins.

## Command syntax

Players enter `/command [arguments]` or `/source:command [arguments]` in game chat. `/` must be the first character of the message. The first space or tab after the command token separates it from its arguments. Forwarding preserves the argument text for the selected handler to parse. Source identifiers, command names, and aliases are matched case-insensitively using ASCII lowercase. Each source segment and command name uses `[a-z][a-z0-9_-]*`. The one colon, when present, separates the source from the command name.

| Source | Handler | Example |
| --- | --- | --- |
| `cascade` | Cascade built-in | `/cascade:rooms` |
| `cascade.<plugin-id>` | A plugin registered with Cascade | `/cascade.stats:rank` |
| `avalon` | Avalon built-in for the current room or Relay role | `/avalon:start` |
| `avalon.<plugin-id>` | A plugin registered with Avalon | `/avalon.stats:rank` |

Every textual command entry point uses `/`, including Avalon Headless and Relay chat, operator consoles and RCON, and configuration fields that accept command lines. Local operator commands keep their local dispatcher and authorization. The four-stage route applies to player chat entering Cascade. A directly connected Avalon player uses the two Avalon stages. Structured RPC operations, binary game actions, and in-process calls use their own typed interfaces.

## Dispatch order

```text
Player → Cascade built-ins → Cascade plugins → Avalon built-ins → Avalon plugins
```

1. Cascade inspects the chat message after binding the player identity. A built-in whose name or alias matches gets the first chance to execute an unqualified command.
2. If no Cascade built-in matches, Cascade looks up the command in its plugin registry among names eligible for unqualified lookup. One match selects the plugin. Multiple matches end resolution and return the matching qualified names the player can discover.
3. If neither Cascade stage matches, Cascade sends the original command chat frame to the Avalon backend for the player's current session. Avalon resolves built-ins against the player's current room or Relay role.
4. If no Avalon built-in matches, Avalon looks up the command in its plugin registry using the same single-match and ambiguity rules. The last stage returns an unknown-command reply when no handler matches.

A qualified command selects exactly one source. Cascade checks the qualifier before built-in or plugin lookup and forwards `avalon` and `avalon.<plugin-id>` commands to the current Avalon backend with their qualifier intact. A missing source, missing command in the selected source, or unavailable selected source ends resolution. A direct Avalon connection treats Cascade-qualified sources as unavailable.

Resolution stops when a handler owns the command. Successful execution, invalid arguments, permission denial, and handler errors all end the request at that handler. Selection uses the registry and the current command context before permission checks. A denial never falls through to a different handler with the same name. The command issuer receives the result as a private system reply. Invalid slash syntax, unknown commands, and ambiguity also produce private replies. Slash command packets are consumed at the final handler and never enter room chat, chat plugin events, or Relay host chat forwarding. Ingress and dispatch logs omit raw command arguments.

## Registration and conflicts

Cascade and Avalon built-in command names and aliases share one namespace across the complete set of player-facing Headless and Relay commands. Their normalized sets **must be disjoint**. A shared built-in catalog records each reserved name and alias with its owner. CI for both implementations must check their shipped registrations against that catalog. A command-capable deployment must verify that its Cascade instances and eligible Avalon backends use compatible catalogs before enabling routing. Reject any catalog revision that assigns a key to both built-in sources, even if both commands have qualified forms or live in different rooms.

Plugins register commands and aliases with their host during authenticated capability negotiation. A command registration requires an operator grant. The host binds a stable `plugin-id` to the configured plugin identity and rejects duplicate plugin IDs on the same host or duplicate normalized names and aliases within one source. Equal IDs on different hosts produce distinct sources. The negotiated registry is scoped to the active host and applicable player context.

Different plugins may use the same name. A command in an earlier stage wins over the same name in a later stage. Multiple matches within the same plugin stage require qualification. For example, if two Cascade plugins register `rank`, `/rank` returns their qualified names and `/cascade.stats:rank` selects the `stats` plugin. If a Cascade plugin and an Avalon plugin both register `rank`, `/rank` reaches Cascade's plugin and `/avalon.stats:rank` selects Avalon's plugin. A plugin can use `start` under its own qualified source while `/avalon:start` always selects the Avalon built-in.

The shared catalog reserves unqualified `help` for the Avalon built-in so the battleroom guidance works through Cascade. A plugin can register `help` as a command name or alias under its own source. That registration is eligible only for qualified lookup.

## Plugin invocation

The plugin host resolves a registered owner before invoking it. A host sends the command name, preserved argument text, a request identifier, and the minimum authorized player and room context through the negotiated command capability. Hosts use their existing authenticated plugin channel and apply their command authorization and execution deadline. Existing chat observation and veto subscriptions do not grant command ownership.

Command invocation is synchronous and at most once per dispatch. A selected plugin that is unready, times out, or returns an invalid response produces a private unavailable or failure reply. The host does not retry or fall through, because a timed-out operation may have completed. Once a plugin registration has been activated, temporary unavailability keeps its ownership until the registration is withdrawn or replaced. A negotiated change publishes the updated registration set atomically.

## Command guidance on battleroom entry

When a player successfully enters the battleroom and can send chat commands, Cascade and Avalon each send the joining player one short, private system message. Each service uses the player's language when available. The two messages cover different commands and may arrive in either order.

| Sender | Required guidance | Example |
| --- | --- | --- |
| Cascade | Tell the player to start commands with `/` in chat. Show a short list of rooms they can join and how to switch rooms. | `Available rooms: MOD1 — Maps (3/8), PVP2 — Skirmish (5/10). Use /goto MOD1 to join or /rooms to see all available rooms.` |
| Avalon | Show `/help` for commands available in the current room and how to use them. | `Use /help to see this room's commands and how to use them.` |

Use unqualified `/command` syntax in both entry messages. Include a command example only when it is available to the player and its unqualified name resolves to the intended handler. Avalon room help can show qualified plugin commands when needed to identify their handlers.

Avalon sends its message after confirming room membership and notifies Cascade of the successful entry for the bound proxy session. Cascade uses that backend notification to send its message to the same player on the same session. Registration and identity binding alone do not trigger either message. Scope the notification to the room admission so replayed notifications do not repeat the tips. A new admission, including after a reconnect, gets fresh guidance. When the player connects directly to Avalon, Avalon sends its room guidance on its own. A delayed or failed guidance message never blocks room entry.

## Available rooms in the battleroom

Cascade builds the entry list and `/rooms` from the same current directory view. List rooms whose metadata is fresh, whose backend and exact room route are healthy, and whose Avalon visibility and admission policy make them discoverable and joinable for that player. Exclude the current room, rooms that are full or closed to new players, and rooms that cannot be selected through `/goto`. Show the room title, `/goto` room code, and current player count and capacity. Sort consistently, show a short preview on entry, and let `/rooms` return the full current list. If no other room is currently available, say so in the entry message.

`/goto` rechecks the selected room against current routing and admission state. An unknown, stale, or ambiguous room code returns a private error and keeps the player in the current room. Avalon still enforces admission when the new connection arrives, including capacity, passwords, permissions, and any applicable bans. Directory availability is a snapshot and does not reserve a slot.

## Publishing rooms to the multiplayer lobby

Cascade publishes eligible Avalon rooms to the Rusted Warfare multiplayer server list. Avalon owns the publication policy. It must explicitly delegate public listing to Cascade for the room, whether through a room setting or a server default applied to that room. Missing permission defaults to disabled. Avalon reports the room state and publication permission through the versioned backend contract. Cascade owns publication, updates, and removal for delegated rooms. Avalon suppresses its own UpList registration for the same room to avoid duplicate entries.

Publish one listing per eligible room only after Cascade has a reachable public entry point that selects that exact room on a new connection. The listing includes the room name, capacity, current occupancy, join state, and public client connection target. The target must point to Cascade. A backend's existing jump port is sufficient when it selects exactly one room. Multiple rooms behind one backend require a room-specific public endpoint or a resolver that selects the room before normal backend routing. Selecting the listing in the stock client joins that room directly through Cascade, without entering the default battleroom first or typing `/goto`.

Cascade updates listings as room state changes and withdraws them when Avalon revokes publication, the room is removed, or its metadata or route ceases to be usable. A listing may show a full or in-progress room as nonjoinable when the listing service can represent that state. Otherwise Cascade withdraws it until it accepts players again. A new connection through a published entry rechecks the current publication permission and exact room route. Loss of the external listing service does not affect the in-game directory or `/goto`. Stale listings must never redirect players into the default battleroom or a different room.

## Direct Join room codes

Cascade can issue a room code for the stock client's Multiplayer → Direct Join flow when an authorized listing or relay service supports code lookup. Register the code, or retain the service-issued code, so the client's lookup resolves to Cascade's public entry point for that exact room. The official client documents this flow for relay rooms. A Cascade `/goto` room code is an internal selector and can serve as a Direct Join code only when the client-facing resolver recognizes it. [Rusted Warfare changelog](https://corrodinggames.com/rusted_warfare_changelog)

Show a Direct Join code only after registration succeeds and the public target is ready. Revoke it when the room is removed, its route becomes unusable, or Avalon revokes public publication. Keep codes bound to their original room for as long as a stale lookup can return them. If code lookup is unavailable for the deployment, players can still select the public listing or enter its public host and port in Direct Join. Both paths enter through Cascade and use Avalon's normal admission checks.

## Cutover and acceptance

Deploy command capability support to the participating Cascade and Avalon instances before switching their shared player entry point. Enable the new route only for compatible Cascade–Avalon pairs. Update help text, console usage, command-bearing configuration, shortcuts, and scripts to use `/`. At cutover, `.`, `-`, `_`, `!`, and bare command words cease to act as command prefixes or forms at textual command entry points. In player chat, inputs such as `.start` follow the ordinary chat path. Preserve stock quick actions through their structured operation when available and verify their behavior in a real client during cutover testing.

| Input or condition | Expected result |
| --- | --- |
| `/rooms` | Cascade built-in runs and Avalon receives no command frame. |
| `/start` with no earlier plugin claim | Avalon built-in runs subject to the room's start policy. |
| `/start` when a Cascade plugin owns `start` | The Cascade plugin runs. `/avalon:start` still selects only the Avalon built-in. |
| `/RaNk` with two matching Cascade plugins | The sender receives an ambiguity reply. No command runs. |
| `/avalon.stats:rank` | Only the named Avalon plugin is eligible. |
| `/rooms` registered as an Avalon built-in alias | The conflicting catalog fails validation before routing is enabled. |
| `/missing`, `/avalon:missing`, or `/avalon::start` | The sender receives an error. No room chat or chat event is emitted. |
| `.start`, `-start`, or `_start` in Headless or Relay chat | The text never invokes a command. |
| A selected handler denies access or a selected plugin times out | The sender receives a private reply. No other handler executes. |
| A selected handler receives arguments containing spaces or colons | The handler receives the original argument text. |
| A player joins a battleroom through Cascade | The player receives one private proxy tip and one private room tip after admission. Other players receive neither. |
| A Cascade plugin registers `help` | The entry tip still shows `/help`, which reaches the Avalon built-in. The plugin's `help` requires its source prefix. |
| One navigable room is open and another is full, stale, or private to other players | The entry message and `/rooms` show only the room available to the joining player. |
| Avalon delegates public listing for a room with a ready public route | The listing service receives one entry owned by Cascade. A stock client selecting it reaches that exact room. |
| Avalon revokes publication or the room's route disappears | Cascade removes the listing and revokes the Direct Join code. A stale listing or code cannot route to a different room. |
| A Direct Join code is issued or the deployment has no code resolver | With a resolver, a stock client enters the exact room using the code. Without one, Cascade advertises the listing and public host and port when available. |
| Registration completes before room entry, room entry is rejected, or an admission notification is repeated | Registration and rejection produce no entry tip. A repeated notification produces no duplicate tip. |
| A player joins Avalon directly | The player receives the private Avalon room tip. |
| The player lacks permission to start the match | The Avalon entry tip gives the help command and omits the start example. |

The versioned wire definitions for command catalog compatibility, battleroom entry notification, room visibility and public publication, and plugin invocation belong in the backend and plugin contracts when this draft is approved. The existing [backend control-plane contract](Cascade-Backend-v1.md) and [Cascade](../../api/openapi/cascade-plugin-v1.yaml) and [Avalon](../../api/openapi/avalon-plugin-v1.yaml) plugin OpenAPI definitions describe the currently published interfaces.
