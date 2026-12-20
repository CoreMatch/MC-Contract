# Standalone RW sign-in v1

**Withdrawn · 2026-12-20.** This specification is withdrawn. SamuelClient v0.4.0 is the released desktop launcher and signs in through Armorial Core (`samuel-desktop` OAuth) plus scoped `rw.profiles`/`rw.launch` grants. The standalone RW Launcher is retired and no standalone RW account login ships. The `/v1/account/*` operations in the [Gyllir OpenAPI](../../api/openapi/armorial-rw-business.yaml) are withdrawn in contract 0.6.0. The text below is retained as a historical record; the optional Gyllir `standalone_login` implementation is scheduled for removal.

**Planned · 2026-12-17.** The Linux RW Launcher uses one trusted Gyllir HTTPS API root for authentication and online launch. RW handles Core login, second factors and user token disposal. The launcher can switch between the owner's RW profiles without repeating sign-in. Arena retains its existing integration.

The [RW OpenAPI 0.6.0](../../api/openapi/armorial-rw-business.yaml) defines requests, responses and authentication. The eleven account operations are withdrawn and marked `x-withdrawn` and `deprecated`. See the [error registry](../../api/error-codes.md), [Core OpenAPI](../../api/openapi/hrpauth-business.yaml) and [parent specification](Specification-Draft.md). RW-Launcher at `a079eaa` still contacts Core directly. This document specifies the migration and makes no claim of runtime support.

