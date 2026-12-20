# Gyllir — independent authentication and lobby discovery

> **Status note · 2026-12-20.** SamuelClient v0.4.0 is the released desktop launcher and RW provider (Armorial Core OAuth plus scoped `rw.profiles`/`rw.launch` grants). The standalone launcher path referenced below is withdrawn ([Standalone-Login-v1](Standalone-Login-v1.md)), and the Arena desktop provider is retired ([Arena launch](../Cascade/RW-Arena-Lobby-Draft.md)). Where this draft refers to both providers, the standalone launcher, an Arena provider or Arena desktop, read the shipped product as SamuelClient only; the body below is otherwise unchanged.

**Implementation draft · 2026-12-18.** This proposal describes the next protocol alongside the [existing Arena integration](../Cascade/RW-Arena-Lobby-Draft.md). It changes no deployed interfaces.

The [complete follow-up specification](Online-Lobbies-and-Invitations.md) governs system host presentation, online profile compatibility, the next directory, exact joins, display and release acceptance. It takes precedence over earlier design options for these features. Existing interface versions remain in force until their successors ship.

## Implementation status

[Standalone sign-in v1](Standalone-Login-v1.md) is planned. RW-Launcher at `a079eaa` still contacts Core and RW. The new account operations move Core interaction to RW and leave Arena, the agent handoff and socket verification compatible. Earlier game integration runs below do not exercise this new login flow.

The independent satellite, Linux agent handoff, Cascade v2 game ingress and Arena provider have working opt-in paths. Cascade advertises its v2 compatibility on scoped lobby projection response headers. Its local `armorial_require_online` policy controls whether offline connections may register. The opt-in identity projection reserves a native ID prefix and scopes the remaining digest to the issuer, deployment and profile with a configured 32-byte key. Keep that key stable within a deployment.

An isolated run without Arena Desktop or Arena Server used the bundled Java 8 build 176 client, the satellite, TLS, Cascade and two genuine Avalon rooms with Helper. Invalid authorization stopped before game main. Native lobby confirmation reached the real room roster with the canonical Unicode profile name and projected ID. The same client completed fresh proofs when moving from GW01 to GW02 and returning to GW01. The roster ID stayed stable. A stock registration replaying that effective ID was refused. The same checks passed with a real isolated Core using provisioned verifier and projection credentials and a seeded human bearer. Two issuers sharing that Core refused cross-issuer admission. Marking the test account for deletion blocked validation of its active launch.

A withdrawal run confirmed that discovery became empty while the admitted player remained in the room and could transfer and return. Two satellite instances sharing disposable MariaDB enforced a single consumer for each approval and a single winner for competing rotations. The Arena Go provider reused a login across launches, allocated distinct launch IDs and revoked its saved family. Two separate Arena Go processes also reused the selected profile and bearer through the system keyring. The second process revoked the family and erased the keyring item.

Open rollout checks include interactive Arena sign-in with the packaged desktop, production trust and service-principal provisioning, hosted-creator privileges and result attribution. The projection remains opt-in while those checks are pending.

### Opt-in settings

- The satellite configuration identifies its `issuer`, `public_root`, `core_root` and dedicated `core_client_id`. Its source list pins each Cascade client ID, deployment, default backend, lobby and allowed game endpoint. Each source has its own outbound projection credential with `rw_lobby_read`. The verifier requires `ops.token.verify` and `ops.rw.accounts.read`. All replicas of an issuer share the same transactional store.
- Cascade selects v2 with `rw_arena.armorial_issuer`, `rw_arena.api_url` and `rw_arena.authorization_resource`. The resource equals the canonical satellite root. Its dedicated authorization client uses `rw_challenge_register` and `rw_challenge_consume` for socket proofs. A publisher with hosted rooms also obtains a separately scoped `rw_invitation_manage` token for room invitations. The projection retains its own resource and caller. The deployment sets `RW_ARMORIAL_IDENTITY_KEY` to its stable 32-byte hex key. Compatible jump routes retain the pinned native server UUID restriction. The optional `rw_arena.armorial_require_online` flag controls its local guest admission.
- The planned standalone launcher accepts only a trusted HTTPS `api_root`. Fetch and pin the issuer there, require `standalone_login_v1` and stop for confirmation and fresh sign-in on issuer change. Without a configured root offer stock launch only.
- Arena's optional `rw_armorial` trust configuration supplies `api_root`, `issuer` and the authorized `arena_origin`. It enables the online launch action independently of the legacy Enhanced setting. Providers outside Arena use the [same agent credential input](Credential-Input-v1.md).


