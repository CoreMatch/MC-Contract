# SamuelClient unified launcher and Arena desktop session

**Implementation target · 2026-12-19. Released · 2026-12-20.** Revised product scope for the coordinated desktop release. The implementation checkpoint below predates the owner decisions on identity, disconnected Minecraft play and navigation. SamuelClient (SC) keeps its product identity, install channel and signed OTA. MatchCore Arena desktop (MCA) remains a separate matchmaking application. RW Launcher (RWL) functionality moves into SC. The linked OpenAPI files govern deployed HTTP interfaces.

## Product and navigation

Samuel is the desktop entry point to the Armorial ecosystem. Minecraft and Rusted Warfare (RW) are peers. The host owns game selection, the Armorial account, activity, downloads, launcher preferences and updates. Only the selected game owns its play action, profiles, installation and runtime settings. Keep MCA separate.

Keep both games visible at the same level throughout navigation. On first use, open the sole installed game if exactly one is detected. If both or neither are installed, let the player choose between equal entries with installation status. Do not default to Minecraft while discovery is pending. Persist the last game deliberately visited across restarts. Restore its workspace even if setup or platform guidance is now needed. Background work and Arena handoffs never rewrite this preference.

Use the same game heading, installation summary, profile selector, primary action position and recovery area in both workspaces. Allow game-specific artwork and tools. Show the next actionable step in place when setup, authorization or profile selection is required. A missing installation in one game must never start a setup wizard in the other.

- Minecraft owns instances, versions, Java, memory, loaders, mods, packs and Minecraft-specific notices. Preserve direct launch from an instance row and identify the target by version and directory. Apply the same authorization checks to every launch surface.
- RW owns Steam discovery, manual directory selection, compatibility and injector readiness, profile management and launch diagnostics. An unsupported platform shows the limitation without blocking Minecraft.
- Use one account surface. A game profile never replaces the owner in the shell. Return from browser authorization to the originating task only if its owner, selection and target are still valid. Discard stale completions.
- Display running games and background work across workspace changes. Route BedWars to Minecraft without changing RW state or the player's ordinary defaults. Navigating away must not cancel work or make results appear under the other game.

## Launch boundary

There is one ordinary Play action per game context. Apply the same policy in Go across the workspace, instance rows, retries, shortcuts and legacy bindings. Do not expose an offline account type, guest name, mode switch, separate Play button, startup prompt or caller-controlled offline flag. Reject old arbitrary local identities and RW Original requests.

- Minecraft supports Armorial and independent Microsoft online identities. Resolve the selected provider explicitly. Microsoft launch needs a valid online Microsoft game session, independently of Armorial reachability. It cannot create or consume Armorial snapshots, use another identity on failure or satisfy an Arena handoff.
- RW uses Armorial exclusively. Steam locates the installation. It supplies no launch identity. Never invoke the standalone Original path.
- BedWars, Arena admission, rejoin, server-directed launches and other online-only requests always require live authorization. A local snapshot confers no admission, verified status, lease or game credential.

### Minecraft Armorial profile snapshots during outages

Only ordinary local Minecraft play with an Armorial profile qualifies. RW always requires a fresh online Gyllir launch grant for the Armorial owner. If unreachable, show Retry and start no RW process.

On a normal Minecraft Armorial Play request, Go checks reachability of the trusted Armorial Core service with a bounded connection attempt. A confirmed inability to connect (including DNS failure or connection timeout) counts as offline even when other sites work. An OS indicator alone is insufficient. A reachable rejection, HTTP error, TLS trust failure, missing grant, cancelled login, a failed token rotation or an isolated game service outage does not establish disconnection. Preserve the corresponding recovery path. Never reinterpret a rejected authorization as permission to play offline.

Require a readable, committed, active Armorial login record for the same owner on this device. A disconnected restart can use that record without a live refresh. A snapshot alone, a pending revocation, a known invalid session or a storage error never qualifies. Bind eligibility to the saved login and its generation. Preserve it across successful renewal. On sign-out or account change invalidate it immediately, cancel pending launches and reject stale snapshot writes even if remote revocation is pending. Ensure logout persists the invalidation across restart. Require fresh verified capture after a new sign-in.

