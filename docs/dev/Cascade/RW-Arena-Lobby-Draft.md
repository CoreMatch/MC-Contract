# Rusted Warfare 1.15 on Linux — Arena launch and Cascade lobby discovery

**Design draft · 2026-12-16.** Product choices below are agreed. The planned OpenAPI operations and [private transport v1](RW-Arena-Transport-v1.md) define the implementation interfaces. They do not change deployed behavior until those implementations land.

## First release

A signed-in MatchCore Arena desktop user launches a locally installed Linux copy of RW. Opening Multiplayer or choosing Refresh shows only the operator's Cascade public lobbies in the internet list. The player selects a lobby and uses the original Join confirmation. Arena handles account authentication in the background. The first association with an RW identity requires explicit confirmation in Arena. Later connections authenticate automatically. A different account cannot replace an existing association.

| Owner | Scope |
| --- | --- |
| Arena desktop | Login, game folder, compatibility check, enhanced launch, plain launch, binding consent and recovery. Require a valid Arena user session for enhanced launch. Keep the original launcher usable independently. |
| RW desktop adapter | Supply the native internet list, negotiate the enhanced game connection for an eligible selection and report status to the launching Arena instance. Preserve stock templates, sorting, scrolling, confirmation, game simulation and assets. |
| Arena Server | Publish a public read-only directory of configured lobbies and mediate per-connection authorization using the signed-in account. A directory read grants no access. |
| Cascade | Serve stock RW and encrypted enhanced sessions on the same public TCP game port. Own the RW binding, admission flow, lobby selection and subsequent routes. |
| Avalon | Keep existing game identity binding, admission and room semantics. No helper or simulation changes. |