## Confirmed product requirements

- The injector works independently of any particular launcher. Verify the user online before starting the game in online mode.
- A connection has an online identity only when the client and the game server use the same verification service and both complete the check for that connection. Associate the stock registration with the verified player for that session.
- First expose a source-independent credential input API to the Java agent. The target supports both externally supplied credentials and browser sign-in. Neither product is a prerequisite for defining the handoff.
- An Armorial account can own multiple independent RW profiles. Use one selected profile per online launch.
- The satellite reports verification. Each game server decides whether to admit offline players and how to handle local accounts, commands, reconnects and permissions.
- Both peers participate in the same Gyllir network. Gyllir owns its internet list, publication, and short codes independently of official RW services. The first release accepts both Cascade and standalone Avalon publishers. List lobbies and public rooms. Keep private rooms invitation-only.
- The agent applies the selected profile to isolated RW preferences before game main. Preserve the Original installation's preferences.

The following matrix describes verification at the compatibility boundary. Only two peers using the same issuer can participate together in Gyllir. A stock client using the separate Avalon lobby prompt remains outside that network. Never select a compatibility path automatically when a Gyllir operation fails.

| Client | Game server | Result for this connection |
| --- | --- | --- |
| Service A | Service A, both checks succeed | Verified online player and server. Admission still depends on room policy. |
| Service A | Service B | Reject the Gyllir attempt even if the services share Core. No cross-service lookup. |
| Stock or no user session | Service A | Offline player. A stored binding or chat login cannot assert online verification. |
| Service A | Stock | Offline server. Keep online credentials and role data private. |
| Stock | Stock | Ordinary RW. |
| Any attempted online connection | Missing, failed or expired proof | No online identity. End that attempt. A separate offline connection is subject to the server's guest policy. |

## Independent service boundary

| Participant | Responsibility |
| --- | --- |
| [Armorial Core](../../api/openapi/hrpauth-business.yaml) | Account login, second factors, OAuth authorization, account status and service credentials. |
| Gyllir satellite | Publish service metadata and the trusted directory. Authenticate launches, resolve the online player, arbitrate connection proofs and revoke sessions. Own its database, expiry workers and API lifecycle. |
| [Standalone launcher](Standalone-Login-v1.md) | Sign in through RW, keep RW account credentials in Go, select a profile and hand off a game launch. |
| RW injector | Implement the client protocol inside the opted-in game process. Fetch metadata and list, check destinations, complete the client half of the proof and adapt native registration. |
| Cascade | Publish the network directory, perform ingress verification, select a registered target and execute transfers. Matchmaking belongs to an independent plugin. |
| [Avalon and Helper](../Cascade/Cascade-Backend-v1.md) | Avalon owns lobby interactions, game admission and permissions. Standalone Avalon also publishes and verifies directly. Helper runs the engine and never receives account credentials. |
| Arena | Optional consumer. Matchmaking and settlement remain separate. A player can launch, refresh, join and transfer with Arena desktop and Arena Server both absent. |

Use the Core satellite lifecycle demonstrated by Armorial-Ygg `controllers/startup_controller.go::RegisterService`. Register presence with a dedicated service name, advertise public RW metadata, register explicit relay rules when using Core relay and authenticate internal callbacks separately. Presence by name alone confers no permission to list a server or verify players. Expose separate liveness and readiness signals. A missing verifier, database or service identity must prevent new online grants.

### Trust and discovery

Each side explicitly selects its trusted HTTPS API root. Publish a stable issuer identifier, display name, supported protocol versions, game builds, capabilities and directory freshness limits there. Pin the configured trust domain and canonical root across login, token exchange, directory and session checks. Deployments may share replicas only if they share that logical authority and atomic session state. Matching display names, self-declared issuer strings, common Core accounts or identical DNS suffixes prove nothing.

The client never selects an authority supplied by a game server. The server never calls a client-supplied URL. Reject redirects on credentialed operations. Keep the public root configurable independently of a launcher and of mod distribution. Distribute an adapter compatibility manifest separately from trust configuration. Late attachment cannot satisfy the pre-launch check.

### Trusted internet list

This section describes the existing lobby-only view. See the next section for the new directory requirements.