Capture the selected profile after authenticated ownership verification. Key the local snapshot by trusted issuer, immutable owner, game and profile ID. Store presentation data separately from credentials. Refresh on verified changes and publish complete revisions atomically. A removed profile must stop being selectable once known. Do not construct snapshots from legacy offline names, Microsoft records or user-supplied files.

For Minecraft, cache the authoritative name, model and actual bound skin and cape assets. Match `GET /player/profiles` to `POST /texture/get` by profile ID and fetch the bound assets through [Yggdrasil](../../api/openapi/hrpauth-yggdrasil-business.yaml). Preserve explicit absence of a texture. An avatar, remote URL or stale texture after removal cannot stand in for the current appearance.

Keep the same Armorial selection and Play control. Only at launch, when disconnection is confirmed and the matching snapshot and local files are ready, show a single localized notice that Armorial is unreachable and this launch is offline. Continue without a mode picker or confirmation. Do not issue or replay online credentials. Reject a missing, incomplete or mismatched snapshot with a recovery action. Recheck the selected owner and profile before spawn. Re-evaluate connectivity on the next Play and resume normal online authorization automatically. Preserve the identity of running processes.

## Player experience

1. Open SC. Choose Minecraft or Rusted Warfare in the same window. Signed-out users can browse both workspaces and manage local content. They cannot use saved Armorial snapshots. Use one browser sign-in for Armorial and select separate game profiles. Microsoft sign-in is available within Minecraft independently of this account. Ordinary launches do not require Arena.
2. Open MCA. It connects to the running, signed-in SC on this machine. If unavailable, show “请打开 SamuelClient 并登录，然后重试。” with Retry. An unreadable session file, unsupported version or rejected peer gets a specific recovery action. No automatic SC launch, browser sign-in, password form or guest fallback in MCA.
3. MCA gets one short Arena access token at connection and keeps it in Go memory until expiry or session loss. It calls Arena directly. Renewal uses the same live SC session. A match or rejoin sends a credential-free Minecraft handoff to SC.
4. Quitting SC, signing out or switching the active account immediately disconnects MCA. Cancel pending work and require a new connection. Closing a window to a still-running tray process counts as running. Exiting MCA only releases its own session.
5. Every RW path starts inside SC. Remove the entire RW surface from MCA, including shortcuts and redirects.

## Ownership and packaging

Use one SC repository, Wails host, React shell, installer and signed release per platform. Register built-in game modules at compile time. Load a workspace on demand. A missing game installation or a module preflight error affects that workspace alone.

Register both games through the same host lifecycle. Have Go publish a snapshot and updates keyed by game ID and operation ID for availability, preparation, progress, cancellation where supported, running state, exit and sanitized failure. Restore the snapshot after navigation or WebView reload. The host observes processes independently of mounted views. Route retry and cancellation to the owning module, distinguishing installations that share a version. Keep Java, Minecraft installers, instance selection and RW readiness logic behind their respective module boundaries. Retain typed Wails calls for game-specific operations.

| Owner | Responsibilities |
| --- | --- |
| SC host | Navigation, account selection, local session file, Core OAuth, local Arena session, handoff dispatch, download scheduling, process observation, diagnostics and OTA |
| Minecraft | Existing instances, Java selection, loaders, mods, packs, Microsoft online sign-in, Armorial profile selection and snapshots, Yggdrasil sessions, BedWars launch |
| RW | Steam discovery and manual directory, build checks, Gyllir launch, profile management, injector, launch locking and readiness |
| MCA | Matchmaking, social features, rankings, match history, handoff sender and transient Arena session |
| Core | User authorization, rotating refresh families, recipient-specific access and revocation |
| Yggdrasil / Gyllir | Resolve ownership and issue native game credentials, validate them at game-specific boundaries |

The host knows game ID, availability, operation ID, progress, cancellation and process exit. Each module owns typed requests, Wails bindings, storage migrations and startup policy. Use scoped storage and task keys per game, issuer and owner where applicable. A module cannot import its sibling. Keep secret-bearing operations in Go. Never expose a generic exchange, command runner or arbitrary URL through Wails.

Ship Minecraft and MCA integration on Linux and Windows amd64. Package RW on its supported Linux x86-64 build 176 target. Bundle the pinned injector and trusted Gyllir configuration in the signed SC release, update or roll back together. Unsupported platforms show availability accurately. A supported MCA release requires a matching SC build and local transport on that platform.