Keep LAN discovery and manual Direct Join independent. Never merge in the official internet list or silently fall back to it. Leave hosting, upstream registration, updates, removals and code lookups alone. Keep the [official short-code and publication hold](Cascade-Avalon-Command-Routing-Draft.md#avalon-configuration-for-external-room-access). Neither the [publication adapter](../../api/openapi/cascade-publication-v1.yaml) nor official UpList registration is required. No room listings, game UI redesign, matchmaking changes, mod installation, Windows build or standalone launcher in this release.

## Launch ownership

| Consideration | Arena desktop, selected | Separate RW launcher, deferred |
| --- | --- | --- |
| Player journey | The existing login gate and settings serve both launch and consent. | A separate install needs its own update path and an account or authenticated Arena handoff. |
| What exists | Wails shell, Go bindings, login, session renewal, settings and Linux builds. Add a local RW launch module, an explicit binding allow-list update, generated bindings and tests. | SamuelClient demonstrates packaging and local delivery. Its instance management and existing receiver launch Minecraft. |
| Future reuse | Keep game detection, process management and diagnostics behind a local Go interface. | A later shell can reuse this module without changing the directory or authentication protocol. |

Preserve the Minecraft sender, receiver identity, deep links and BedWars flows. A lobby launch does not represent a formed match. Keep networking out of the webview. The Arena Go layer owns all Arena API calls and uses the configured Arena origin. The game only needs a per-launch authenticated local channel to that process and its own Cascade game connection. Limit local operations to this launch, this account and permitted targets. Close the channel on exit. Never expose a generic URL fetch, process runner or token reader.

Reuse the Linux startup work in RW-Mod-Injector with a separate opt-in list and connection feature. The existing command/mod startup path and its log-and-continue failure behavior alone cannot guarantee the selected list. Check the game, supported runtime, adapter and local channel before enabling enhanced launch. Require positive adapter readiness before the game can request an internet list. On incompatibility or failed initialization, stop enhanced launch and offer Retry or Original. Original starts without the adapter. Keep all original files intact and distribute no game binaries.

## Directory proposal

Arena Server maintains a server-side allow-list per deployment. Each entry binds one stable public lobby ID to an approved label, public DNS name and game port, a Cascade deployment, its expected default backend and lobby identity. A lobby ID never migrates to an unrelated destination. More than one row requires distinct usable public entry points. Never generate a row per backend or per room.

1. Collect a minimal private status projection from each configured Cascade. Use health and the fresh snapshot of the same default backend and configured lobby. Check backend identity, snapshot generation and receipt times, occupancy, capacity, lobby readiness and support for enhanced connections. A healthy sibling is insufficient. The existing management room list flattens backend ownership, and the backend status includes internal addresses. Keep both private. A narrow service-authenticated status read is proposed.
2. Poll independently of player refreshes. Initial test values are a 5 s poll, 15 s maximum observation age and a 5 s total client request budget. Omit stale, unhealthy, full, in-game, ambiguous or disabled lobbies. Keep healthy entries during a partial outage. A valid sample with no open lobbies is an empty success. If no configured source can supply trustworthy status, report unavailability. An explicitly empty configuration returns an empty success.
3. Serve an anonymous HTTPS read on Arena Server. Proposed operation `GET /api/rw/lobbies` uses the normal business envelope. Return a bounded snapshot containing only public data. Exclude session headers, RW identity, player names, direct room codes, management URLs and server secrets. The launcher's ordinary authenticated API client must omit the bearer on this read. The client can fetch another snapshot on each native refresh while Arena remains running.

Illustrative success, using the first row of the reader fixture below and synthetic timestamps.

```json
{
  "success": true,
  "message": "",
  "data": {
    "observed_at": "2026-12-16T08:00:00Z",
    "expires_at": "2026-12-16T08:00:15Z",
    "lobbies": [
      {"id":"mca-a","label":"CoreMatch","host":"lobby.example.invalid","port":5123,"players":3,"capacity":10,"game_version":176}
    ]
  },
  "meta": {"request_id": "fixture-1"}
}
```

Use the oldest included observation for the validity window. Validate freshness, supported version, unique IDs and endpoints, public DNS host syntax, port 1–65535, integer counts with `0 <= players < capacity`, and unique short plain-text labels up to 15 UTF-16 units. Reject commas, control characters, markup, URL actions and ambiguous endpoints. Keep a proposed limit of 64 entries and 64 KiB. A malformed response fails as a whole. Bind selection to the validated ID and endpoint, independent of row order. Verify the destination again for authorization.

| Refresh result | Native behavior |
| --- | --- |
| Loading | Request asynchronously. Coalesce repeated clicks or discard superseded completions by generation. Never let a closed screen receive a late update. |
| Valid records | Replace all managed internet rows together. Map the approved values into the stock model using the profile below. Preserve independent LAN records. |
| Valid empty snapshot | Remove old internet rows. Leave Refresh available. Arena can explain that there are no available lobbies. |
| Timeout, expired snapshot, invalid data or service failure | Clear stale internet rows and reset Refresh. Show a short retry hint via the stock error surface. If LAN entries mask that surface, use the existing native alert and show details in Arena. No cached or official fallback. |
| Lobby disappears during confirmation | Reject the expired or changed selection and ask for Refresh. A listing reserves no slot. |

## Connection authorization and binding

The design separates the [launcher](https://yushijinhun.github.io/authlib-injector/zh/启动器技术规范.html) from [Yggdrasil session confirmation](https://yushijinhun.github.io/authlib-injector/zh/Yggdrasil-服务端技术规范.html). Minecraft Java already derives a [shared connection digest](https://minecraft.wiki/w/Java_Edition_protocol/Encryption). RW needs a new connection proof. Use a fresh challenge inside an authenticated TLS session. Arena desktop performs the user approval role of `join`. Cascade verifies the result with Arena Server in the role of `hasJoined`. No Minecraft API, Minecraft profile or Yggdrasil token is involved.

### Returning player

```mermaid
sequenceDiagram
    participant G as RW adapter
    participant D as Arena desktop
    participant A as Arena Server
    participant C as Cascade
    participant V as Avalon
    G->>D: Multiplayer opened or refreshed
    D->>A: Public lobby read
    A-->>D: Public snapshot
    D-->>G: Validated native list data
    G->>C: Join selected lobby over TLS on its game port
    C->>A: Register connection challenge
    A-->>C: Registered
    C-->>G: Challenge on this TLS connection
    G->>D: Challenge and selection context
    D->>A: Approve with current Arena session
    C->>A: Consume approval for this connection
    A-->>C: Verified Core UUID
    C-->>G: Ready for game frames
    G->>C: Native preregistration inside TLS
    C->>V: Existing backend preamble and preregistration
    V-->>C: Preregistration reply
    C-->>G: Forward reply
    G->>C: Native registration inside TLS
    C->>C: Check observed game UUID against binding
    C->>V: Complete existing identity bind before forwarding registration
    V-->>C: Normal lobby traffic
    C-->>G: Forward on existing TLS connection
```

1. **Select.** Limit automatic authorization to a validated directory selection and its approved Cascade transfers. An arbitrary Direct Join destination, LAN entry, pasted address or game chat message can never initiate account authorization. Pin the launching account for this process.
2. **Connect.** The enhanced adapter uses TLS with certificate and hostname verification on the existing Cascade game TCP port. Cascade uses a bounded, buffered protocol selection before the existing RW frame reader. Preserve every byte for stock preregistration. Handle partial reads, timeouts and unknown inputs. Never retry a failed enhanced handshake as plaintext. Keep TLS for the entire enhanced connection. Use a versioned application preface inside TLS and require mutual protocol support. Unsupported configurations stay out of the directory.
3. **Challenge.** Cascade creates a fresh random opaque challenge for this exact live connection and registers it with Arena Server over an authenticated service channel. Bind it to the authorized Cascade principal, lobby, destination, connection and a short deadline (proposed 30 s). Return the challenge on that same TLS connection. The adapter relays only the challenge and selection context to its launching process.
4. **Approve.** Arena desktop rechecks the active account and selected destination, then submits the challenge through its existing authenticated Arena HTTPS client. Arena Server resolves the caller's Core UUID against the authenticated UID, using the existing token verification path. Reject service users, account changes, expired login, unknown challenges and audience mismatches. The client cannot supply a trusted user ID. Never pass access or refresh tokens, passwords, TOTP codes or service credentials to RW, the adapter, Cascade, launch arguments, logs or chat.
5. **Consume.** Cascade requests the result for the exact challenge from Arena Server using its own service identity. Wait for approval within the challenge deadline, then consume once atomically. Signal readiness to the adapter only after success. Only the originating live connection can use the returned subject. On expiry, disconnect, duplicate consumption, uncertain completion or verification failure, close the attempt and start fresh on explicit retry. Do this before opening an Avalon pending session. Keep launch approval independent from the 24-hour game UUID cache.
6. **Register.** Continue with normal RW preregistration inside TLS. When Cascade observes the actual game UUID at registration, compare the durable binding with the verified Arena Core UUID. A match permits session authentication. Reject a different owner without disclosure or reassignment. Unknown binding state fails closed. Apply the first-use flow below only for a confirmed unclaimed identity. Keep the game UUID and Core UUID distinct. Complete the existing Cascade-to-Avalon identity bind before forwarding registration.
7. **Navigate.** Preserve the native room chooser, `/rooms`, `/goto`, room admission and existing assignment decisions. The enhanced session must satisfy the same authentication checks in lobby replies, commands, guidance and hosted entry. Use one session-aware identity check throughout. Do not read or populate stock quick-login cache entries as proof of an enhanced session. A prior stock session cannot silently select an Arena account.

### First-use consent

Avalon's [pending session](Cascade-Backend-v1.md) has a five-second identity deadline. A player cannot be expected to review a binding in that window. Proposed recovery uses a separate confirmation followed by a new connection.

- On an unclaimed RW identity, Cascade records a short-lived pending association for the observed game UUID, verified account and deployment. Correlate it with the consumed challenge and launching instance. Close the pending game attempt promptly without forwarding registration or signing in. Arena retrieves only its own pending request and brings the consent screen forward.
- Show the Arena account, public lobby, RW name and a shortened identity reference. Explain that approval persists the association for that deployment. Offer Confirm and Cancel. No approval on timeout, process exit, dismissal or account switch. No username or IP matching. The RW UUID is a client assertion. Consent links it to the authenticated account without proving device ownership. Never transfer rights from another account.
- On explicit confirmation, Arena Server communicates the decision to the owning Cascade via the authenticated service channel. Cascade rechecks expiry and account and atomically claims only the still-unclaimed record. Repeated confirmation for the identical pair is idempotent. Competing claims cannot overwrite the winner. Never persist a new association based solely on an RW UUID.
- After confirmed success, fetch a fresh snapshot and retry the original selection once with fresh authorization if the ID and endpoint are still eligible and unchanged. Otherwise return to Refresh. Recheck the actual RW identity on the new connection. A change, repeated failure or conflicting binding stops automatic retry. A player can always exit to Arena. No automatic account creation or rebinding.

### Reconnect and failure policy

A stock reconnect can open another socket on a configured jump port or return through the main port. Keep existing destinations and selectors under Cascade control. Require TLS support on each allowed enhanced route, including jump listeners. Validate a transfer against the authenticated original Cascade and an approved destination set before following it. Acquire a new connection challenge, retain the original account, and run existing room-ticket and admission checks. Never relay approval to a free-form target. A route with incomplete support must fail visibly without plaintext retry.

Closing Arena, logging out or changing accounts disables new approvals, cancels unconfirmed bindings and invalidates pending launches. The proposed first release allows an already admitted game to finish on its existing socket. A later connection requires the launch account again. Confirmation establishes a durable association, never an indefinite session grant. A stale listing, missing IPC peer, service outage or TLS error cannot trigger password entry in an enhanced game. Plain launch retains its own current sign-in behavior.

### Interfaces to register before implementation

| Surface | Proposed operations and caller |
| --- | --- |
| [Arena business API](../../api/openapi/matchcorearena-business.yaml) | Level 0 directory read. Level 1 connection approval, own pending binding status and explicit confirm/cancel. Use the authenticated account, a launch correlation ID and an opaque attempt ID. |
| Arena service API | Level 2 Cascade challenge registration, one-time confirmation lookup and pending association submission. Scope service identities to deployments and operations. |
| [Cascade management API](../../api/openapi/cascade-proxy.yaml) | Level 2 private lobby projection and account-scoped binding decision from Arena Server. Do not grant the desktop management access. |
| Desktop and game transport | Version the private launch channel, TLS application preface, challenge and transition to native RW frames together. Keep the [backend contract](../../api/openapi/cascade-backend-v1.yaml) and stock game packets unchanged. |

For business APIs use the shared response envelope and request correlation, with registered lower-snake-case failures for invalid selection, expired attempt, identity conflict, authorization refusal and dependency outage. Keep tokens out of URLs and diagnostics. Follow the audience restriction and replay guidance in [RFC 9700](https://www.rfc-editor.org/rfc/rfc9700.html). The internal operations above describe responsibilities only. Final schemas, deadlines and error codes require contract review.

## Desktop compatibility evidence

The Linux desktop installation reports RW 1.15, build 176 and bundles Java 8u131. The local client and Avalon-Helper copies of `game-lib.jar` have SHA-256 `8a550a37e2d8a5430866090d4e7d5892f9010b47f52a5a09350fc66c620deec9`. Treat this as one tested binary, even if another distribution prints the same game version. No game files ship with this design.

- The stock `assets/gui/multiplayerLobby.rml` runs a refresh on show and on Refresh. `Root::refreshServerListRaw` sets the busy label and schedules the load. `Root::displayServerListRaw` uses the existing row template, truncates the host label at 15 and restores the button. Its inline error only renders for an empty list. `Root::clickedServerRow` looks up a stable entry ID before the normal Join confirmation.
- The original internet request is GET with `action=list`, `game_version` and `game_version_beta`. The client uses two master sources. The [community multiplayer reference](https://rustedwarfare.org/wiki/多人游戏) also describes the merge. Substituting only one response can leave unrelated rows. Changing the shared master configuration would also affect unrelated operations.
- One logical enhanced refresh should obtain one complete snapshot before any original internet list fan-out. Keep local network discovery separate. No device-wide proxy, DNS override, traffic interception outside the opted-in game process or change to the installed game assets is needed.

### Offline fixture for the stock list reader

This is a local compatibility fixture, independent of the format the directory serves. It contains synthetic addresses and no live players.

```text
CORRODINGGAMES
mca-a,,176,lobby.example.invalid,,5123,true,CoreMatch,false,Lobby,skirmish,chat,1.15,false,,3,10,false,mca-a,false,,0
mca-b,,176,second.example.invalid,,5124,true,CoreMatch B,false,Lobby,skirmish,chat,1.15,false,,3,10,false,mca-b,false,,0
```

The tested reader looks for the marker in line one and splits subsequent lines on literal commas, preserving empty fields. It skips rows with fewer than 22 fields. Emit exactly 22 for this profile. Quoting does not escape a comma. The positions below are zero-based and describe only the tested lobby profile.

| Positions | Values and intent |
| --- | --- |
| 0, 18 | Same stable lobby ID. The reader prefers 18 and falls back to 0 when blank. |
| 1, 4, 14, 20 | Empty. No link metadata, LAN address or required mod text. |
| 2, 12 | Internal version `176` and display version `1.15`. |
| 3, 5 | Public Cascade game host and decimal TCP port. |
| 6, 8, 13 | Open `true`, game password `false`, LAN `false`. Cascade can still ask for sign-in after connection. |
| 7, 9, 10, 11 | Short host label, `Lobby`, `skirmish`, `chat`. No map or room name from a private game. |
| 15, 16 | Current lobby population and capacity. |
| 17, 19 | Both `false`. Keep the ordinary row flags. |
| 21 | `0` selects the direct host and port form. No additional master lookup is needed for this row. |

On 2026-12-16 a temporary Java test passed synthetic readers to the unmodified list parser and inspected the resulting queue and join targets in the bundled JVM. It made no connection to a master server or game server.

| Test input | Observed after completion |
| --- | --- |
| Both rows above | Two entries, with targets `lobby.example.invalid:5123` and `second.example.invalid:5124`. |
| Next refresh with only A, changing 3 to 4 | One A at 4/10, B removed. |
| Header only | Zero rows. The callback can run before stale rows are removed. |
| A with the last field and its delimiter removed | The 21-field row was skipped. |
| Bad header followed by A | Reader rejected the response. |

The probe establishes parser and target compatibility. It did not exercise the rendered page, the enhanced network path, game admission or another OS. Do not treat the stock reader's delayed cleanup or partial parsing as atomic validation. Check the entire new snapshot first and explicitly publish the final state on the game UI thread.

## Implementation checkpoints and release evidence

| Checkpoint | Required evidence |
| --- | --- |
| 1. Compatibility spike | Reproduce the fixture on the supported Linux build. Prove a native page can show, refresh, sort and select rows without asset edits. Verify the packaged JVM can validate the real certificate chain. Check same-port TLS and stock connections concurrently, fragmented first reads, invalid TLS and shutdown. Resolve packaging or transport incompatibilities before freezing the wire format. |
| 2. Directory and launch | Verify logged-out launch refusal, signed-in launch, missing game files, unsupported build, failed adapter readiness and ordinary startup. Observe one Arena list read per logical refresh, zero official internet list reads in enhanced mode and unchanged stock behavior in Original. Verify LAN, Direct Join and hosting separately. |
| 3. Snapshot changes | Test two lobbies, stale sources, asymmetric failures, full/empty states, wrong versions, duplicate IDs, expired selection, malicious labels, slow older responses, page close and retry. Confirm no private addresses, member data, stale rows or permanent busy state. |
| 4. Account flow | Run first confirmation, cancel, expiry, conflict, concurrent confirmations, repeat login, account switch, stale Redis state, lost responses, replay and wrong-deployment cases. Verify no game registration before authorization and no enhanced grant usable through the original port's plain protocol. Check log and process-argument redaction. |
| 5. Real admission | Join a Linux client through Cascade to a real Avalon lobby, confirm the account with `/whoami`, navigate to a room and back, reconnect and check the account again. Exercise an unavailable jump target and Arena logout. A sent redirect alone cannot demonstrate arrival. |
| 6. Rollback | Withdraw the affected lobby, disable enhanced launch, drain enhanced sessions and turn off enhanced negotiation. Verify ordinary launch and existing stock players still work. Preserve confirmed bindings and leave official publication disabled. |

### Checkpoint 1 results

- **Native Linux screen:** The test-only injector intercepted the single list loader entry on the tested RW 1.15 build. The original Multiplayer screen displayed two fixture rows, sorted them independently of fixture order, and opened the original Join confirmation for the selected row's host and ID. The original Refresh handler updated the player count, removed the absent row and cleared the busy label. The probe did not submit Join, change game assets or enable the feature in the shipped injector. Reproduce with `bash scripts/probe-arena-list.sh "<game installation>" --ui` in RW-Mod-Injector; omit `--ui` for the offline parser probe.
- **Loopback transport:** The Cascade test-only listener accepted stock and TLS connections concurrently on one TCP port, including fragmented starts, and preserved the original stock frame bytes. It rejected an invalid TLS hello and an unknown prefix, bounded an incomplete stock header and interrupted incomplete negotiations on shutdown. The bundled Java 8u131 negotiated TLS 1.2 and verified the hostname with a synthetic certificate trusted only by the probe. Reproduce in Cascade with `RW_GAME_DIR="<game installation>" go test -race ./internal/proxy -run '^TestArenaTransportProbe'`.
- **Temporary certificate gate for local development:** The loopback probe generates a private root, intermediate and leaf. The bundled JVM accepts the complete chain only with the root explicitly trusted by that test process. It rejects a wrong hostname, an omitted intermediate, and the same full chain with its untouched default trust store. Use this fixture for local integration; never use its trust settings on a public listener or in a shipped client.
- **Still open for staging and release:** Validate the intended deployment's full certificate chain against the unchanged bundled JVM trust store, using an approved staging game endpoint and certificate hostname. The loopback result does not establish public trust. Shared interfaces still require contract review.

The initial compatibility probes did not exercise live game traffic, account binding, deployment, or product UI. The implementation and its later local evidence are listed separately below.

### Local implementation evidence

| Checkpoint | Verified locally | Still open |
| --- | --- | --- |
| 1 | The shipped adapter completed its startup handshake on the bundled Java 8 runtime. The native build 176 probe exercised refresh, Join, registration interception, redirect source checks, and native retry worker dispatch. | Verify the actual staging listener with the unchanged JVM trust store and both correct and wrong hostnames. |
| 2 | The desktop Go race suite and frontend build passed. The launch handler refused signed-out Enhanced use. The real build 176 launcher probe verified missing and unsupported files, adapter readiness timeout and recovery, and ordinary Injector startup. Both the native probe and a socket trace of the packaged Enhanced client found no official list requests on page open or Refresh. In the integrated run, Original launched without a Java agent, loaded the official list, hosted a private match, and accepted a second stock player via Direct Join. | Verify native LAN broadcast discovery. |
| 3 | Desktop, server, and Cascade Go race suites passed. Native fixtures updated counts, removed absent rows, retained LAN, and showed a directory error. A delayed native probe (Injector `35a89ee`) discarded the closed page's response, skipped a superseded page's request, and rendered fresh rows alongside LAN on the latest page. Live native Refresh verified total source loss and recovery, and separately removed and restored only the affected row during a two-source outage. Native Join of the surviving row reached its Avalon roster while the other source was still unavailable. | No remaining outage case in this stage. |
| 4 | The integrated Linux desktop showed explicit consent, made one automatic native retry, and entered the real Avalon lobby. Cancelling an earlier attempt kept the room empty and a fresh join still required consent. Arena SQL tests on disposable MariaDB withheld confirmation until a simulated Cascade callback succeeded. Cascade tests on disposable MariaDB verified that concurrent confirmations selected one owner, exact replay survived reopening the store, and purging temporary attempts preserved the binding. | Exercise the remaining staged failure cases on the integrated services. |
| 5 | Live native reconnect moved the authenticated player between two real Avalon rooms using the same disposable native server UUID and returned them to the main room. Both room rosters and `/whoami` verified the result. Desktop logout preserved the admitted socket and prevented a fresh transfer grant. Cascade rejected an unavailable jump without sending a redirect. Stock and Enhanced joined concurrently in the separate rollback run. | Resolve the deployment policy for routes whose backends advertise different native server UUIDs. |
| 6 | Live Arena and Avalon verified withdrawal, refusal of new initial admissions, negotiation drain, uninterrupted stock play, and confirmed binding retention. The two-room run additionally verified native transfers in both directions while publication remained withdrawn. | Retain the default-off configuration until the release gates are signed off. |

Cascade's `TestEnhancedFirstUseRegistrationRequiresDurableConsent` exercises checkpoint 4 over real loopback game TCP and TLS with a migrated SQLite store. The first connection reaches backend preregistration but closes without forwarding `RegisterPlayer` or binding the backend identity. After confirmation, a fresh TLS attempt binds its new backend session and forwards the unchanged native registration. Cascade `40a99fc` seeds a stock quick-login entry for the same native identity but a different owner. Neither Enhanced connection reads or writes the cache, and the conflicting entry remains unchanged. Five race-enabled repetitions passed with a disposable Redis using `CASCADE_TEST_REDIS_ADDR`; without that setting, the test uses a cache fixture. Both modes use an Arena grant fixture and a backend protocol fixture, not deployed Arena or real Avalon.

Cascade `65ebdc8` extends the same loopback test with a stock connection to the shared ingress after the Enhanced retry. The same native identity follows the legacy quick-login path and registers on a separate backend session without registering or consuming an Arena challenge or submitting consent. Ten targeted race-enabled runs and the full proxy race suite passed with the cache fixture.

Cascade `46512db` keeps the stock `/login` and `/claim` commands out of Enhanced sessions, including the case-insensitive `cascade:` command namespace. A session already approved through Arena consumes these commands locally without echoing their arguments or entering stock authentication. Enhanced sessions cannot open Cascade's stock credential prompt. The new command regression and the existing stock chat gate and binding-renewal tests passed ten race-enabled repetitions; the full Cascade race suite passed. This verifies command handling, not a new live room admission.

Cascade `4bd0c7a` keeps consent submission, decision, and purge queries out of GORM tracing. The migrated SQLite regression reproduced private values in those traces with the original logger. After the fix it verified that the attempt ID, launch ID, Core UUID, native identity, and player name were absent while an ordinary SQL query still traced. The Cascade database, application, API, and proxy race suites passed.

Cascade `eeed08e` extends SQL trace isolation to the Enhanced registration lookup, including both an unclaimed identity and an existing owner. It reads the saved locale from that same row instead of issuing a second traced query. The migrated SQLite regression found no private values in the Enhanced queries while a stock lookup still traced; the full Cascade race suite passed. This covers the Cascade admission database boundary only.

Avalon `bdbbd1a` replaces raw values in the identity bind endpoint's logs with fixed outcomes. A regression over local HTTPS reproduced the disclosure before the fix. Afterward, successful binding, a mismatched session, and an invalid audience retained their response statuses and logged outcomes without the native player ID, session IDs, audience, token ID, or compact token. Ten targeted race-enabled repetitions and the full gateway race suite passed. The earlier live logs predate this fix; the combined deployment's admission diagnostics have not yet been rechecked.

Cascade `debce7f` adds a MySQL 8.4 regression for simultaneous confirmations by two Core accounts, both when a guest binding exists and when the native identity has no row. The fresh-row variant reproduced insert deadlocks or an unintended stock `quick_auth=true` before the fix. Both variants passed 60 race-enabled repetitions afterward: exactly one account claimed the identity, the other received an ownership conflict, and reopening the store, replaying the winning decision, and purging both temporary attempts preserved the winner with `quick_auth=false`. The full Cascade race suite passed. This verifies the SQL ownership boundary, not competing confirmations through Arena HTTP or native room admission.

On 2026-12-17, two disposable human accounts obtained pending consent for the same fresh native identity through hostname-verified game TLS, Arena Server `7d42e67`, and Cascade `debce7f` backed by MySQL 8.4. In two runs, concurrent HTTPS decisions returned one `confirmed` and one `conflict`. Status and exact replay returned the same outcomes, reversals were refused, and SQL found only the winning owner with stock quick authentication disabled. The losing account's fresh authorized connection could not register in the real `GW01` roster. The winner reached Avalon's identity bind but the generated registration did not enter the roster. This verifies the live service race and losing registration refusal; repeat admission by a real game client remains a separate check.

At 10:34 local, a separate run used the packaged Linux desktop `c936c1e`, adapter `2141982`, and the real build-176 game against the same isolated Arena/Cascade/MySQL stack. One first-use confirmation produced one durable decision and one fresh approval; the player appeared in the real `GW01` roster. Exiting Java emptied the roster. After a new JVM launch, a manual native Join produced one approval, no new binding status or decision request, and the same player returned to the authoritative roster and native battleroom. This verifies real repeat login on the fixed stack, not the concurrent claim winner specifically.

At 10:40 local, Launch Original used the same game profile and Direct Join on the same Cascade game port, without the adapter. Avalon recorded the same native identity in `GW01`, but the game received stock Armorial sign-in guidance instead of Enhanced authentication. After dismissing the prompt, it still received instructions to sign in before chatting. No new Arena approval, binding status, or decision request was observed. This checks that a previous Enhanced admission and its durable binding do not sign an Original session in.

A separate Linux launch probe used the release-pinned adapter `2141982`, the pinned game, and the bundled JVM. It completed three authenticated bootstrap handshakes and verified in memory that each generated bootstrap secret and launch ID were absent from the live Java process's `/proc` arguments and environment and from captured startup stdout and stderr. This covers launch-time IPC values only, not a logged-in account's credentials or the logs of a live admission.

Arena Client `c936c1e` rejects redirects and other non-2xx statuses on the RW HTTP path without exposing raw failure responses. The regression supplied a success-shaped HTTP 307 and a 401 body containing a private marker to directory, approval, binding status, and binding decision calls. It failed before the fix and passed 20 times under the race detector afterward; the full desktop race suite passed. This verifies the desktop HTTP boundary with a fixture, not a live credential audit.

Arena Server `7d42e67` fixes a confirmation whose reply is lost before the local consent deadline. Once the prompt expires, the status hides consent details and reports `waiting` while the reserved decision remains uncertain. Only an exact replay can reconcile it with Cascade while the attempt is retained; a reversal conflicts, and a first decision after expiry is not dispatched. The regression failed before the fix and passed five times under the race detector on disposable MySQL 8.4. It simulates the lost reply at the callback boundary; it does not exercise a dropped HTTPS reply between deployed services or a new native retry.

On 2026-12-17 at 09:11 local time, a loopback HTTPS relay dropped the first real confirmation reply from disposable Cascade `ce8698d` to Arena Server `7d42e67`, after Cascade returned `confirmed`. The Cascade SQLite store contained the matching durable owner before Arena replayed anything. Arena returned HTTP 503 `rw_dependency_unavailable` (request ID `d5e9f9ad-1636-4e4a-8054-5ba401dd15ac`) and the attempt remained `pending`. Arena rejected a reversal with HTTP 409 without calling Cascade. The relay verified a byte-identical decision on the next Cascade call, and Arena returned `confirmed` (request ID `225d891f-8aed-41f4-94f2-14f91c2b7d66`). Another replay returned the locally recorded outcome without a third Cascade call. A separate authorized TLS connection with a fresh challenge reached real Avalon preregistration, and `GW01` stayed empty throughout. This was a service and wire probe before the consent deadline, not a desktop automatic retry or evidence of room membership.

At 09:17 local time, a fresh disposable account and native identity repeated the fault through the packaged Linux desktop (`923a774`, adapter `2141982`) and RW build 176. A private CA in the disposable game copy preserved TLS hostname verification. The desktop showed first-use consent while the real `GW01` roster was empty. One Confirm click produced Arena HTTP 503, a status lookup, then HTTP 200 on the replay. The relay recorded one dropped `confirmed` reply (Cascade request ID `f5ae09bfff0a7eb070490e56ee6a49cf`) and one byte-identical successful replay (`e94b6a39e49e931779e511b1fc2d04b9`). Service and desktop logs showed exactly one new challenge and approval after confirmation, without another manual Join. The authoritative `GW01` roster and native battleroom both showed the test player. This verifies automatic native retry and actual admission after real HTTPS reply loss; it does not verify post-deadline desktop retry or a new `/whoami` result.

Arena Client `a7c2936` adds a deterministic handler regression for credential replacement while consent is open. Through the desktop token setter, replacing account A with B hides A's prompt, rejects its stale Confirm, releases the waiting handler without consent, and cancels A's ability to submit a confirmation. B's prompt shows its own account and rejects A's dialog ID. The targeted regression passed 25 times under the race detector, and the full desktop race suite passed. This proves the handler and pinned-session boundary, not a packaged UI account switch or its effect on a live game socket.

On 2026-12-17 around 10:00 local, the production-mode Linux desktop at `c936c1e` and the pinned adapter `2141982` opened a real first-use consent prompt for a fresh build-176 native identity. A loopback HTTPS relay returned one synthetic expiry response to the desktop's regular invite poll while the prompt was visible, then forwarded the real refresh request to Arena. Refresh returned HTTP 200; the desktop retained its signed-in view and dismissed the prompt. The only decision request returned HTTP 200 and Cascade's read-only SQLite query found `cancelled` and no claimed binding. The relay observed one initial approval and no retry, and the authoritative `GW01` roster stayed empty. The old game remained open, but its next native Refresh cleared the Arena row and displayed an unavailable message, while an independent directory request remained healthy. An in-memory comparison confirmed distinct access and refresh values before and after rotation and found none of those four known disposable values in the live JVM arguments, environment, or captured desktop, relay, Arena, Cascade, and Core logs. This tests a same-account credential rotation before admission; it does not test a different-account switch in the packaged UI, redaction of every possible diagnostic, or an admitted socket during rotation.

An owner-approved technical smoke test used the real Avalon backend from a disposable, loopback-only Cascade with separate SQLite and Redis. Cascade matched Avalon's command catalog, became ready, listed one real room and relayed a stock preregistration response (packet 161). The smoke did not submit a native registration or wire Enhanced OAuth admission. Separately, a temporary remote TLS listener reached through an SSH tunnel passed hostname verification with the bundled JVM when that probe trusted the temporary CA. Wrong-host and stock-trust checks rejected the certificate. Neither test changed production listeners or the installed game trust store.

On 2026-12-16, a separate live protocol probe used isolated Core, Arena, and Cascade (`2b2e651`) services, disposable databases, and a private CA. Core issued and verified all five directional RW service scopes and rejected incorrect and missing audiences for each. Arena's public directory published an eligible build-176 row from a real Avalon room read through Cascade's scoped HTTPS endpoint. A disposable human account signed in through Arena, approved a fresh TLS challenge, and received packet 161 from the approved real Avalon backend. The first registration fixture produced a human-owned pending association. Arena confirmed the binding through Cascade, and an exact confirmation replay also succeeded. A new TLS socket obtained a distinct authorization and reached Avalon preregistration. This was a wire and service probe: it did not drive the Linux desktop, send the retry's native registration, or assert Avalon room membership, a live transfer, or rollback.

The production-mode Linux Arena binary and release-pinned adapter (`5bd6acc`) subsequently drove the actual build-176 game on an isolated display. The copied bundled Java 8 JVM trusted the test CA and verified the actual Cascade game listener. The wrong hostname and the unchanged installed JVM trust store rejected it. A disposable account signed in through Arena and opened the live directory in native Multiplayer. An expired Join selection failed without a challenge; a refreshed selection opened the stock Join dialog and triggered Arena's account-binding prompt. At 23:16 local, after the tester confirmed, Arena recorded one fresh game challenge and approval without another manual Join. Avalon's `GET /v1/rooms/GW01/players` confirmed the test player's membership, `/whoami` returned authenticated, and `/rooms` opened the native room selector. The approved backend had no second room, so this run does not verify transfer or return. It also did not replace the release certificate gate.

With a second real Avalon backend, the native chooser offered `QA02`. The updated adapter (`7833e86`, pinned by Arena Client `4f012a6`) carried Cascade's exact-room selector and reached the destination's Enhanced registration gate. Cascade stopped registration because the destination identity was unbound; the destination roster remained empty. Native preregistration on both routes confirmed that the engines advertise different server UUIDs. Build 176 derives its registration identity from its local client ID and the advertised server UUID, so a binding on one of these engines does not establish ownership of the identity on the other. This verifies that the redirect reached the registration gate, not transfer membership or return.

In a separate loopback-only run, two real Avalon instances shared the disposable helper's persisted test UUID; native preregistration verified equality before the run. The first join was cancelled in Arena, leaving `GW01` empty. A fresh native Join prompted again; explicit confirmation and the automatic retry put the player in `GW01`. The native chooser then transferred the same player to `QA02`, with departure and arrival established by the two control API rosters and authenticated status by `/whoami` in `QA02`. After `SIGUSR1` and an empty Arena directory response, `/goto GW01` returned the player to the main lobby and `/goto QA02` transferred them back. The rosters and still-empty directory verified both moves during withdrawal. The published Cascade (`ce8698d`) and adapter were unchanged; no production UUID was copied or changed. This establishes the path for an already-bound identity shared by both rooms, not a policy for new identities on other backends.

The isolated Cascade at `ce8698d` admitted an unmodified build-176 client through native Direct Join and an Enhanced client from Arena concurrently on the same game listener. The real Avalon's `GW01` roster contained both players. `SIGUSR1` made Arena's public directory return an empty success and caused a new, hostname-verified TLS connection to reject its initial hello. `SIGUSR2` reported one active Enhanced socket and refused to stop negotiation. After the Enhanced game exited, `SIGUSR2` stopped negotiation and a fresh TLS handshake failed. The stock player's original TCP connection and Avalon roster entry survived; the game still received its normal sign-in guidance. The disposable Cascade database still contained the Enhanced player's confirmed binding. The stock client also loaded the official internet list. This did not verify live transfer during withdrawal, LAN, hosting, or the public-trust release gate.

With Enhanced negotiation still stopped, the Arena desktop's Launch Original button started the bundled stock JVM without a Java agent. Original loaded the official internet list and used Host Private. The battleroom showed hidden visibility. A second unmodified build-176 client used Direct Join over loopback, appeared in the host's roster, and received the native start event and loaded the same match map. This tested private hosting and Direct Join independently of Cascade; the second client did not discover the host automatically in this same-machine setup.

A process-tree socket trace covered the packaged desktop and build-176 game from Enhanced launch through opening Multiplayer and clicking Refresh. With the disposable directory withdrawn, Arena logged one successful `GET /api/rw/lobbies` for each action and the trace showed no connection to an external service port. As a positive control, Original on the same desktop attached to the same trace connected to both official list endpoints after opening Multiplayer, and the game's log confirmed both lists loaded. This comparison covers page open and Refresh, not Join or reconnect.

In the isolated single-source outage test, pausing Cascade's process left Arena reachable. Once the last projection was no longer fresh, `GET /api/rw/lobbies` returned HTTP 503 with `rw_dependency_unavailable` and a request ID. Native Refresh removed the previously displayed `Avalon Test` row and displayed an unavailable message, rather than reporting a healthy empty list. After Cascade resumed and Arena polled successfully, Refresh in the same build-176 game restored the row; native Join then put the player in the authoritative `GW01` roster. No production process was paused.

The separate two-source HTTPS run used two loopback Cascade processes with distinct deployment IDs, management audiences, and scoped credentials. Each projected a different real Avalon room. The public directory initially returned `avalon-accept` and `avalon-partial`. With only the second Cascade paused, it returned only `avalon-accept`; after the second recovered and Arena polled again, both rows returned. All three responses were HTTP 200 successes with request IDs. This verifies partial degradation and recovery at the deployed directory API; native Refresh and Join were not exercised in this run.

In a follow-up using the same two-source endpoint and the published adapter (`2141982`), native Multiplayer displayed `Avalon Test` and `Avalon Second`. Clicking Refresh while the second Cascade was paused removed only `Avalon Second` and showed no directory error. After the source resumed and Arena polled it successfully, another Refresh restored both rows in the same running game. This verifies native display and recovery, not admission during a partial outage.

For the admission check, the second Cascade used its own explicit SQLite path. With the first Cascade paused, Refresh showed only `Avalon Second`. The first native Join registered a challenge and stopped for consent. After explicit desktop confirmation, Arena logged exactly one further challenge registration and approval, and the authoritative `QA02` roster showed the player before the first Cascade was resumed. Both directory rows returned after recovery. An earlier join on this topology was refused when a relative SQLite path pointed both Cascades at the same binding store; the existing binding was not overwritten.

Automatic LAN discovery was not observed in the stock Linux build-176 baseline. On 2026-12-17, two verified copies of the pinned JAR ran through the stock script without an agent on separate network namespaces linked by virtual Ethernet. Host Private opened TCP and UDP port 5123. Stock Direct Join to the host's Ethernet address put both players in the native battleroom, establishing that the peers could reach one another. After disconnecting only the client, it returned to Multiplayer and refreshed while the host stayed active. Over more than one minute, captures on both Ethernet interfaces saw the test's broadcast control packet but no discovery datagrams, and the client showed no LAN row. The official directory was unreachable in this isolated network. The pinned JAR contains a broadcast worker (`j.af`), but inspection found no worker construction; the network engine references it in teardown. This establishes a negative stock baseline under those conditions, not successful discovery or a general claim about other builds or hosting modes. The Enhanced probe verifies preservation of existing LAN rows only.

A follow-up native UI probe in Injector `b2e53fa` inserted a LAN row into build 176's native discovery queue, refreshed Arena rows, then selected the LAN entry through the original Join confirmation. It verified that the confirmed address remained the stock `host:port` rather than an Arena token and that the stock connector opened TCP to the LAN endpoint, accepted by a loopback listener. This verifies coexistence and the native LAN Join path across Enhanced refresh; the fixture does not generate discovery broadcasts or establish automatic LAN discovery.

A local Linux production bundle used clean Arena Client revision `923a774` and CI-built Injector revision `2141982` with the release workflow's pinned ASM checksum. The archive contained only the desktop executable and `rw-mod-injector.jar`. The extracted adapter passed the shipped premain handshake and socket-closure probe against the pinned game and bundled Java 8; the CI logic and TLS fixture tests also passed on that JVM. The Arena Client race suite and SamuelClient interop and game-service race suites passed separately. This was not a tagged release, an unchanged-JVM check of a publicly trusted staging listener, or a live Minecraft/BedWars handoff.

A follow-up probe ran the Arena Client launcher functions on a separate copy of build 176 using the bundled Java 8 and an isolated X display. Removing the stock script or game JAR produced the corresponding installation error; substituting an unsupported JAR blocked Enhanced command creation. A test adapter passed JAR preflight and entered the JVM's premain but did not authenticate. The launcher returned its readiness error after the five-second deadline and reaped that child; a fresh launch with the extracted release adapter completed authenticated readiness. The unmodified stock script opened a visible game window without a Java agent or Arena session. The extracted Injector also opened a visible game window in ordinary premain mode with no Arena bootstrap and a disposable loopback control URL. This was a launcher-level probe, not a new end-to-end desktop sign-in run; the signed-out error was verified separately at the desktop handler boundary with `TestRWLaunchDefaultsToOriginal`.

On Linux, Arena Client `923a774`'s real interop sender delivered a BedWars handoff to a running SamuelClient `e1f5539`. With the receiver stopped, the sender invoked the registered `matchcore://` handler, which started the isolated SamuelClient binary and completed delivery. The destination was deliberately unreachable and remained marked as such; this checks the push and deep-link wake flows, not Minecraft admission. SamuelClient's fixture-based login, installation, and launch smoke also passed. VelocityGate passed 31 routing, configuration, and HTTP tests; BedWars common passed 115 tests including room assignment and match reporting. Arena Server `01674c1` passed the full race-enabled HTTP and SQL integration suite on disposable MySQL 8.4, including BedWars lifecycle and the legacy-upgrade, concurrent, and idempotent migration paths through v9. That suite stubs Core and submits plugin events through HTTP.

On 2026-12-17 at 09:45 local, two vanilla Minecraft 1.8.9 clients logged in to disposable CraftBukkit 1.8.8 with the BedwarsRel 1.3.6-SNAPSHOT plugin. The server recorded both `/bw join arena-e2e` commands. Both clients received successful room entry and the match started at 09:45:16. Both client displays showed the running match timer and one player each on Red and Blue. This verifies actual client admission and match start through the legacy manual join path. This isolated run used offline mode, disabled match reporting and Arena assignment, and did not exercise a SamuelClient launch, Velocity routing, or match settlement.

At 10:08 local, two vanilla Minecraft 1.8.9 clients entered a second disposable match through Velocity 3.4.0 with VelocityGate 1.0.0. Each logged in through the CraftBukkit 1.8.8 hub, transferred to the BedWars backend, and entered `arena-e2e` without `/bw join`. The assignment fixture recorded two authenticated lookups per player, one from VelocityGate and one from BedwarsRel. BedwarsRel logged both room joins with `group_id=91`. Both clients logged match start at 10:08:06, and both scoreboards showed a running timer and one player per team. The run used a private loopback-only network and offline Minecraft identities. It verifies real proxy routing and plugin room admission with vanilla clients and a fixed assignment response; it does not verify Arena match formation, SamuelClient launch, or settlement in the same run.

At 10:16 local, a real disposable Arena Server with fresh MySQL 8.4 and Redis formed `1v1` group `1` from two HTTP queue joins and reserved `arena-e2e`. Only Core identity resolution was simulated, mapping the two offline Minecraft profiles to Arena users; assignment and room lifecycle endpoints were real. VelocityGate sent both vanilla 1.8.9 clients from the hub to the managed BedWars backend. BedWars used the room's explicit `A` to Red and `B` to Blue mapping, reported both players present, and advanced Arena's room state from ready `waiting` through `starting` to `running`. Both clients logged the same match start at 10:16:24. After one client disconnected, Arena still returned its group `1` rejoin route. The client connected through Velocity again and showed the existing match timer and one player per team; the same Arena room remained `running` at revision 8. This confirms real formation, managed room admission, match start, and live reconnect in one run, with clients started directly rather than by SamuelClient. Settlement was not tested in this run.

In the same isolated deployment, the service API registered a fresh test challenge for the first Cascade's eligible lobby. The second configured Cascade principal used a valid consume scope and the exact attempt tuple but received HTTP 404 `rw_attempt_unknown`. The owning principal still received HTTP 202 while the attempt awaited approval, then HTTP 410 `rw_attempt_expired` after the configured deadline elapsed without approval. Every reply included a request ID. This verifies scoped deployment ownership and natural challenge expiry through Arena, Core, and the Arena SQL store; no client was admitted by this API probe.

The isolated deployment and rollback have not been signed off. An HTTPS check from the development environment rejected the candidate hostname `qd.samuelcheston.com` due to certificate name mismatch; this is not a probe of the staging game listener. No public trust bypass or production enablement was used.

After the isolated Arena server was updated to `352fbf8`, native Join with a rejected desktop session returned HTTP 401 from `/api/rw/approval`; the public directory remained healthy and the authoritative `GW01` roster stayed empty. A second disposable account then signed in through the desktop and tried the first account's unchanged native registration identity. Cascade recorded a binding refusal and `GW01` remained empty. After the copied game generated a fresh native identity, the second account received its own consent prompt and explicit confirmation led to `GW01` membership.

In that session, Arena logged successful desktop logout at 00:16:45 local time on 2026-12-17. `GW01` still contained the player immediately afterward; Cascade logged the end of that registered session at 00:18:20. The departure reason was not established. This verifies that logout did not immediately close the admitted connection, but does not verify post-logout gameplay or refusal of a native reconnect.

A repeat with the published Injector `2141982` (Linux release pin `923a774`) used a fresh disposable account and a confirmed native binding. Arena logged successful desktop logout at 04:28:01 local time on 2026-12-17. The same established TCP socket and `GW01` roster entry survived, and native `/whoami` returned authenticated. Cascade sent the `/goto QA02` redirect at 04:28:50. Arena recorded no new challenge or approval after logout, no destination connection was observed, and the `QA02` roster remained empty. A second `/whoami` returned authenticated over the same source socket after the redirect. This verifies continued use of the existing session and refusal of a new transfer after desktop logout, not completion of a match.

At 04:30 local time, only the disposable `QA02` Avalon process was paused, and its control API timed out. A new `/goto QA02` from the still-admitted native `GW01` session received “No room found with code: QA02” without a new Cascade redirect. The original TCP socket and `GW01` roster entry remained intact. After the destination resumed, its control API responded and its roster was empty. This checks Cascade's route rejection before a client reconnect, not a destination failure after a redirect has already been sent.

### Reviewed implementation points

- RW-Mod-Injector `8773835` — `InjectorAgent.java::boot`, `Engine.java::systemMessage` and `installer/install.sh`.
- MatchCoreArena-Client `5075fa7` — `frontend/src/App.tsx::renderContent`, `main_test.go::TestAppBoundSurfaceIsReadOnly`, `internal/interop/interop.go`. SamuelClient `e1f5539` — `internal/interop/interop.go` and `internal/services/bedwars_launch.go`.
- MatchCoreArena-Server `289ae1e` — `internal/auth/client.go::LookupTokenUUID` and the [Armorial verification API](../../api/openapi/hrpauth-business.yaml).
- Cascade `a1d437d` — `internal/backend/directory.go::SnapshotRooms`, `internal/proxy/server.go::handleConnection`, `internal/proxy/session.go::bindRegisteredPlayer`, `restoreAuth`, `activateSignIn`, `internal/proxy/lobby.go::handleLobbyReply` and `internal/proxy/hosted.go::redirectToHosted`.
- Avalon `b3f1b3a` — `internal/net/gateway/rooms.go::buildSummary` and `internal/net/gateway/control.go`.