The [online profile startup specification](Online-Lobbies-and-Invitations.md#online-profile-startup) defines name eligibility and migration for both providers. Keep historical names readable and offer rename before a new launch.

## Establish trust before entering credentials

1. Provision only `api_root`, an absolute HTTPS root including any fixed path prefix. Reject userinfo, query, fragment, ambiguous paths and redirects. The production value remains unset. With no root, keep stock launch available and make no authentication requests. Only a trusted configuration change can replace the root.
2. Before sign-in or session restore, fetch `GET /v1/metadata` anonymously from that root. Validate the schema, including the opaque issuer and 1–15 second directory limit. Require game build 176, verification version 2 and capability `standalone_login_v1`. Fail closed on incompatible or unavailable metadata. Never discover a Core endpoint or change host from an API response, game server or mod.
3. Pin the first valid issuer for the provisioned root in protected local state. Display the root and issuer at sign-in. Bind all subsequent requests, responses and saved credentials to this pair. On issuer change, block credential use, show the old and new values, require explicit confirmation and sign in afresh. Rejection leaves online mode blocked. A different root requires a separate binding even if it claims the same issuer. Never send old secrets to a replacement authority.
4. Use the same root for the agent. A first-party relay is possible only with explicit routes, equivalent credential handling and no redirects. Satellite presence alone does not enable relay. Game connections to trusted lobbies follow [socket transport v2](Socket-Transport-v2.md) separately.

The native Go layer owns network calls and secret state. React submits transient form values, clears them and receives only display data, factor choices, deadlines and sanitized outcomes. Keep all tokens, proof secrets and challenge handles out of the webview, URLs, process arguments, analytics and logs. Store reusable credentials in the system keyring, scoped to the binding, account and session. Use memory only when secure persistence is unavailable. Never store passwords or factor values.

## Login and second factors

```mermaid
sequenceDiagram
    participant L as RW Launcher (Go)
    participant R as Gyllir
    participant C as Armorial Core
    L->>R: GET metadata and check binding
    L->>R: POST account/login with email, password and fresh client secret
    R->>C: POST oauth/login-ticket
    alt Core requires a factor
        C-->>R: Short-lived ticket and allowed methods
        R-->>L: factor_required with RW challenge and supported methods
        opt Email selected
            L->>R: POST account/login/email
            R->>C: Send code for this ticket
        end
        L->>R: POST account/login/verify with one offered factor
        R->>C: Verify ticket and factor
    end
    C-->>R: First-party user tokens
    R->>R: Discard refresh token
    R->>C: Verify human identity and active status
    R->>C: Revoke transient access token
    C-->>R: Revocation acknowledged
    R-->>L: signed_in with RW account grant
    L->>R: List profiles and exchange one selection
    R-->>L: Single-profile RW login
```

Only the three login operations are anonymous under `/v1/account`. Reject Authorization there. For each new login, generate a fresh 32-byte random `account_client_token` in Go. Keep it through successful account rotations. All following route names in the table are POST paths relative to the respective service root.

| RW request | Server-side Core request |
| --- | --- |
| `/v1/account/login` with issuer, email, password and account client secret | `/oauth/login-ticket` with the email as `identifier` and the supplied `password`. The current Core controller reads `email`. Include that alias with the identical value in the same JSON object for compatibility. Never retry with alternate fields. |
| `/v1/account/login/email` with issuer, RW challenge and account client secret | `/email-2fa/send` with `login_ticket` only. Core selects the recipient. |
| `/v1/account/login/verify` with the same proof, `factor` and string `value` | Send `login_ticket` plus exactly one mapped value. Use `/totp/verify` with `passcode` (six digits), `/email-2fa/verify` with `code`, or `/user/security/recovery-key/verify` with `recovery_key`. |

Accept exactly one Core outcome. Direct token issuance proceeds to identity verification. For a ticket, intersect Core's `second_factors` with `totp`, `email` and `recovery_key`. Check consistency with the supplied factor flags and enforce the stored offer on every operation. A WebAuthn-only offer stops with `rw_factor_unsupported`. Recovery requires an explicit offer. Never substitute password-only `/internal/verify-credentials` or weaken a Core hook decision.

Return `factor_required` with a random RW `rwc1.` handle. Keep the Core ticket only in a shared, short-lived challenge record, encrypted with authenticated encryption and a separately held key. Authenticate the binding, handle and client-secret digests, offered factors and expiry with the ciphertext. Cap the deadline by Core's `expires_in` measured from request start. Never renew on send or verify. Delete the ticket on terminal outcome or expiry.

Reserve a pending challenge atomically across replicas before contacting Core. Check the binding, proof, deadline and attempt limits first. Serialize email sends and verifications. A confirmed send or definitive incorrect factor may return to pending within limits. Successful verification consumes the challenge once. An ambiguous upstream outcome, interrupted reservation, exhausted budget or expiry makes it unusable. Never replay a password, send or factor automatically. Recheck the reservation and deadline before issuing a session. Ignore late results for canceled work and still dispose of any returned Core tokens.

### Complete the Core exchange

- Discard the Core refresh token immediately. Never persist either Core user token, even encrypted. Never use Core refresh for RW renewal.
- Resolve the access token through `POST /internal/verify-token` with `token` and no resource. Require `is_service: false` and a valid human UUID. Check `POST /internal/rw/account-status` with that UUID and require `active: true`. Use a dedicated non-super, unbound service credential with `ops.token.verify` and `ops.rw.accounts.read`. Keep that credential on RW.
- Immediately call `POST /oauth/revoke` with the access token in `token`, including on verification failure or cancellation. Run cleanup with its own bounded timeout. Only this idempotent cleanup may retry within that budget. Require confirmed success before granting a session. On uncertainty discard the token and return `rw_dependency_unavailable`. Never apply this cleanup to a caller's Arena bearer.
- Core revokes the access token only. Discarding its refresh token leaves the Core refresh record subject to Core expiry. An interrupted exchange can also leave an unreachable token alive at Core. This design supplies no persistent cleanup queue or global Core logout.
- Map the verified UUID privately to the existing profile owner and an issuer-local random stable `account_id`. Return a login-time display label from `username` or a neutral label if absent. Do not expose the Core UUID, UID, email field, scopes or raw response. Create a fresh `session_id` even for a returning account with zero profiles.

### Failure handling

Use bounded UTF-8 JSON, reject duplicate and unexpected request fields, require the unified envelope and read successful results from `data`. Send `Cache-Control: no-store`. Return a request ID and safe messages only. Suppress request and response bodies at proxies, application tracing and exception handlers. Limit attempts by source, account and challenge across replicas, including email sends.

| HTTP and login code | Client action |
| --- | --- |
| 400 `rw_request_invalid` | Correct input. |
| 401 `rw_auth_refused` | Show a generic rejection. Only retry a definitively incorrect factor by explicit entry on a live challenge. |
| 403 `rw_auth_refused` or `rw_factor_unsupported` | Stop. No alternate authority or method outside the offer. |
| 410 `rw_login_restart` | Forget the unusable challenge and start a new login. |
| 429 `rw_login_rate_limited` | Wait at least `Retry-After` seconds. Respect the original deadline. |
| 503 `rw_dependency_unavailable` or unknown login outcome | Drop pending state. Require a fresh login attempt. |

## Account and game credentials

Authenticate each route with exactly its declared scheme. Do not try a second verifier after failure. Store high-entropy RW bearer and client secrets as domain-separated digests on RW. Compare proofs in constant time. Public IDs alone confer no authority.

| Credential | Authority |
| --- | --- |
| `RWAccount` | Opaque, locally issued `rwa1.` bearer. Use for authenticated `/v1/account` operations only. No Core, service or game access. |
| `CoreUser` | Existing human bearer for Arena's `/v1/profiles` operations, `/v1/auth/exchange` and `/v1/auth/revoke`. Existing ownership rules remain in force. |
| `RWPlayer` | One issuer, owner, profile and build. Existing player launch, validation, rotation, invalidation and join operations only. |

**Account lifetime.** Default to 15 days (1,296,000 seconds), configurable by the issuer. All deadlines are exclusive UTC instants checked by RW. `GET /v1/account` restores non-secret account and session information. Verify the saved binding and identifiers. A read, profile change, exchange, launch, validation or join never moves the deadline.

**Explicit renewal.** Before expiry, `POST /v1/account/refresh` with the current account bearer, issuer, session ID and account client secret. Recheck eligibility and atomically rotate the bearer, keeping the session and account IDs. Set the new deadline from the successful rotation time plus the configured lifetime. Exactly one concurrent request can win. An old generation cannot rotate or invalidate the winner by retrying refresh. At expiry require sign-in. No grace period or scheduled renewal on ordinary checks.

Serialize local writes per session and replace the keyring entry atomically. If a rotation result is lost or cannot be saved, quarantine that credential. Never replay refresh. Use the logout-only recovery below, then sign in again. A stale response cannot replace a newer generation or reactivate a locally closed session.

**Eligibility.** Recheck owner status at session use and each new grant, including game rotation, launch, validation, join and server consumption. Require active ownership for the selected profile. Block use on a missing or pending-deletion account. Refuse new grants on status outage without treating the outage as logout. Core's active flag supplies no password-change or web logout event. Such changes alone cannot guarantee immediate RW revocation.

### Select and launch

1. Use `GET /v1/account/profiles`. An empty successful list permits creation with POST followed by reload. A failed read stops. Prefer the explicit active selection, then the last successful active profile for this binding and account, then the active default. Prompt if unresolved. Never silently replace a stale explicit selection. PATCH `/v1/account/profiles/{profile_id}` shares Arena's ownership, naming and default rules. Disabling a profile affects it across providers.
2. For each new family generate an independent random `client_token`, distinct from `account_client_token`. Call `POST /v1/account/exchange` with the account bearer, issuer, profile ID, game version 176 and profile client secret. Verify the returned issuer, profile, build and deadlines. Cache by binding, account, session, profile and build. Switching roles uses a separate family. A running game keeps its profile.
3. Record the stable parent session ID and its expiry at issuance as an immutable family ceiling. For issuance and every player rotation require `now < expires_at < refresh_until <= ceiling`. Clamp the normal refresh deadline to the ceiling and the bearer expiry to at most one timestamp unit before that deadline. If no usable interval remains, refuse issuance. Renew the account while eligible and exchange anew. Account renewal neither extends nor invalidates existing children.
4. Reuse a current player bearer. Only in the interval `[expires_at, refresh_until)` use `POST /v1/auth/refresh` with its matching profile proof. This rotation invalidates the old generation's launches and pending approvals. After the refresh deadline exchange again under a live account. On an uncertain player rotation, revoke by stable `token_id` before replacing the family.
5. Allocate a distinct `launch_id` per process via `POST /v1/auth/launch`. Check the pinned session again before process creation and handoff. Cancel an obsolete or failed launch. Pass only the six fields in [credential input v1](Credential-Input-v1.md). The injector validates before game main and uses the existing session proof. Launch and approval deadlines cannot exceed the current bearer deadline.

For example, an account created on January 1 at 12:00 UTC expires January 16 at 12:00 UTC by default. Refreshing it on January 10 at 12:00 UTC moves the account deadline to January 25 at 12:00 UTC. A family created on January 2 still ends by January 16. A new exchange can use the later ceiling.

### Revocation and races

- `POST /v1/account/revoke` accepts exactly one descendant `launch_id` or `token_id`. Cancel that launch or the whole family and affected pending approvals. Return the same acknowledgement for missing, foreign and previously revoked targets. Never search outside this session for authority.
- `POST /v1/account/logout` uses the account refresh proof. Accept the current bearer or its immediate predecessor **for logout only**, including after a lost refresh response. Require matching issuer, session and client secret. Do not require a positive Core check. Keep bounded revocation records for idempotent retries. Already expired or revoked sessions grant nothing and return the same acknowledgement on repeat logout.
- Serialize logout with account rotation, child issuance and rotation, launch, approval and consumption across replicas. Mark the parent revoked and invalidate all descendant families, launches and unconsumed approvals in one transaction. Each grant checks the whole chain at commit. If logout wins, consumption fails. If consumption wins, the server controls the admitted socket. Future admissions and transfers still require fresh checks.
- Stop local work immediately on logout. Remove usable credentials and retain only a protected, retry-only logout proof until acknowledgement or confirmed expiry. Surface uncertain remote logout. Recheck the original trust binding before retry. Closing the app alone preserves sign-in. Other devices, other sessions on this device and Arena exchanges survive this logout.

## Migration and acceptance

Use shared transactional state for all issuer replicas. Keep legacy Core exchanges parentless. Require a valid parent and fixed ceiling on every standalone family, including after restart. A missing parent can never turn a child into a legacy exchange. Expiry workers remove stale records after enforcement deadlines. Correctness cannot depend on worker timing.

Advertise the capability only when every replica enforces these checks. During rollback stop new issuance, retain logout and enforcement while draining or revoking descendants, then remove support. Never route live children to binaries that ignore parents. Migrate launcher trust explicitly. Remove desktop `core_root`, preconfigured issuer and `public_client_id` from this flow. Do not import old Core credentials or treat legacy game logins as session children. Existing owners retain their profiles. Never silently fall back to a dual-entry login.

| Exercise before activation | Required result |
| --- | --- |
| Trace launcher traffic with Arena absent, a blank root, a changed issuer and a redirect | Stock works independently. With valid trust only RW receives authentication calls. No secret crosses a changed binding. |
| Direct login and each offered factor, WebAuthn-only, wrong proof, double verification, interrupted send | Enforce the offer, issue at most one session, expire the challenge and expose no Core material. |
| Invalid human identity, inactive owner, timeout during revoke or malformed success | Attempt access cleanup whenever available. No RW session on failure or uncertainty. |
| Concurrent account rotations, lost reply, boundary timestamps, January example | One winner, logout recovery, no implicit renewal and no extension of earlier children. |
| Two profiles, two devices and Arena, logout racing exchange and consume | Revoke all and only the selected session's descendants. No post-logout grant. Other sessions retain access. |
| Keyring failure, restart, mixed replicas, rollback and log inspection | No plaintext fallback, orphan bypass, lost revocation or sensitive traces. The agent frame and Cascade protocol remain unchanged. |
