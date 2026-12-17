# Armorial RW — independent authentication and lobby discovery

**Research draft · 2026-12-17.** Armorial RW is a working name. This proposal describes the next protocol alongside the [existing Arena integration](../Cascade/RW-Arena-Lobby-Draft.md). It changes no deployed interfaces.

## Confirmed product requirements

- The injector works independently of any particular launcher. Verify the user online before starting the game in online mode.
- A connection has an online identity only when the client and the game server use the same verification service and both complete the check for that connection. Associate the stock registration with the verified player for that session.
- First expose a source-independent credential input API to the Java agent. The target supports both externally supplied credentials and browser sign-in. Neither product is a prerequisite for defining the handoff.
- An Armorial account can own multiple independent RW profiles. Use one selected profile per online launch.
- The satellite reports verification. Each game server decides whether to admit offline players and how to handle local accounts, commands, reconnects and permissions.
- Replace the internet list with trusted Cascade lobbies. Choose rooms after entering a lobby.

| Client | Game server | Result for this connection |
| --- | --- | --- |
| Service A | Service A, both checks succeed | Verified online player and server. Admission still depends on room policy. |
| Service A | Service B | Offline relative to each other, even if both use the same Core. No cross-service lookup. |
| Stock or no user session | Service A | Offline player. A stored binding or chat login cannot assert online verification. |
| Service A | Stock | Offline server. Keep online credentials and role data private. |
| Stock | Stock | Ordinary RW. |
| Any attempted online connection | Missing, failed or expired proof | No online identity. End that attempt. A separate offline connection is subject to the server's guest policy. |

## Independent service boundary

| Participant | Responsibility |
| --- | --- |
| [Armorial Core](../../api/openapi/hrpauth-business.yaml) | Account login, second factors, OAuth authorization, account status and service credentials. |
| Armorial RW satellite | Publish service metadata and the trusted directory. Authenticate launches, resolve the online player, arbitrate connection proofs and revoke sessions. Own its database, expiry workers and API lifecycle. |
| RW injector | Implement the client protocol inside the opted-in game process. Fetch metadata and list, check destinations, complete the client half of the proof and adapt native registration. |
| Cascade | Implement the server half as a native Go integration. Verify the player through its own configured satellite, enforce admission and route the player. No Java agent is required on the proxy. |
| [Avalon and Helper](../Cascade/Cascade-Backend-v1.md) | Enforce game admission, seats, room permissions and simulation. Keep account credentials outside the engine. |
| Arena | Optional consumer. Matchmaking and settlement remain separate. A player can launch, refresh, join and transfer with Arena desktop and Arena Server both absent. |

Use the Core satellite lifecycle demonstrated by Armorial-Ygg `controllers/startup_controller.go::RegisterService`. Register presence with a dedicated service name, advertise public RW metadata, register explicit relay rules when using Core relay and authenticate internal callbacks separately. Presence by name alone confers no permission to list a server or verify players. Expose separate liveness and readiness signals. A missing verifier, database or service identity must prevent new online grants.

### Trust and discovery

Each side explicitly selects its trusted HTTPS API root. Publish a stable issuer identifier, display name, supported protocol versions, game builds, capabilities and directory freshness limits there. Pin the configured trust domain and canonical root across login, ticket redemption, directory and session checks. Deployments may share replicas only if they share that logical authority and atomic session state. Matching display names, self-declared issuer strings, common Core accounts or identical DNS suffixes prove nothing.

The client never selects an authority supplied by a game server. The server never calls a client-supplied URL. Reject redirects on credentialed operations. Keep the public root configurable independently of a launcher and of mod distribution. Distribute an adapter compatibility manifest separately from trust configuration. Late attachment cannot satisfy the pre-launch check.

### Trusted internet list

Use the current [private lobby projection](../../api/openapi/cascade-proxy.yaml) with a satellite-owned allow-list of Cascade principals, deployments, default backends, lobby IDs and public endpoints. Poll independently of players. Start with the existing 5 s poll and 15 s freshness limit. Filter stale, full, unhealthy, disabled, incompatible and in-game sources. Retain healthy peers during partial failure. Distinguish a trustworthy empty list from losing every configured source.

Serve an anonymous snapshot with observation and expiry times and at most 64 rows in 64 KiB. Include stable lobby ID, label, host, port, occupancy, capacity, game build and verification protocol version. Exclude players, room codes, account data and private addresses. Keep the existing 15 UTF-16 unit label limit. Version any new fields because the installed clients validate the current schema.

