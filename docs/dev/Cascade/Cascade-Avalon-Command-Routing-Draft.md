# Cascade and Avalon Slash Command Routing

**Current release complete.** The shared player command contract, sign-in gate, private battleroom guidance, and in-game room navigation have shipped. Direct Join short codes and the dependent official lobby publishing flow are deferred.

For the next revision, [command and dialog ownership](Avalon-Lobby-and-Cascade-Transfers.md#commands-and-native-dialogs) moves lobby handlers to Avalon and preserves account handling at ingress. Examples below describe the current catalog until a coordinated change.

## Command syntax

Players enter `/command [arguments]` or `/source:command [arguments]` in game chat. `/` must be the first character of the message. The first space or tab after the command token separates it from its arguments. Forwarding preserves the argument text for the selected handler to parse. Source identifiers, command names, and aliases are matched case-insensitively using ASCII lowercase. Each source segment and command name uses `[a-z][a-z0-9_-]*`. The one colon, when present, separates the source from the command name.

| Source | Handler | Example |
| --- | --- | --- |
| `cascade` | Cascade built-in | `/cascade:rooms` |
| `cascade.<plugin-id>` | A plugin registered with Cascade | `/cascade.stats:rank` |
| `avalon` | Avalon built-in for the current room or Relay role | `/avalon:start` |
| `avalon.<plugin-id>` | A plugin registered with Avalon | `/avalon.stats:rank` |

Every textual command entry point uses `/`, including Avalon Headless and Relay chat, operator consoles and RCON, and configuration fields that accept command lines. Local operator commands keep their local dispatcher and authorization. The four-stage route applies to player chat entering Cascade. A directly connected Avalon player uses the two Avalon stages. Structured RPC operations, binary game actions, and in-process calls use their own typed interfaces.

## Registration and sign-in before chat

After game identity binding, the player chat entry point checks for an active, verified account session before normal chat or command dispatch. A game identity alone does not establish account sign-in. If the player has no registered account, has not signed in, or their sign-in has expired, respond to every submitted chat message with private registration and sign-in guidance. This includes plain text, `/help`, `/rooms`, and malformed or unknown commands. Consume the input at the gate so it does not reach room chat, plugins, votes, or downstream command handlers.

The guidance gives the deployment's registration entry point and the sign-in steps. Cascade processes its own `/login` and, when available to the player, `/claim` to let players sign in or create and link an account through the supported claim flow. The matching explicitly Cascade-qualified forms work as well. These account commands are the only exceptions to the gate. Invalid or failed account commands return the applicable usage or failure reason with registration and sign-in guidance. Authentication input stays with the account handler. Replies and logs must omit submitted credentials and must not echo the original chat message.

After registration or sign-in succeeds and a verified account session is active, process subsequent input normally. Discard earlier blocked input. Cascade enforces the gate on proxied player chat before forwarding, and Avalon must use trusted account state on direct player connections. If a direct Avalon deployment cannot authenticate the player locally, its private guidance directs the player to the configured registration and sign-in entry point. Direct access provides no path around the gate.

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

For a signed-in player, an unknown command, malformed slash command, unknown source or command in a qualified name, or invalid command arguments receives a private reply directing them to `/help`. Include the correct usage when the command owner can provide it. An ambiguity reply includes the available qualified choices and points to `/help`. For example, `/roms` returns `Unknown command. Type /help to see available commands.` Registration and sign-in guidance takes precedence until authentication succeeds.

## Registration and conflicts

Cascade and Avalon built-in command names and aliases share one namespace across the complete set of player-facing Headless and Relay commands. Their normalized sets **must be disjoint**. The [shared built-in catalog](Player-Command-Catalog.json) records each reserved name and alias with its owner. CI for both implementations must check their shipped registrations against that catalog. A command-capable deployment must verify that its Cascade instances and eligible Avalon backends use compatible catalogs before enabling routing. Reject any catalog revision that assigns a key to both built-in sources, even if both commands have qualified forms or live in different rooms.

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

Avalon confirms room membership and notifies Cascade of the successful entry for the bound proxy session. Each service sends its message once the player has both joined and signed in. If sign-in completes after room entry, send the messages for the room the player is still in. Cascade uses the backend notification to send its message to the same player on the same session. Registration and identity binding alone do not trigger either message. Scope the notification to the room admission so replayed notifications do not repeat the tips. A new admission, including after a reconnect, gets fresh guidance. When the player connects directly to Avalon, Avalon sends its room guidance on its own. A delayed or failed guidance message never blocks room entry.

## Available rooms in the battleroom

Cascade builds the entry list and `/rooms` from the same current directory view. List rooms whose metadata is fresh, whose backend and exact room route are healthy, and whose Avalon visibility and admission policy make them discoverable and joinable for that player. Game chat discovery works independently of the room's Direct Join and official listing configuration, so eligible rooms without an official listing or Direct Join code also appear. Exclude the current room, rooms that are full or closed to new players, and rooms that cannot be selected through `/goto`. Show the room title, `/goto` room code, and current player count and capacity. Sort consistently, show a short preview on entry, and let `/rooms` return the full current list. If no other room is currently available, say so in the entry message.

`/goto` rechecks the selected room against current routing and admission state. An unknown, stale, or ambiguous room code returns a private error and keeps the player in the current room. Avalon still enforces admission when the new connection arrives, including capacity, passwords, permissions, and any applicable bans. Directory availability is a snapshot and does not reserve a slot.

## Avalon configuration for external room access

**Release hold.** Cascade Direct Join short codes and their acceptance tests are deferred until explicitly reactivated. Keep both external room access modes disabled in production. The lobby publication flow defined here depends on a registered short code, so it is deferred as well. In-game discovery and navigation via `/rooms` and `/goto` remain supported.

Avalon can enable external room access through Cascade and set a server-wide default. A room setting overrides that default. With no permission at either level, external access through this feature is disabled. When Avalon enables access and leaves the mode unspecified, the room uses **Direct Join code only**. Avalon reports the effective policy and current room state through the versioned backend contract.

| Effective policy | Direct Join short code | Official multiplayer lobby entry |
| --- | --- | --- |
| Disabled | — | — |
| Code only (default when enabled) | Enabled | — |
| Code and lobby entry | Enabled | Enabled |

Cascade owns code registration, listing updates, and withdrawal for rooms delegated to it. Avalon suppresses its own UpList registration for those rooms, including code-only rooms. Both modes use the same exact-room Cascade route and Avalon's normal admission checks.

## Publishing rooms to the multiplayer lobby

Publish one listing per room configured for code and lobby entry. Publish only after its Direct Join code is registered and Cascade has a reachable public entry point that selects that exact room on a new connection. The listing includes the room name, capacity, current occupancy, join state, and public client connection target. The target must point to Cascade. A backend's existing jump port is sufficient when it selects exactly one room. Multiple rooms behind one backend require a room-specific public endpoint or a resolver that selects the room before normal backend routing. Selecting the listing in the stock client joins that room directly through Cascade, without entering the default battleroom first or typing `/goto`.

Cascade updates listings as room state changes. Keep full rooms and in-progress rooms listed with their actual status and joinability when the listing service can represent both. Temporarily withdraw a nonjoinable room if the service cannot mark it as such. Changing a room from code and lobby entry to code only withdraws its listing while keeping its active short code. Disabling external access, removing the room, or losing a fresh and usable route removes both forms of external access. A new connection through a published entry rechecks the current mode and exact room route. Loss of the external listing service does not affect the in-game directory or `/goto`. Stale listings must never redirect players into the default battleroom or a different room.

## Direct Join room codes

Cascade must provide a short code for the stock client's Multiplayer → Direct Join flow in both enabled modes. Register the code with an authorized lookup service supported by the stock client, or retain the code issued by that service, so the lookup resolves to Cascade's public entry point for that exact room. The official client documents this flow for relay rooms. A Cascade `/goto` room code is an internal selector and can serve as a Direct Join code only when the client-facing resolver recognizes it. [Rusted Warfare changelog](https://corrodinggames.com/rusted_warfare_changelog)

Show a Direct Join code only after registration succeeds and the public target is ready. Revoke it when the room is removed, its route becomes unusable, or Avalon disables external access. Keep codes bound to their original room for as long as a stale lookup can return them. A valid short code selects a room, and Avalon checks admission on each connection.

## Cutover and acceptance

Deploy command capability support to the participating Cascade and Avalon instances before switching their shared player entry point. Enable the new route only for compatible Cascade–Avalon pairs. Update help text, console usage, command-bearing configuration, shortcuts, and scripts to use `/`. At cutover, `.`, `-`, `_`, `!`, and bare command words cease to act as command prefixes or forms at textual command entry points. In player chat, inputs such as `.start` follow the ordinary chat path. Preserve stock quick actions through their structured operation when available and verify their behavior in a real client during cutover testing.

The first release of external room access requires stock client end-to-end verification for both enabled modes. Test joining by short code with the room absent from the official lobby, then test both clicking the official entry and typing the short code after enabling the listing for that room. Each path must reach the intended room through Cascade. A deployment without stock-client-compatible code lookup does not meet the release requirement.

| Input or condition | Expected result |
| --- | --- |
| `/rooms` | Cascade built-in runs and Avalon receives no command frame. |
| `/start` with no earlier plugin claim | Avalon built-in runs subject to the room's start policy. |
| `/start` when a Cascade plugin owns `start` | The Cascade plugin runs. `/avalon:start` still selects only the Avalon built-in. |
| `/RaNk` with two matching Cascade plugins | The sender receives an ambiguity reply. No command runs. |
| `/avalon.stats:rank` | Only the named Avalon plugin is eligible. |
| `/rooms` registered as an Avalon built-in alias | The conflicting catalog fails validation before routing is enabled. |
| A signed-in player enters `/missing`, `/avalon:missing`, `/avalon::start`, or a valid command with invalid arguments | The sender receives a private error pointing to `/help`, with usage when available. No room chat or chat event is emitted. |
| An unregistered player, a signed-out player, or a player with expired sign-in submits plain text, `/help`, `/rooms`, or an unknown command | The sender receives private registration and sign-in guidance. No chat, vote, or downstream command runs. |
| A signed-out player submits `/login` or an available `/claim` | Cascade processes the account command privately. A failed attempt returns the applicable guidance. A successful sign-in enables chat and commands for subsequent input. |
| A player enters a battleroom before signing in | Registration and sign-in guidance is available on chat input. The room and command tips arrive once sign-in succeeds and the player is still in the room. |
| `.start`, `-start`, or `_start` in Headless or Relay chat | The text never invokes a command. |
| A selected handler denies access or a selected plugin times out | The sender receives a private reply. No other handler executes. |
| A selected handler receives arguments containing spaces or colons | The handler receives the original argument text. |
| A player joins a battleroom through Cascade | The player receives one private proxy tip and one private room tip after admission. Other players receive neither. |
| A Cascade plugin registers `help` | The entry tip still shows `/help`, which reaches the Avalon built-in. The plugin's `help` requires its source prefix. |
| One navigable room is open and another is full, stale, or private to other players | The entry message and `/rooms` show only the room available to the joining player. |
| An authorized player can join a room whose external access is disabled | The room appears in `/rooms` and can be joined via `/goto`. |
| Avalon enables external access without selecting a mode | A stock client joins the exact room by short code and the official lobby has no entry for it. |
| A room overrides the server's code-only default to enable the lobby entry | Cascade owns one official entry. A stock client can click the entry or type the short code to reach the exact room. |
| A listed room fills up or starts a match | The listing shows its status and actual joinability when supported. Cascade temporarily withdraws the entry if it cannot represent the nonjoinable state. |
| Avalon switches a listed room to code only | The listing is withdrawn and the original short code still reaches the room. |
| Avalon disables external access or the room's route disappears | Cascade removes the listing and revokes the Direct Join code. A stale listing or code cannot route to a different room. |
| Registration completes before room entry, room entry is rejected, or an admission notification is repeated | Registration and rejection produce no entry tip. A repeated notification produces no duplicate tip. |
| A player joins Avalon directly | The player receives the private Avalon room tip. |
| The player lacks permission to start the match | The Avalon entry tip gives the help command and omits the start example. |

The versioned wire definitions for command catalog compatibility, battleroom entry notification, room visibility and public publication, and plugin invocation belong in the backend and plugin contracts when this draft is approved. The existing [backend control-plane contract](Cascade-Backend-v1.md) and [Cascade](../../api/openapi/cascade-plugin-v1.yaml) and [Avalon](../../api/openapi/avalon-plugin-v1.yaml) plugin OpenAPI definitions describe the currently published interfaces.