Use the current [private lobby projection](../../api/openapi/cascade-proxy.yaml) with a satellite-owned allow-list of Cascade principals, deployments, default backends, lobby IDs and public endpoints. Poll independently of players. Start with the existing 5 s poll and 15 s freshness limit. Filter stale, full, unhealthy, disabled, incompatible and in-game sources. Retain healthy peers during partial failure. Distinguish a trustworthy empty list from losing every configured source.

Serve an anonymous snapshot with observation and expiry times and at most 64 rows in 64 KiB. Include stable lobby ID, label, host, port, occupancy, capacity, game build and verification protocol version. Exclude players, room codes, account data and private addresses. Keep the existing 15 UTF-16 unit label limit. Version any new fields because the installed clients validate the current schema.

The injector refreshes on native Multiplayer open and Refresh. Apply only the latest result on the UI thread. Clear managed rows on failure, preserve independent LAN rows, and recheck the selected ID, exact endpoint and mode at confirmation. Normal is the default for each lobby source. A server manager must explicitly set the source's `enhanced` option and provision Cascade verification to publish it as Enhanced. Clients supporting `normal_lobbies_v1` request `view=all` and use the stock game connection for normal rows. The original directory view continues to list only Enhanced-compatible rows. Never merge the official internet list or use it on outage. A listing neither proves login nor reserves a seat.

### Gyllir directory and invitations