The injector refreshes on native Multiplayer open and Refresh. Apply only the latest result on the UI thread. Clear managed rows on failure, preserve independent LAN rows, and recheck the selected ID and exact endpoint at confirmation. Never merge the official internet list or use it on outage. Keep room selection, invitations, assignments and transfers inside Cascade. A listing neither proves login nor reserves a seat.

Keep discovery separate from authentication. For the first version, offer the online path for an exact trusted directory selection or a verified transfer. Ordinary LAN and manual Direct Join retain stock behavior. A future private server could enroll with the same issuer without publishing a lobby. That requires an authenticated endpoint lookup before an online Direct Join. Pasting an address alone must never trigger account authorization.

## RW profiles

Follow the account and character split in [Armorial-Ygg](../../api/openapi/hrpauth-yggdrasil-business.yaml) and the [Yggdrasil profile and session model](https://yushijinhun.github.io/authlib-injector/zh/Yggdrasil-服务端技术规范.html). RW owns a separate set of profiles. A player needs no Minecraft profile. These are proposed lifecycle semantics for the confirmed multi-profile requirement.

| Object | Meaning and authority |
| --- | --- |
| Core account | Private owner of zero or more RW profiles. Only Core authenticates the account. |
| RW profile | Stable identity keyed by `(issuer, profile_id)` with a service-issued UUID and current name. Its ID survives rename and device changes. Never derive it from a login, nickname, game digest or Minecraft UUID. |
| Available profiles | Owner-only list of eligible profiles. A default is a preselection hint. Reading the list has no creation side effect. |
| Selected profile | One explicit active profile in the launch credential. The service verifies ownership. Changing the default cannot switch a running session. |
| Server verification result | The verified profile ID and canonical name for the consumed connection. No sibling profiles, Core bearer, private owner attributes or policy decisions. An offline result carries no verified profile. |

- **Manage.** Propose level 1 operations to list, create, rename, select a default, disable and restore one's own profiles. Start with no profiles. Prompt creation when empty. With multiple profiles, the login provider confirms the intended choice before issuing a credential. A command-line provider may supply an explicit choice. Reserve retired IDs permanently. Treat profile limits, name normalization and retention periods as separate policy settings.
- **Join.** Bind issuance, redemption, session renewal, join, consume and transfer to the selected profile. Reject even an owned sibling substituted after issuance. Recheck active status and ownership before each new grant. Disabling a profile revokes its pending grants and sessions without revoking its siblings. Account-wide revocation invalidates all of them.
- **Represent.** Supply the canonical profile name to the server integration. Never treat editable native text as a verified name. Keep the verification indicator independent of names and chat. A server may display local aliases or enforce its own name policy. It owns bans, permissions, simultaneous-login rules and responses to revocation during play.
- **Integrate.** A profile lookup can resolve an ID or name but cannot verify a live player. Keep any future Core account resolution for authorized Arena matching or settlement behind a separate scoped operation. No public reverse lookup of a player's other profiles.

## Pre-launch verification

The first delivery boundary is the [Java agent credential input API](Credential-Input-v1.md). External programs can supply credentials without an Arena process. A browser provider can later produce the same input before RW main runs. Neither path puts a login screen, account store or dependency on a particular shell into the game protocol.

### Proposed open handoff

1. The login client obtains a human Core session through the existing login flow or a registered public OAuth client with authorization code and PKCE S256. No general-purpose client secret belongs in an injector or public launcher. The satellite verifies the credential online with Core, checks account eligibility and resolves the selected RW profile before authorizing launch.
2. Issue a short-lived single-use launch ticket bound to issuer, selected profile, supported build and a fresh launch nonce. Pass only the public API root and protocol version in agent configuration. Pass the ticket through an inherited private stream, then close it. No Core access token, refresh token, password or service credential enters the game. The external client can exit after delivery.
3. In startup mode the injector validates metadata, redeems the ticket once over HTTPS, installs the required hooks and allows game startup only after success. A browser option would converge on the same redemption step. A missing hook, expired ticket or unreachable service stops online startup. Allow a deliberate fresh stock launch.
4. Keep a bounded RW session in memory with only the right to join as this profile. The game process can read that credential, so it must carry no account-management or server privileges. Require live session validation for approval and recheck revocation at consume. Revoke on explicit logout, account disablement or replacement. Expiry or revocation blocks new admissions and transfers. The game server decides what to do with an existing connection. Closing an external launcher alone is independent of logout.

```mermaid
sequenceDiagram
    participant L as Login client
    participant S as Armorial RW
    participant C as Armorial Core
    participant I as RW injector
    participant G as Cascade
    participant V as Avalon
    L->>S: Request launch for selected profile
    S->>C: Verify human account
    C-->>S: Verified account
    S->>S: Check selected profile ownership
    S-->>L: One-use launch ticket
    L->>I: Private handoff before RW main
    I->>S: Redeem ticket
    S-->>I: Limited RW session
    Note over L,I: External login client may exit
    I->>S: Refresh public list
    S-->>I: Trusted lobbies
    I->>G: TLS to selected lobby
    G->>S: Register socket challenge
    S-->>G: Registered
    G-->>I: Challenge
    I->>S: Join with player session and challenge
    S-->>I: Approved for this destination
    G->>S: Consume once as originating server
    S-->>G: Verified profile ID and name
    G-->>I: Ready
    I->>G: Native preregistration and registration
    G->>V: Bind effective game identity before forwarding registration
```

## Connection proof

Retain the bounded framing and same-port TLS behavior of [transport v1](../Cascade/RW-Arena-Transport-v1.md). Negotiate a distinct version for the new semantics. Neither side may reinterpret legacy frames as new proof.

1. The injector verifies the selected host's certificate and DNS name. Cascade checks the actual listener, version, deployment and route. Each party uses its own trusted satellite configuration.
2. Cascade creates a fresh attempt and challenge for that live TLS socket. It registers a digest and the exact destination through its authenticated service channel. Bind the attempt to the verified principal and a 30 s deadline. Reveal the challenge only on that socket.
3. The injector submits the challenge to its own satellite over HTTPS with a valid RW session and the independently selected destination. The satellite checks launch state, subject, issuer, destination, registered principal, route and expiry. Successful approval tells the injector that its service recognized this server. A server's assertion of success is insufficient.
4. Only the original Cascade principal can atomically consume that approval for the same attempt and socket. Return the selected RW profile from server state. No client-supplied account ID is trusted. Before consumption, report pending within the deadline. After consumption, never return the grant again. An uncertain result requires a fresh connection.
5. Cascade sends readiness only after successful consumption. The injector requires both its own approval and readiness. Continue over the same TLS socket. Complete the engine identity checks below before granting player privileges. A redirect or successful handshake alone does not establish room membership.

Each transfer, return and reconnect needs a fresh proof. Constrain a transfer by the previous consumed attempt, active launch, selected profile, deployment, advertised destination and server-side route authorization. Preserve the existing same-native-server-UUID transfer restriction until a real cross-UUID roster test proves that identity, seats and permissions survive safely. No timeout, certificate error or rejected proof triggers an automatic plaintext retry.

## Mapping the engine identity

Distinguish the Core account, the selected RW profile scoped to its issuer, the client-asserted registration digest and the effective game ID seen by the engine. The native digest proves neither ownership nor account continuity. Do not collect the underlying machine identifier. A successful join binds the verified profile to that socket's registration. Discard the association on disconnect. Never consult legacy quick-login, name, IP or a durable device claim as online proof.

**Proposed compatibility experiment.** Give each verified profile a stable, opaque game ID scoped to the issuer and Cascade deployment, in the native 64-hex format. Have Cascade apply the server-authorized value to the forwarded registration before the engine sees it. Preserve the original value only in the live connection context. A server that accepts offline players needs to prevent native IDs from impersonating verified profiles. Separate namespaces or separate backends are integration options. The satellite does not control local admission, `/login`, `/claim` or quick-login policy.

The effective ID used for room eligibility, the forwarded registration, the [gateway JWT subject](../Cascade/Cascade-Backend-v1.md#identity-jwt), the Helper event and the roster must agree. Keep Core UUID and account state out of the JWT. Preserve the five-second pending-session deadline by finishing the network proof before opening the backend. Reject duplicate registrations. Freeze the effective identity through navigation and authorize each new socket separately.

Current Cascade forwards the original registration bytes. Projection would change that behavior. Prove compatibility with the unmodified engine, including string encoding, client reconnect, hosted creator rights and result attribution, before selecting this approach. If incompatible, design a versioned identity mapping with Avalon and Helper. Never substitute just the JWT subject. No changes to shared semantics are authorized by this draft.

## Contract migration

This is a research draft. The existing [Arena OpenAPI](../../api/openapi/matchcorearena-business.yaml), [Cascade OpenAPI](../../api/openapi/cascade-proxy.yaml), [error registry](../../api/error-codes.md) and [v1 launch protocol](../Cascade/RW-Arena-Transport-v1.md) continue to govern existing implementations. Specify the satellite in its own OpenAPI document before implementation. No route is registered or retired here.

| Existing surface | Destination |
| --- | --- |
| Arena `GET /api/rw/lobbies` | Satellite public directory, level 0. Add public service metadata separately. |
| Arena `POST /api/rw/approval` | Client join using a limited player session issued after level 1 authentication. Specify the delegated session credential separately from a general Core bearer. |
| Arena `POST /api/rw/service/challenges/{register,consume}` | Satellite server checks, level 2. Use resource-bound service principals with `rw_challenge_register` and `rw_challenge_consume`. |
| Arena `POST /api/rw/bindings/{status,decision}` and `POST /api/rw/service/bindings/pending` | Legacy ownership workflow only. No equivalent needed for a connection-scoped mapping. |
| Cascade `GET /api/rw/lobby-projection` | Retain on Cascade. Satellite reads with a distinct level 2 principal bound to the destination Cascade and `rw_lobby_read`. |
| Cascade `POST /api/rw/bindings/decision` | Keep isolated for legacy decisions. Do not grant the new service binding-write scopes. |

- Use dedicated Core verifier credentials for `/internal/verify-token`. Check human subject separately from service token resource, operation scope and verified client identity. The Core resource feature at `b104e4b` applies to service tokens. It does not automatically create a player session restricted to RW.
- Use the shared business envelope with `data`, `meta.request_id` and registered errors. Extend the registry and drift checker with the new OpenAPI. Extract shared RW schemas before removing cross-file references from Cascade to Arena. Version the injector handoff and game frames alongside the API.
- Use atomic single-use transitions across replicas. Store only digests of redeemable secrets. Bound pending attempts per source, account and service principal. Expire abandoned launches and attempts, including after restart. Log stage, request ID and outcome without raw credentials, challenges, names, registration identifiers or account identifiers.
- Migrate configurations and service principals explicitly. Start a separate empty store for short-lived state. Drain pending decisions against their original authority. Never import old attempts, infer online ownership from old claims or dual-write decisions. Keep historical binding data intact. Require a reviewed migration for historical bans, admin grants or stats that depend on the old ID.
- Withdraw discovery and new admissions before draining an issuer. Keep existing sessions on their original authority. Roll back by explicit configuration after drain. Never replay a grant against Arena or silently fall back to an older protocol. Removing shared interfaces requires separate owner approval.

## Acceptance before rollout

| Exercise | Required observation |
| --- | --- |
| Independent startup | A non-Arena client completes startup, refresh, join, transfer and return with all Arena processes absent. Invalid authorization fails before the stock game starts online. |
| Two issuers | Test client A with server A, client A with server B sharing the same Core, and each side alone. Only the first pair with a fresh successful check may receive online status. |
| Profile selection | Use profiles P and Q of one owner on the same installation. Changing the default leaves P active. Substituting Q in a P launch fails. Starting Q separately yields Q. A renamed P on a second device keeps its ID. Disabling P blocks P without affecting Q. |
| Server autonomy | With identical offline results, one server admits a local player and another refuses. Neither receives a verified profile. Local login does not change the satellite verdict. |
| Session replay | Wrong destination, stale launch, second socket, foreign principal, duplicate consumer, expired challenge, lost consume response and logout during admission cannot produce another online grant. |
| Native UI | No official list requests on enhanced refresh. Test empty, partial outage, all sources unavailable, stale confirmation and LAN coexistence. Native Host and unrelated master actions retain stock behavior. |
| Real room | Check the effective ID and name through registration, gateway, Helper, Avalon roster and permissions. Change computer, switch accounts on one computer, reuse a nickname and present the same native ID offline. No seat, ban, score or privilege may cross identities. |
| Withdrawal | Check that existing play survives directory withdrawal, new admission stops, credentials stay separated and historical records survive rollback. |

Further candidates after the first release include a player-visible session list with revocation, an issuer and verification indicator outside editable names, compatibility diagnostics, and scoped participant references for match results. Publishing player-hosted rooms, official master replacement beyond `list`, automatic LAN discovery and a second launcher product are separate projects.

## Evidence behind the split

### What the Minecraft pair actually does

The [launcher specification](https://yushijinhun.github.io/authlib-injector/zh/启动器技术规范.html) describes an API root and discoverable metadata. In upstream [Premain](https://github.com/yushijinhun/authlib-injector/blob/879c6cbfce848f37e7da656d59a20cb93bd7102b/src/main/java/moe/yushi/authlibinjector/Premain.java), the agent passes its argument to [bootstrap](https://github.com/yushijinhun/authlib-injector/blob/879c6cbfce848f37e7da656d59a20cb93bd7102b/src/main/java/moe/yushi/authlibinjector/AuthlibInjector.java). The [redirector](https://github.com/yushijinhun/authlib-injector/blob/879c6cbfce848f37e7da656d59a20cb93bd7102b/src/main/java/moe/yushi/authlibinjector/httpd/DefaultURLRedirector.java) maps the session host to that root. The agent has no dependency on a particular launcher.

Mojang authlib 1.5.21 already has `YggdrasilMinecraftSessionService::joinServer` and `hasJoinedServer`. The [Yggdrasil protocol](https://yushijinhun.github.io/authlib-injector/zh/Yggdrasil-服务端技术规范.html) separates login, the client's declaration for one connection and the game server's check. Armorial-Ygg implements the latter two in `controllers/yggdrasil_controller.go::Join` and `HasJoined` at `9949207`. The RW handoff deliberately pins a single profile more strictly than the local Ygg implementation, whose `Join` can accept another profile owned by the same account. A failed check cannot establish online identity. Whether to admit guests is a server policy. RW needs both ends of the session protocol because its stock engine lacks these calls. It needs no Minecraft credentials, profile database or skin protocol.

### What the RW executable supplies

Inspected the [pinned Linux 1.15 build 176](../Cascade/RW-Arena-Lobby-Draft.md#desktop-compatibility-evidence) with `javap`. Under `com.corrodinggames.rts.gameFramework`, `j.ad::Z` concatenates the persisted `networkClientId` and the server UUID learned during preregistration. `f::e` produces the 64-character uppercase hexadecimal SHA-256 digest carried in registration. The client ID can be regenerated. No account proof enters this calculation.

An offline probe on 2026-12-17 called the original digest helper in the bundled JVM on four synthetic inputs. Repeating the pair reproduced the value. Changing either component changed it. All matched independent SHA-256 calculations. This checked the digest only. The earlier [two-room evidence](../Cascade/RW-Arena-Lobby-Draft.md#implementation-checkpoints-and-release-evidence) covers actual game traffic.

| Stock master action | Build 176 worker | Proposed treatment |
| --- | --- | --- |
| `list` | `j.q` | Replace the internet refresh before the two master requests fan out. Populate native rows with one complete snapshot. |
| `get` | `j.ab` | Leave stock lookup alone. Directory rows carry an approved destination and require no master lookup. |
| `add`, `update`, `remove` | `j.y`, `j.aa`, `j.z` | Keep native hosting separate. None grants a trusted listing. |
| `self_info`, `error_report` | `j.p`, `j.v` | Leave stock behavior alone. Keep service secrets and online identity out of stock diagnostics. |

### Where the current design couples components

| Checkout | Evidence | Consequence |
| --- | --- | --- |
| MatchCoreArena-Client `c936c1e` | `internal/handlers/rw.go::LaunchRW` calls `internal/services/rw.go::PinSession`. | The local session check alone cannot prove that Core would still accept a login before game start. |
| RW-Mod-Injector `b2e53fa` | `InjectorAgent.java::premain` selects `arena-enhanced`. `ArenaRuntime.java::start` installs hooks through a live desktop channel. | Preserve native list, confirmation and TLS hooks. Remove the desktop lifetime dependency from the new protocol. |
| MatchCoreArena-Server `7d42e67` | `internal/service/rw_directory.go::Snapshot` and `internal/service/rw_attempts.go::Consume` implement discovery and one-use decisions. | These are reusable satellite responsibilities. Arena does not own the durable claim. |
| Cascade `ec3c761` | `internal/proxy/session.go::bindArenaPlayer` compares a verified account with a stored game ID. `internal/database/rw_arena.go::ApplyRWArenaBindingDecision` commits ownership. | Moving only Arena's HTTP handlers would retain machine-dependent ownership. |
| Avalon-Helper `3f049d38` and Avalon `bdbbd1a` | `GoBridge.kt::profileJson` emits the engine ID. `internal/net/gameserver/registry.go::handleHelperEvent` copies it. `internal/game/manage/playermanage.go::AddAbstractPlayer` reuses players and restores admin state by ID. | Identity separation must reach the engine and roster. A boolean at the proxy alone cannot isolate seats or privileges. |