## Core authorization

Register a dedicated public native client, client ID `samuel-desktop`. Provision it through Core deployment alongside the existing site client. No bundled secret or service grant. Use the system browser, authorization code and S256 PKCE per [RFC 8252](https://www.rfc-editor.org/rfc/rfc8252) and [RFC 9700](https://www.rfc-editor.org/rfc/rfc9700). Core owns passwords, consent and second factors.

Bind an ephemeral IPv4 loopback listener before opening the trusted authorization page. Register only `http://127.0.0.1:{port}/oauth/callback` with a variable port for this client. Match the complete actual redirect at redemption. Bind a random single-use state and verifier to issuer, callback and pending attempt. Reject mismatches, duplicate parameters and stale callbacks. Cancel after five minutes or on replacement. Close the listener on completion. Keep the existing matchcore scheme exclusively for handoff.

Use [Core OAuth](../../api/openapi/hrpauth-business.yaml) authorization and token operations. Use the 14-day inactivity window specific to samuel-desktop from issuance or successful rotation. Refresh on legitimate demand, with no idle keepalive.

### Portable session storage

SC uses one local file backend for persistent credentials. Remove OS credential store dependencies, including go-keyring, probes, fallback selection, status UI and live keychain tests. Startup, migration, login, renewal and logout must work without Secret Service or Windows Credential Manager. MCA never reads SC's files.

Resolve `<DataDir>/auth/session.json` using SC's portable data directory beside the executable, with the existing per-user `~/.hrpml` location for read-only installations. Keep one authoritative path across restarts. If an existing session becomes inaccessible, surface a storage error and retry action. Never silently select a second copy. The file contains plaintext secrets. Moving the portable folder transfers the login. Exclude auth files from exports, support bundles and diagnostics.

Store a versioned JSON record with one optional active account (trusted issuer, client ID, verified subject, refresh token, expiry and generation), rotation state and pending revocation handles. Validate issuer and client against trusted configuration before use. Keep Core access, Armorial-derived game and MCA tokens in memory only. Store profile choices separately in SQLite. Never persist passwords or expose credentials through WebView storage, bindings or logs.

For independent Microsoft sign-in, keep device codes, refresh tokens and native sessions in Go. The WebView may display a verification URI and user code and use an opaque flow reference. Preserve existing Microsoft records in the private local `tokens.json` file during migration. Keep them separate from the Armorial refresh family. Never expose their credentials to the WebView, adopt them as an Armorial identity or use them for an Arena handoff.

Use a private directory and files (0700 and 0600 on Linux, current-user ACL on Windows), including temporary files. Reject unsafe links and ownership. Serialize mutations with a process lock on a stable sibling file. Reload under lock, verify generation, write a private temporary file in the same directory, flush, atomically replace and sync directory metadata where supported. Recover only from the committed record. Report failed persistence and allow retry without claiming a saved login.

Before submitting a rotation, durably mark the generation pending so a crash cannot replay a consumed token. Commit the replacement before publishing the new generation. Restore the previous ready state only on proven non-submission. On uncertain submission, interrupted rotation, invalid grant or lost replacement, block the old token, discard derived state and require fresh authorization. Reject stale completions after logout or account changes.

## Delegation contract

Use [RFC 8693](https://www.rfc-editor.org/rfc/rfc8693) token exchange at `POST /oauth/token`. Only the SC backend presents the refresh token, only to the refresh grant. Exchange the resulting short Core access token.

| Requested resource | Allowed scopes | Recipient and output |
| --- | --- | --- |
| Configured Arena HTTPS identifier | `arena.play` | MCA receives an Arena-only human access token via local IPC |
| Configured Yggdrasil HTTPS identifier | `minecraft.profiles minecraft.launch` | SC obtains the selected Minecraft game session |
| Configured Gyllir HTTPS identifier | `rw.profiles rw.launch` | SC obtains the selected RW game family |

Send client ID, token-exchange grant URN, subject token, access-token type URN, one fixed resource and an allowed scope subset. Derive all targets from trusted deployment configuration. Reject actor delegation, service users, arbitrary audiences, scope escalation, disabled accounts and chained exchanges. Limit the SC parent to exchange and self-session control. Refuse it at ordinary business endpoints.

Return access token, issued token type, Bearer type, granted scope and expires_in. Maximum child lifetime is five minutes capped by remaining authorization, with no refresh token. Bind each child to the human subject, issuer, client, resource, scopes, authorization family and active desktop session. Rotate parent access independently of live children. Explicit revocation invalidates the relevant descendants.

Extend Core's internal verification for bound human tokens. Authenticate the recipient service and enforce its registered resource, exact issuer, client, human subject, scopes, session status and expiry. Return verified UID and UUID. Reject these tokens on legacy unbound verification paths. Enforce recipient checks across all replicas, including caches. Preserve existing OAuth wire conventions and use the standard business envelope for new business operations. Register final operation schemas and stable errors in MC-Contract before implementation.


## Game flows

### Minecraft

For online Armorial play, use the bound Minecraft access token to read the owner's profiles through [Yggdrasil](../../api/openapi/hrpauth-yggdrasil-business.yaml). Use a Level 1 `POST /player/session/exchange` accepting selected profile UUID and a per-session client token. Validate the bound human token and recheck ownership and status. Return a native Yggdrasil access token, client token, selected profile and expiry in data. Bind the session to that profile and authorization family. Prevent native refresh from extending revoked authority. Pass only the native game session to the existing Minecraft launch service. Keep the native authenticate and Microsoft protocols compatible for existing consumers.

For BedWars, retain the delivery ID, nonce, expiry, assignment and join validation of the existing handoff. Pin the sender session at receipt and recheck it before spawn. Require the assigned Minecraft profile under that owner. Missing or incompatible profiles open a correction path and expire with the assignment. Never substitute an offline account. Deduplicate retries by handoff ID. The match payload contains no login secrets. Use the live connection for the new MCA sender, with no cold-start invocation. Preserve legacy receiver compatibility separately.

### Rusted Warfare

Move installation discovery, manual selection, online launch, profile management, compatibility checks, locking and errors from RWL to SC. Embed the injector and trusted defaults in the Linux executable to fit executable-only OTA. Extract the verified JAR atomically into a versioned private path and retain it while in use. Import only the previous installation path after validating it. Keep stock files intact.

Use the bound Gyllir human token with [Gyllir](../../api/openapi/armorial-rw-business.yaml) `/v1/profiles` and `/v1/auth/exchange`. Extend verification to accept this recipient-bound human token. Enforce [profile startup](../Armorial-RW/Online-Lobbies-and-Invitations.md#online-profile-startup), pin the exact build, issuer and profile, then allocate a fresh `/v1/auth/launch` per process. Send only the [six-field private pipe frame](../Armorial-RW/Credential-Input-v1.md). Keep the client proof in SC memory. Cancel failed grants, wait for agent readiness and report failures without switching modes. Never expose the former unauthenticated Original path as a launch action or recovery option.

SC replaces the desktop login flow described by the withdrawn [standalone login](../Armorial-RW/Standalone-Login-v1.md) and the MCA provider described by the retired [Arena launch](../Cascade/RW-Arena-Lobby-Draft.md) for this release. Legacy HTTP and agent compatibility for other consumers remains until the retirement schedule in [Arena launch](../Cascade/RW-Arena-Lobby-Draft.md#retirement-schedule) completes. SC uses no second long-lived RW account session. Game-native credentials follow their issuer's game lifetime after exchange. Bind them to the OAuth family for logout and revocation checks. A normal SC exit leaves running games usable. Logout blocks new online grants and admissions for that family once revoked. Existing admitted connections may finish.

## MCA removal checklist

- Delete RW navigation, launch buttons, directory and issuer settings, profile and binding dialogs, RW state, callbacks, Go handlers, launch packages, tests for removed behavior and generated Wails exports. Remove injector checkout, build, packaging and release dependencies from MCA.
- Replace desktop password, second factor, SetToken and refresh bindings with connect, status, retry and disconnect. Before first render clear legacy access and refresh keys from WebView storage, even on offline upgrade. Remove persisted session restoration, direct Core sign-in and frontend refresh retries.
- Keep matchmaking, parties, friends, rankings, history and BedWars rejoin working through authenticated Go calls. In [Arena](../../api/openapi/matchcorearena-business.yaml), consume the verified human identity for protected operations including rejoin. Replace the second unbound LookupTokenUUID call with the verified UUID for delegated callers. Enforce the player scope and deny operations privileges. Send bearer headers only, including streams. Close streams on session loss or expiry.
- Existing server routes and third-party deployments have separate lifecycles. Removing desktop code requires no deletion of shared Arena server APIs, RW identities or bindings.


## One account and independent profiles

SC keeps exactly one Armorial account. Changing it requires sign-out followed by new browser authorization. Pin the verified issuer and immutable subject. Do not silently adopt the browser's next user during renewal. A local instance is content, never an identity or proof of authorization.

Both games support multiple profiles per owner. Store a last selection per issuer, subject and game. Allow free selection among owned profiles without reauthorizing or disconnecting MCA. Switching affects subsequent launches only. Revalidate ownership for online Armorial launches and check the matching local snapshot for eligible disconnected launches. At spawn, serialize against selection changes, and cancel stale work. An active game retains its original identity. Show a picker if the remembered profile is gone. A BedWars assignment can require a specific profile for that launch without rewriting the player's default.

On Armorial logout invalidate Minecraft snapshot eligibility immediately. Leave the independent Microsoft login intact. Then increment the local authorization generation first, cancel outstanding exchanges, close MCA channels, clear active selections and atomically replace the active record with a family-specific revocation-only handle in the pending list. Remove the refresh token in that same write. Request immediate Core family revocation, including all game descendants. On acknowledgement remove the matching handle and delete the file when empty. If offline, report remote revocation as unconfirmed and retry on connectivity. On local write failure disconnect immediately, attempt remote revocation and explicitly report incomplete disk cleanup. A new login receives a distinct family. No pending cleanup may revoke the replacement.

## Local session protocol v1

Use a persistent authenticated local stream. On Linux use a Unix socket in a private user runtime directory with mode 0600 and peer credentials. On Windows use a local-only named pipe with a logon SID ACL and process identity checks. Enforce a single SC owner per login session. Authenticate both ends before accepting requests.

Verify the live peer's OS identity, session, process lifetime and running executable against a signed release manifest pinned to the expected product, platform, version and digest. Bind checks to stable process and file handles, recheck on reconnect, and reject unverifiable peers, PID reuse and substituted paths. Official SC and MCA builds connect silently. Publish independently verifiable signatures for both products with the installed artifacts, including after OTA. Development uses separate binaries, keys, endpoints and data directories. Production ignores development overrides. This authenticates the release image under normal OS isolation. A compromised user session capable of injecting into a trusted process exceeds that guarantee.

Use length-prefixed UTF-8 JSON with a four-byte big-endian length, 64 KiB maximum, strict schemas and a five-second handshake deadline. Reject duplicate keys, unknown operations, stale generations and unsolicited replies. Every request has version, operation and unique request ID. Bind the session ID and generation to the connection after hello. No caller-selected resource, account, scope, filesystem path or executable.

| Operation | Behavior |
| --- | --- |
| hello | Negotiate v1 and build compatibility. Return session ID, generation and non-secret account display details. |
| arena.acquire | At MCA startup or expiry, return one Arena access token, expiry and verified subject to the Go peer. Deduplicate parallel requests within the session. |
| arena.expired | After an explicit server expiry rejection, replace the cached grant once over the same session. Coalesce concurrent rejections of the same token. |
| minecraft.handoff | Deliver the validated assignment for this session. Return delivery state and handoff ID. |
| disconnect / invalidated | End this session, invalidate the generation and close the stream. EOF has the same local effect. |

MCA starts disconnected. Missing SC or login leads to manual Retry. Version and signature failures block acquisition. Hide private views until authenticated. Bind all requests and callbacks to the current generation. At expiry suspend authenticated work, acquire once over the same connection and resume only under the same subject. On explicit expiry rejection retry an idempotent operation once. Never replay an uncertain mutation. Revocation, peer loss or identity mismatch clears memory, cancels requests, drops late responses and returns to disconnected immediately. Explicit Retry creates a fresh session. MCA never receives a refresh token.

### Server enforcement and failure bounds

For Arena only, use a Core lease per authenticated IPC connection. SC opens it with its own parent access, supplies the lease ID on Arena exchange, renews every 10 seconds while connected and closes on disconnect. Core binds it to the family and session generation, expires it after 30 seconds without renewal and rejects revival after expiry or close. Close is idempotent and wins over concurrent renewal. The child cannot renew its own lease. Other game sessions are independent of this lease.

Arena checks live lease validity on every delegated admission through Core, bypassing positive verification caches. Fail closed on verification outage. Recheck long-lived streams at least every 10 seconds. Normal shutdown requests close before exit. MCA detects process death through pipe closure without waiting for token expiry. After a crash or network partition a copied token could remain usable remotely for up to the remaining 30-second lease. A completed server mutation cannot be undone by disconnect.

## Delivery sequence and rollback

1. Complete the additive contracts and deploy Core and recipient support across all replicas. Provision trusted resources, scopes, browser callbacks and peer release manifests. Follow the existing contract rules for schema changes and registered errors.
2. Finish the SC workspaces, launch policies and upgrade migration. Preserve portable game data, instances, mods, Java selections and unrelated token records. Clear stale launch selections before first render. Require fresh browser sign-in for Armorial when migrating legacy credentials. Retire obsolete HA records atomically without importing game tokens or touching old OS keychain entries. Adopt validated RWL paths idempotently.
3. Finish MCA manual connect and RW removal. Build and sign the compatible SC and MCA candidates with the new flows enabled by default.
4. Complete [release acceptance](#release-acceptance). Publish SC through stable OTA, confirm the upgrade through the normal channel, then release compatible MCA and retire standalone RWL for this channel. Older SC builds receive an actionable update message. Keep the last compatible signed pair available and drain delegated sessions before rolling back server support. Discarded credentials stay discarded.

During steps 1–3, keep checks focused on the work being changed. Run the integrated acceptance pass once the signed pair and target services are ready. If an earlier step blocks current work, return to that step, fix the issue and recheck the affected path before continuing.

### Release signing

The desktop workflows produce unsigned candidates. On the signing host, run `packaging/peer-release.sh <product> <tag> <candidate-directory> <new-output-directory>` from SC with product `SamuelClient` or `MatchCoreArena`. Use the final `publish` argument for a verified release tag. The signing key stays outside the repository and CI. Sign the final stripped executable, verify each embedded Ed25519 manifest and create checksums and archives from those bytes. Use the same signed SC bytes for the stable OTA manifest. Check the peer signature and expected version before quitting for OTA and verify the image again before replacement.

## Implementation handoff

**Historical evidence.** The following checkpoint describes earlier candidates. Offline Minecraft and RW Original test runs document the previous scope. They cannot satisfy the revised acceptance table. Keep the recorded production and packaging results tied to their tested revisions.

**Checkpoint · 2026-12-19.** The coordinated desktop release remains unpublished. The evidence below records the scope exercised so far. Use the release acceptance section for the final release decision.

### Implemented and exercised

At handoff, `go test -race ./...` passed locally in Arena Server, SC and MCA. Arena Server's MariaDB-backed e2e suite passed with disposable Core/Yggdrasil fixtures. In SC's `desktopipc` module, `go test -race -count=1 -tags peerintegration ./...` passed on Linux. MCA frontend typecheck and lint passed. The MC-Contract business API drift check also passed.

| Area | Implementation and evidence |
| --- | --- |
| SC account and storage | SC uses system-browser authorization code with PKCE and a private, versioned `auth/session.json`. HA uses only local files for credential persistence. One Armorial account owns independent Minecraft and RW profile selections. Legacy HA records are removed without importing them and independent Microsoft records are retained. Linux signed desktop acceptance exercised browser login, file restore after restart and logout. SC `73c319b` adds coverage of one refresh under concurrent demand from all three consumers, process exit on each side of the file replacement, and revocation recovery after offline logout. |
| Online backend | The scoped exchange and Arena lease reached the production target. Production smoke with disposable accounts exercised the Arena self profile, friends, ranking, history and matchmaking status and verified explicit revocation. The Yggdrasil profile-owner lookup shipped at `8bf8d87`, and Arena `69f3e83` can call it. Arena `7e51add` now validates and binds BedWars profiles and enforces them through assignment, room events, match reporting and rejoin. |
| BedWars identity binding | Contract 1.18.0 (`8ff3264`) adds the profile fields and stable errors. SC `74f9a43` exposes the current selected Minecraft profile over the authenticated local session and no longer falls back when a remembered profile disappears; `6d612d9` adds dev-only endpoint overrides. MCA `931df11` reads that profile at queue/accept time without another picker, adds the signed-in Core subject to party rosters, and removes manual self-UUID entry. Arena Server migration v11 binds the profile to accepted invitations, queue entries and formed seats; missing, foreign and mismatched profiles are rejected. Unit/race tests and the MariaDB-backed lifecycle/assignment/report/rejoin e2e passed with disposable Core/Yggdrasil fixtures. |
| SC game entry points | SC integrates the RW workspace and original and online launch paths on Linux x86-64 build 176, with the pinned injector. Signed Linux candidates launched Minecraft 1.18.2 offline and online and RW build 176. Profile selections persisted independently across restart. A live GW01 connection reached the stock multiplayer path. Enhanced admission and reconnect still require live verification. |
| MCA and local IPC | MCA `a54967e` removes RW launch behavior, acquires Arena credentials into Go memory, and displays the verified Core username. Signed Linux desktop acceptance exercised manual retry, successful login, forced SC termination, restart and reconnect. SC `87476a8` adds signed development-process tests that exercise peer loss during grant replacement and Minecraft handoff. They passed on Linux. SC `e91fcfe` serializes bundled Java agent installation after the Windows run found a concurrent rename failure. |
| Release preparation | Candidate versions are SC 0.4.0 and MCA 0.1.0. Signed Linux and Windows portable candidates were produced before `e91fcfe`. A Linux portable upgrade from SC 0.3.2 applied and relaunched from a test feed, adopted the old RW directory and retained Minecraft launch. SamuelClient-releaser `05432f1` validates the embedded identity, version and digest before publishing or rolling back an integrated release. SC `52309d1` packages the signed images with `packaging/linux-release.sh`. Extracted SC RPM, MCA RPM and SC DEB executables matched the signed inputs byte for byte. Fedora 45's default RPM policy rejected the unsigned package envelopes. With signature checks bypassed only in an isolated install root, both RPMs installed and their desktop entries and runtime libraries validated. |

The signing host keeps the candidates under `~/.local/share/ha-release/candidates/20261218-f76e5c3-a54967e/`. Use these builds as evidence for the tested revision. Rebuild and sign the final release pair from the selected commits, including the Windows launch fix. Use the existing trusted package signing path for RPM distribution or establish its signing and trust distribution before claiming a default RPM install.

## Release acceptance

Run one integrated pass with the signed release candidates installed on the target Linux desktop. Use normal player entry points and the intended services. Record the versions, environment and outcomes with redacted diagnostics. Windows results are advisory for this release.

| Scenario | What to confirm |
| --- | --- |
| Install, upgrade and rollback | Clean install and upgrade from the previous SC through the normal updater. Confirm artifacts install with platform trust defaults, game data survives, the prior RW directory is adopted and the bundled injector works. Confirm a compatible signed rollback pair is available. |
| Game workspaces | Verify first launch with one, both or neither game installed, then restart into the last visited workspace. Check that profile selection, progress and running state remain scoped correctly across switches and handoffs. |
| Account and trust | Exercise browser login, portable session restore without OS keychain services, concurrent renewal and logout or owner switch. Use targeted regression tests for storage and interrupted rotations, stale completions, invalid callback or peer, cross-recipient grants and credential leakage. |
| Minecraft launch and outage | Launch through a workspace and instance row. When Core alone is unreachable and during full disconnection, verify the same Play action shows one notice and preserves the name, model and bound textures in game. Check snapshot isolation and invalidation across offline logout and restart. A reachable rejection blocks offline launch. Verify normal online play resumes on reconnection and independent Microsoft online launch still works. |
| RW online play | Use the intended enhanced-enabled service to select or rename a profile, launch, join and reconnect. Confirm failed readiness and revoked grants surface correctly and neither a Core outage nor a legacy Original request starts RW. Verify the released MCA has no RW entry points or bundled injector. |
| Arena and BedWars | Connect manually, renew and disconnect on SC quit, crash, logout or owner switch. Confirm ordinary requests reuse the grant and measure remote lease expiry after a crash separately from immediate local disconnect. Exercise parties, queue, rankings and history. Use a real room and Velocity proxy for join and rejoin with the assigned profile. Reject stale, duplicate, wrong-owner and offline handoffs. |

The previous checkpoint did not find an active BedWars room or public Velocity target in the inspected production configuration. Locate or provision the intended environment for the Arena acceptance run. Carry forward the Windows launch fix into the final candidates and use the trusted RPM signing path for a default RPM install.

### Acceptance record · 2026-12-20

Released SamuelClient v0.4.0 (annotated tag `v0.4.0` at `f49d514`; signed images built from `ea316b5`) and MatchCore Arena Client v0.1.0 (annotated tag `v0.1.0` at `105e70f`). Stable OTA serves v0.4.0 with `linux/amd64` sha256 `fe41881e6f51d4e6a9e3648d6d6435ac58812bf9a454326a796514279e2f9f76` and `windows/amd64` sha256 `5979c1e8975cc23d9cd6465c4aafbeb4facb21d49072a26f90da2100e6f62df2`. The GitHub releases carry the same signed bytes; the SC release also carries the signed RPM and DEB packages with `RPM-GPG-KEY-corematch.asc`. The owner decided that release builds hide the independent Microsoft entry until real Azure credentials exist; development builds keep the mock path. RPM signing uses the offline Armorial Release Signing key, with only the public key in the repository and beside the packages.

The pass ran on a Fedora 45 x86-64 desktop (Xvfb 1600x1000 with openbox) against the production `ha.mcnb.dev`, `auth.mcnb.dev` and `mlup.mcnb.dev` services, with a local Arena Server, MariaDB, Redis, Velocity proxy and live hub/room servers for the Arena and BedWars scenarios. Windows binaries were cross-built and signed; Windows runtime results are advisory and were not exercised in this pass. Redacted screenshots and logs are retained on the signing host under `~/.local/share/ha-release/acceptance/20261220/`.

| Scenario | Outcome |
| --- | --- |
| Install, upgrade and rollback | PASS. Signed RPMs pass `rpmkeys --checksig` after importing `RPM-GPG-KEY-corematch.asc` and install under the default signature policy in an isolated root; RPM and DEB payload executables match the signed Linux package image and verify as v0.4.0. A portable v0.3.2 install upgraded through production stable OTA, replaced and relaunched its executable with the v0.4.0 bytes, preserved `.minecraft`, adopted the legacy `~/.config/rw-launcher/installation` path into `rw.installation`, then completed browser sign-in and launched Minecraft 1.8.9 with the bundled injector. The compatible signed rollback pair v0.4.0 (signed Linux and Windows images with `releases/v0.4.0/release.json`) is retained in the OTA bucket and GitHub release. |
| Game workspaces | PASS. First launch with neither, one or both games installed, last visited workspace restore, independent profile selections and running state across workspace switches. |
| Account and trust | PASS. Production browser PKCE login, portable session restore without OS keychain services, concurrent renewal, logout and owner switch. Targeted regression tests cover interrupted rotations, stale completions, invalid callback or peer, cross-recipient grants and credential leakage. |
| Minecraft launch and outage | PASS. Workspace and instance-row launch; Core-only unreachability and full disconnection show one notice and launch the verified snapshot with the same name, model and bound textures; offline logout invalidates the snapshot and restart stays blocked; a reachable rejection blocks offline launch; online play resumes after reconnection. The independent Microsoft online launch was exercised only in development builds, since release builds hide the entry. |
| RW online play | PASS. Enhanced-enabled Gyllir profile selection and rename, launch, join and rejoin against the live services; failed readiness and revoked grants surface correctly; neither a Core outage nor a legacy Original request starts RW; the released MCA has no RW entry points or bundled injector. |
| Arena and BedWars | PASS. Manual connect, renewal and disconnect on SC quit, crash, logout and owner switch; grant reuse; party, queue, rankings and history; real Velocity room join and rejoin with the assigned profile; stale, duplicate, wrong-owner and offline handoffs rejected. |