The [independent authority decision](https://github.com/CoreMatch/Armorial-Gyllir/blob/main/knowledge/0001-independent-rw-authority.md) supersedes the earlier list-only approach. The following requirements govern the next directory revision. The current [v1 lobby response](../../api/openapi/armorial-rw-business.yaml#/components/schemas/DirectorySnapshot) and [v2 socket frames](Socket-Transport-v2.md) remain unchanged. Specify new operations and versioned fields before deployment.

Follow the [lobby and transfer prerequisite](../Cascade/Avalon-Lobby-and-Cascade-Transfers.md). A deployment has one public entry point for each destination. Behind Cascade, the proxy publishes the reachable route and the owning Avalon supplies room state. A standalone Avalon can register directly, obtain codes, publish rooms and verify Enhanced connections with Cascade and MCA absent. Both support Normal and Enhanced. Preserve the existing default of Normal. In both modes the client and server use the same Gyllir issuer for discovery. Only Enhanced proves online identity on the game connection.

1. **Register.** Authenticate each Cascade or standalone Avalon publisher and restrict publication to its authorized public endpoints. Bind a listing to the issuer, publisher, destination and exact lobby or room instance. Never expose backend addresses, reservation IDs, player data or handoff tickets. Treat registration and permission to verify players separately.
2. **Allocate.** Gyllir issues one active code per registered destination across both publisher types under the issuer. Preserve the current one-letter and four-digit input convention, ignoring case and surrounding whitespace. A retry for the same instance returns its active code. A publisher cannot choose a code. Use a bounded renewable lease for reachability. Reserve the stable public lobby code across restarts and downstream changes. Retire a room code with its generation and prevent stale resolutions from selecting a replacement. An outage cannot create a second namespace. Fail operations requiring Gyllir when it is unavailable.
3. **Publish.** List participating lobbies and public rooms. For delegated rooms respect [external access and exact binding](../Cascade/Cascade-Backend-v1.md#exact-room-binding-for-publication). Disable both paths for disabled rooms. A new [player room](../Cascade/Cascade-Relay-Rooms-Spec.md) becomes eligible for an invitation after confirmed creator admission. Keep it unlisted until the host publishes it. Changing visibility preserves its active code. Never leak private rows through browsing, search or pagination.
4. **Join.** Resolve short codes from native Multiplayer → Direct Join at the configured issuer before the stock Relay expansion runs. Revalidate the destination, instance, mode and joinability on selection. A public row and its code must reach the same destination. The public entry point checks current authorization and the owning Avalon checks admission. A code grants no seat, host rights or verification. Reject stale, unknown, full, withdrawn or mismatched destinations explicitly. Never redirect to another room, the default lobby or an official service. Preserve LAN and literal host and port input independently of code lookup. An address alone cannot authorize an account.
5. **Display.** Show the active invitation to every modified client in the room, including guests, in the upper-right native battleroom information area. Preserve map and game details. Clear the code on departure, expiry, withdrawal or room change. For stock clients send a private message on admission and retain code entry in the Avalon lobby. This compatibility path uses the same active invitation. Stock lobby input accepts only codes owned by that public entry. Stock Direct Join cannot resolve a Gyllir code.
6. **Isolate.** Gyllir mode must make zero requests to official RW services, including DNS lookups for Relay expansion. Keep unsupported operations local or return an explicit error. Apply this to normal operation, errors and retries. Keep Original launch separate. The [stock publication adapter](../../api/openapi/cascade-publication-v1.yaml) describes a different deployment path. A Gyllir lease must never claim official stock lookup compatibility.

The build 176 Direct Join popup calls `Root.joinServerFromPopup`. The stock connector expands a bare code such as `A1234` to an official Relay host before dialing. The battleroom calls `Multiplayer.refreshUI` to write `j.ad.at()` into `infoDiv`. In an isolated bundled-JVM probe only the combination of local server and Relay flags rendered the supplied Relay message. Render the code alongside the original text without sending a become-server packet, changing host authority or treating chat as a trusted code source.

## RW profiles

Follow the account and character split in [Armorial-Ygg](../../api/openapi/hrpauth-yggdrasil-business.yaml) and the [Yggdrasil profile and session model](https://yushijinhun.github.io/authlib-injector/zh/Yggdrasil-服务端技术规范.html). RW owns a separate set of profiles. A player needs no Minecraft profile. These are proposed lifecycle semantics for the confirmed multi-profile requirement.

| Object | Meaning and authority |
| --- | --- |
| Core account | Private owner of zero or more RW profiles. Only Core authenticates the account. |
| RW profile | Stable identity keyed by `(issuer, profile_id)` with a service-issued UUID and current name. Its ID survives rename and device changes. Never derive it from a login, nickname, game digest or Minecraft UUID. |
| Available profiles | Owner-only list of eligible profiles. A default is a preselection hint. Reading the list has no creation side effect. |
| Selected profile | One explicit active profile in the launch credential. The service verifies ownership. Changing the default cannot switch a running session. |
| Server verification result | The verified profile ID and canonical name for the consumed connection. No sibling profiles, Core bearer, private owner attributes or policy decisions. An offline result carries no verified profile. |

- **Manage.** Propose level 1 operations to list, create, rename, select a default, disable and restore one's own profiles. Start with no profiles. Prompt creation when empty. The provider resolves the intended profile before requesting a credential. A command-line provider may supply an explicit choice. Reserve retired IDs permanently. Apply the [lossless build 176 name rules](Online-Lobbies-and-Invitations.md#lossless-names) on the next write and grant revision. Profile count and retention remain separate policies.
- **Join.** Bind issuance, validation, token refresh, join, consume and transfer to the selected profile. Reject even an owned sibling substituted after issuance. Recheck active status and ownership before each new grant. Disabling a profile revokes its pending grants and sessions without revoking its siblings. Account-wide revocation invalidates all of them.
- **Represent.** Supply the canonical profile name to the server integration. Never treat editable native text as a verified name. Keep the verification indicator independent of names and chat. A server may display local aliases or enforce its own name policy. It owns bans, permissions, simultaneous-login rules and responses to revocation during play.
- **Integrate.** A profile lookup can resolve an ID or name but cannot verify a live player. Keep any future Core account resolution for authorized Arena matching or settlement behind a separate scoped operation. No public reverse lookup of a player's other profiles.

## Pre-launch verification

The [RW player authentication OpenAPI](../../api/openapi/armorial-rw-business.yaml) defines the satellite routes. The [Java agent credential input API](Credential-Input-v1.md) is the common handoff for Arena, third-party launchers and a future browser provider. It carries the RW token itself. A launcher can exit after handoff.

### Credential lifetime

Borrow the selected profile, reusable access token, client token, refresh, validate and invalidate roles from the [Yggdrasil authentication protocol](https://yushijinhun.github.io/authlib-injector/zh/Yggdrasil-服务端技术规范.html). RW exchanges a standalone RW account session or an existing Arena user login for a single-profile game credential. Minecraft credentials have no role here.

| Value | Holder and lifetime |
| --- | --- |
| Armorial user access token | Arena uses it to list profiles, exchange and revoke. In standalone sign-in only RW handles the transient Core user tokens and immediately requests access revocation after verification. Send it only to a first-party Gyllir API root or Core relay explicitly trusted for this account. Never derive that trust from a lobby, arbitrary injector setting or metadata alone. |
| `account_token` | Standalone RW bearer for one account session. Defaults to 15 days. Only explicit renewal before expiry restarts the clock. |
| `account_client_token` | Independent launcher secret per standalone login. Required for challenge completion, account renewal and logout. Never sent to the game. |
| `rw_token` | Reusable RW bearer for one issuer, owner, selected profile and supported build. The launcher may save it across starts. The injector holds it in memory for online validation and joins. |
| `client_token` | Independent random secret generated by the login provider for one saved login. Required to refresh and allocate new launches. Keep it outside the game. |
| `token_id` | Owner revocation handle for that login, stable across rotations. It confers no authority by itself. |
| `launch_id` | New for each game process, bound to the exact token generation. It cannot refresh a token or authorize a connection by itself. |
| Socket challenge | Single use, registered by Cascade on each initial connection, transfer and reconnect. Never reuse across launches. |

### Standalone launch

Follow [standalone sign-in v1](Standalone-Login-v1.md) for the login sequence, account lifecycle and migration checks. Use the RW account bearer for profile management and exchange. Bind each issued game family to that session and cap it at the account expiry observed at exchange. Account renewal preserves the original cap. Logging out revokes only that session and its descendants, including pending approvals.

### Automatic Arena launch

1. **Use the existing account.** On an online launch, Arena's Go layer pins its current Armorial user session. The existing Arena login and second-factor flows already return Core tokens. Use the completed access token. Never exchange a password, pending login ticket, second factor, refresh token or service token. If necessary, complete the normal Arena session refresh before pinning. Original launch bypasses this flow.
2. **Select a profile.** Read `GET /v1/profiles` for the authenticated owner. Use the last successfully launched profile for this issuer and account if still active. Otherwise select the active default. With no active profiles, guide the player through creation and reload the list. A failed read is an error, never an empty list. An explicit selection overrides the remembered choice. If ownership changes after selection, stop and reload instead of launching under a different profile.
3. **Obtain a login.** Look up the protected credential store by trusted service root, issuer, Armorial account, profile ID and build. On a cache miss, generate a fresh `client_token` and automatically call `POST /v1/auth/exchange` with the Armorial user bearer, issuer, selected profile ID, build and client token. Require matching issuer, profile, build and valid deadlines. Save the returned RW login and the client token together. A cached login for another account or profile is never a fallback. If secure persistence is unavailable, use memory only.
4. **Reuse or rotate.** Use a current cached bearer directly. For an expired but refreshable login, call `POST /v1/auth/refresh` once with the old RW bearer and matching client token. Check the same token ID, issuer, profile and build before atomically replacing the cache. Past the refresh deadline, discard the stale entry and exchange with the active Armorial session. On refusal or unknown rotation outcome, stop this attempt and reconcile the saved login before retrying. Never bypass explicit logout or a disabled account via a background exchange.
5. **Start.** Call `POST /v1/auth/launch` with the RW bearer and launcher input. This verifies the account and profile online and returns a fresh launch ID. Recheck the pinned Arena session before spawning and writing the private frame. Cancel an obsolete launch on account change, logout or spawn failure. Pass only the fields defined by the agent API. Remember a successful selection by profile ID under the owning account and issuer.
6. **Validate.** The injector validates the same bearer and launch over HTTPS before RW main. It checks [isolated profile preferences](Credential-Input-v1.md#isolated-profile-preferences) before readiness and then talks directly to the satellite. Neither Arena Server nor a resident launcher participates in list refresh, join approval or verification. A browser provider can run the same flow before game main without an external launcher.

This is a proposed change to Arena's current single-origin network policy. Use an explicitly provisioned Armorial trust relationship for the Go client. Keep all credentials out of the webview. If an arbitrary third-party service is configured, do not forward the Arena session. A separate provider can supply that service's own login.

### Game credential rotation, expiry and logout

- The issuer returns absolute UTC deadlines. Before `expires_at` the bearer is current. From that instant until the exclusive `refresh_until` only refresh is eligible. At or after the latter deadline require fresh exchange. Validate and join never extend either deadline. Exact lifetimes remain issuer settings.
- Serialize refresh per saved login. Replace the old bearer and invalidate its launches and unconsumed approvals in one atomic transition across replicas. Concurrent losers cannot invalidate the winner. Do not rotate underneath a running game. A second launch uses its own launch ID. When a login expires during play, new admissions stop and the server controls the existing connection.
- Closing a game or launcher preserves the saved login. On ordinary process exit, the provider can revoke just the launch if still present. On explicit Arena logout or account replacement, cancel pending work, revoke that account's saved token families via `POST /v1/auth/revoke` before releasing its Core session, and erase local credentials. `POST /v1/auth/invalidate` also permits a holder to invalidate its current RW bearer. A failed remote revoke must be surfaced and retried with authorized credentials. Local deletion alone cannot establish remote revocation.
- Recheck account and profile eligibility at launch, validation, refresh, join and server consumption. Revocation blocks new approvals, refresh and outstanding unconsumed grants. The satellite stores only digests of RW credentials and never logs token values. The short-lived Core ticket handling rules are in [standalone sign-in v1](Standalone-Login-v1.md). A copied bearer can be used within its remaining scope. A launch ID alone offers no proof of process identity.

```mermaid
sequenceDiagram
    participant L as Arena login client
    participant S as Gyllir
    participant C as Armorial Core
    participant I as RW injector
    participant G as Cascade
    participant V as Avalon
    L->>S: List active profiles with Armorial user bearer
    S->>C: Verify account
    S-->>L: Active profiles and default
    alt No saved login
        L->>S: Exchange Armorial bearer for selected profile
        S-->>L: RW token and deadlines
    else Refreshable saved login
        L->>S: Rotate RW bearer with client token
        S-->>L: Replacement RW token and deadlines
    else Current saved login
        L->>L: Use saved RW token
    end
    L->>S: Allocate launch with RW bearer and client token
    S-->>L: Fresh launch ID and verified profile
    L->>I: RW token and launch context on private stream
    I->>S: Validate RW bearer for this launch
    S-->>I: Verified profile and expiry
    I->>I: Check isolated name and UUID, install hooks, then start RW main
    Note over L,I: External login client may exit
    I->>S: Refresh public list
    S-->>I: Trusted lobbies
    I->>G: TLS to selected lobby
    G->>S: Register socket challenge
    S-->>G: Registered
    G-->>I: Challenge
    I->>S: Join with RW token and challenge
    S-->>I: Approved for this destination
    G->>S: Consume once as originating server
    S-->>G: Verified profile ID and name
    G-->>I: Ready
    I->>G: Native preregistration and registration
    G->>V: Bind effective game identity before forwarding registration
```

## Connection proof

Retain the bounded framing and same-port TLS behavior of [transport v1](../Cascade/RW-Arena-Transport-v1.md). Use [Gyllir socket transport v2](Socket-Transport-v2.md) for the new semantics. Neither side may reinterpret legacy frames as new proof.

1. The injector verifies the selected host's certificate and DNS name. The public entry point (Cascade or standalone Avalon) checks the actual listener, version, deployment and route. Each party uses its own trusted satellite configuration.
2. The entry point creates a fresh attempt and challenge for that live TLS socket. It registers a digest and the exact destination through its authenticated service channel. Bind the attempt to the verified principal and a 30 s deadline. Reveal the challenge only on that socket.
3. The injector submits the challenge to its own satellite over HTTPS with the RW bearer, launch ID and independently selected destination. The satellite checks launch state, subject, issuer, destination, registered principal, route and expiry. Successful approval tells the injector that its service recognized this server. A server's assertion of success is insufficient.
4. Only the original verifying service principal can atomically consume that approval for the same attempt and socket. Return the selected RW profile from server state. No client-supplied account ID is trusted. Before consumption, report pending within the deadline. After consumption, never return the grant again. An uncertain result requires a fresh connection.
5. The entry point sends readiness only after successful consumption. The injector requires both its own approval and readiness. Continue over the same TLS socket. Complete the engine identity checks below before granting player privileges. A redirect or successful handshake alone does not establish room membership.

Each transfer, return and reconnect needs a fresh proof. Constrain a transfer by the previous consumed attempt, active launch, selected profile, deployment, advertised destination and server-side route authorization. Preserve the existing same-native-server-UUID transfer restriction until a real cross-UUID roster test proves that identity, seats and permissions survive safely. No timeout, certificate error or rejected proof triggers an automatic plaintext retry.

## Mapping the engine identity

Distinguish the Core account, the selected RW profile scoped to its issuer, the client-asserted registration digest and the effective game ID seen by the engine. The native digest proves neither ownership nor account continuity. Do not collect the underlying machine identifier. A successful join binds the verified profile to that socket's registration. Discard the association on disconnect. Never consult legacy quick-login, name, IP or a durable device claim as online proof.

**Proposed compatibility experiment.** Give each verified profile a stable, opaque game ID scoped to the issuer and public entry point deployment, in the native 64-hex format. Have the entry point apply the server-authorized value to the forwarded registration before the engine sees it. Preserve the original value only in the live connection context. A server that accepts offline players needs to prevent native IDs from impersonating verified profiles. Separate namespaces or separate backends are integration options. The satellite does not control local admission, `/login`, `/claim` or quick-login policy.

The effective ID used for room eligibility, the forwarded registration, the proxied [gateway JWT subject](../Cascade/Cascade-Backend-v1.md#identity-jwt), the Helper event and the roster must agree. Keep Core UUID and account state out of the JWT. Preserve the five-second pending-session deadline by finishing the network proof before opening the backend. Reject duplicate registrations. Freeze the effective identity through navigation and authorize each new socket separately.

Cascade already projects verified identities on its Gyllir path. Standalone Avalon needs the equivalent mapping before its engine receives registration. Prove compatibility with the unmodified engine, including string encoding, client reconnect, hosted creator rights and result attribution, before selecting this approach. If incompatible, design a versioned identity mapping with Avalon and Helper. Never substitute just the JWT subject. No changes to shared semantics are authorized by this draft.

## Contract migration

The existing [Arena OpenAPI](../../api/openapi/matchcorearena-business.yaml), [Cascade OpenAPI](../../api/openapi/cascade-proxy.yaml), [error registry](../../api/error-codes.md) and [v1 launch protocol](../Cascade/RW-Arena-Transport-v1.md) continue to govern existing implementations. The [satellite OpenAPI](../../api/openapi/armorial-rw-business.yaml) specifies player authentication, discovery, client join and server challenge routes. No deployed route changes here.

| Existing surface | Destination |
| --- | --- |
| Arena `GET /api/rw/lobbies` | Satellite public directory, level 0. Add public service metadata separately. |
| Arena `POST /api/rw/approval` | Satellite `POST /v1/session/join` using a delegated level 1 RW bearer. |
| Arena `POST /api/rw/service/challenges/{register,consume}` | Satellite server checks, level 2. Use resource-bound service principals with `rw_challenge_register` and `rw_challenge_consume`. |
| Arena `POST /api/rw/bindings/{status,decision}` and `POST /api/rw/service/bindings/pending` | Legacy ownership workflow only. No equivalent needed for a connection-scoped mapping. |
| Cascade or standalone Avalon `GET /api/rw/lobby-projection` | The satellite reads with a distinct level 2 principal bound to the publisher and `rw_lobby_read`. |
| Cascade `POST /api/rw/bindings/decision` | Keep isolated for legacy decisions. Do not grant the new service binding-write scopes. |

- Use dedicated Core verifier credentials for `/internal/verify-token`. Check human subject separately from service token resource, operation scope and verified client identity. The Core resource feature at `b104e4b` applies to service tokens. It does not automatically create a player session restricted to RW.
- Use the shared business envelope with `data`, `meta.request_id` and registered errors. Extend the registry and drift checker with the new OpenAPI. Extract shared RW schemas before removing cross-file references from Cascade to Arena. Version the injector handoff and game frames alongside the API.
- Consume socket approvals atomically across replicas. Store only digests of socket secrets. Bound pending attempts per source, account and service principal. Expire abandoned launches and attempts, including after restart. Log stage, request ID and outcome without raw credentials, challenges, names, registration identifiers or account identifiers.
- Migrate configurations and service principals explicitly. Start a separate empty store for short-lived state. Drain pending decisions against their original authority. Never import old attempts, infer online ownership from old claims or dual-write decisions. Keep historical binding data intact. Require a reviewed migration for historical bans, admin grants or stats that depend on the old ID.
- Withdraw discovery and new admissions before draining an issuer. Keep existing sessions on their original authority. Roll back by explicit configuration after drain. Never replay a grant against Arena or silently fall back to an older protocol. Removing shared interfaces requires separate owner approval.

## Acceptance before rollout

| Exercise | Required observation |
| --- | --- |
| Independent startup | A non-Arena client completes startup, refresh, join, transfer and return with all Arena processes absent. Invalid authorization fails before the stock game starts online. |
| Standalone account | Run the [sign-in acceptance cases](Standalone-Login-v1.md#migration-and-acceptance), including issuer changes, Core cleanup, account renewal and revocation across profiles. |
| Arena automation | First start exchanges a signed-in human bearer without another login. Next start reuses the token with a different launch ID. Disabled last profile falls back to default. No profiles leads to creation. Logout during exchange prevents handoff. |
| Token lifecycle | Exercise exact expiry boundaries, two concurrent refreshes, invalid client token, lost rotation response, revocation before consume and separate launch versus family revocation. The agent receives neither a Core credential nor a client token. |
| Two issuers | Test client A with server A, client A with server B sharing the same Core, and each side alone. Only the first pair with a fresh successful check may receive online status. |
| Profile selection | Use profiles P and Q of one owner on the same installation. Changing the default leaves P active. Substituting Q in a P launch fails. Starting Q separately yields Q. A renamed P on a second device keeps its ID. Disabling P blocks P without affecting Q. |
| Server autonomy | With identical offline results, one server admits a local player and another refuses. Neither receives a verified profile. Local login does not change the satellite verdict. |
| Session replay | Wrong destination, stale launch, second socket, foreign principal, duplicate consumer, expired challenge, lost consume response and logout during admission cannot produce another online grant. |
| Native UI | Capture DNS and network traffic from startup through shutdown. Exercise refresh, Host, diagnostics, manual input, a Relay-shaped code, unknown code and outage. Observe zero official RW traffic. Check LAN coexistence and unchanged Original launch. |
| Invitations | Race a Cascade and a standalone Avalon publisher, repeat registration after a lost response, publish a private room, withdraw it, reuse its engine slot and replay the stale selection. Confirm exact roster membership via list and code. Check all modified clients, stock private messages, and clearing on transfer. |
| Real room | Check the effective ID and name through registration, gateway, Helper, Avalon roster and permissions. Change computer, switch accounts on one computer, reuse a nickname and present the same native ID offline. No seat, ban, score or privilege may cross identities. |
| Withdrawal | Check that existing play survives directory withdrawal, new admission stops, credentials stay separated and historical records survive rollback. |

Further candidates after the first release include a player-visible session list with revocation, an issuer and verification indicator outside editable names, compatibility diagnostics, and scoped participant references for match results. Automatic LAN discovery and a second launcher product remain separate projects.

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
| `get` | `j.ab` | Resolve invitations through Gyllir only. Suppress official lookup and Relay expansion. |
| `add`, `update`, `remove` | `j.y`, `j.aa`, `j.z` | Authorized Cascade and standalone Avalon deployments publish to Gyllir. Keep local hosting off official services. |
| `self_info`, `error_report` | `j.p`, `j.v` | Suppress official address queries and reporting. Keep diagnostics local and redact identity and credentials. |

### Where the current design couples components

| Checkout | Evidence | Consequence |
| --- | --- | --- |
| MatchCoreArena-Client `c936c1e` | `internal/handlers/rw.go::LaunchRW` calls `internal/services/rw.go::PinSession`. | The local session check alone cannot prove that Core would still accept a login before game start. |
| RW-Mod-Injector `b2e53fa` | `InjectorAgent.java::premain` selects `arena-enhanced`. `ArenaRuntime.java::start` installs hooks through a live desktop channel. | Preserve native list, confirmation and TLS hooks. Remove the desktop lifetime dependency from the new protocol. |
| MatchCoreArena-Server `7d42e67` | `internal/service/rw_directory.go::Snapshot` and `internal/service/rw_attempts.go::Consume` implement discovery and one-use decisions. | These are reusable satellite responsibilities. Arena does not own the durable claim. |
| Cascade `ec3c761` | `internal/proxy/session.go::bindArenaPlayer` compares a verified account with a stored game ID. `internal/database/rw_arena.go::ApplyRWArenaBindingDecision` commits ownership. | Moving only Arena's HTTP handlers would retain machine-dependent ownership. |
| Avalon-Helper `3f049d38` and Avalon `bdbbd1a` | `GoBridge.kt::profileJson` emits the engine ID. `internal/net/gameserver/registry.go::handleHelperEvent` copies it. `internal/game/manage/playermanage.go::AddAbstractPlayer` reuses players and restores admin state by ID. | Identity separation must reach the engine and roster. A boolean at the proxy alone cannot isolate seats or privileges. |
