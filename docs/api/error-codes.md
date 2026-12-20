# Error Codes

The following error codes are the stable registry for current Armorial business APIs. New error codes should be added here first, then implemented in the code and OpenAPI specs.

| Code | Meaning |
|---|---|
| `invalid_json_body` | JSON request body cannot be parsed |
| `invalid_request` | General parameter error |
| `botbridge_idempotency_conflict` | A producer reused the same idempotency key with a different message |
| `botbridge_capacity_reached` | Vicar cannot admit more work until its admission limit clears |
| `botbridge_unavailable` | Vicar storage or delivery readiness is unavailable |
| `botbridge_message_not_found` | Message is missing or invisible to the authenticated producer |
| `botbridge_binding_expired` | The QQ binding ticket is no longer available |
| `botbridge_whisper_expired` | The single-use whisper ticket expired or was consumed |
| `botbridge_player_offline` | The target Minecraft player is outside the current online set |
| `delivery_denied` | Vicar provider explicitly denied the delivery |
| `delivery_expired` | The queued message expired before delivery |
| `delivery_rate_limited` | Vicar exhausted permitted retries for a provider rate rejection |
| `delivery_unknown` | Vicar could not confirm the outcome of an attempted delivery |
| `delivery_rejected` | The provider permanently rejected the delivery |
| `distribution_disabled` | This Cupbearer instance has no enabled distribution node |
| `distribution_origin_required` | Distribution version maintenance requires the top-level origin |
| `distribution_version_not_found` | The requested version or version state does not exist on this distribution node |
| `distribution_version_referenced` | A release references this artifact version and prevents scheduling its removal |
| `invalid_email` | Invalid email format or email parameter |
| `invalid_credentials` | Invalid login credentials |
| `invalid_auth_type_or_token` | Legacy invalid combination of `auth_type` and token |
| `invalid_manage_token` | Legacy invalid Manage Token. Defined in this registry only; no current implementation returns it — the Armorial core keeps the constant as part of the legacy Manage Token mechanism but has no code path that emits it, and the Yggdrasil-API force-bind `manage_token` check was retired on 2026-11-05 in favor of service-token scopes |
| `remember_token_required` | Legacy Remember Token missing |
| `invalid_remember_token` | Legacy invalid Remember Token |
| `manage_target_required` | Missing target user identifier for delegated/service operation |
| `user_not_found` | Target user does not exist |
| `target_not_found` | Target account (identified by email/password) does not exist or credentials are invalid |
| `no_mojang_uuid` | Proxy-registered account has no `mojang_uuid` to transfer |
| `user_not_claimable` | Target user is not a proxy-registered account, or its bound `mojang_uuid` does not match |
| `username_too_short` | Username is too short |
| `password_too_short` | Password is too short |
| `username_already_taken` | Username is already taken |
| `email_already_registered` | Email is already registered |
| `invalid_mojang_uuid` | Invalid Mojang UUID format |
| `mojang_uuid_required_for_existing_user` | `mojang_uuid` missing for existing user |
| `mojang_uuid_already_bound` | The account is already bound to a different `mojang_uuid`: returned by `/admin/force-bind` for the target account, and by `/player/microsoft-bind` for the caller's account (unbind first) |
| `mojang_uuid_bound_to_another_account` | `/player/microsoft-bind`: the verified `mojang_uuid` is already bound to a different HA account (operator force-bind territory) |
| `minecraft_verification_failed` | `/player/microsoft-bind`: Minecraft Services rejected the supplied access token (re-verification failed) |
| `minecraft_profile_missing` | Microsoft-login mapping: the account owns a Minecraft license but has no game profile yet (profile endpoint answered 404 while entitlements show ownership) |
| `minecraft_license_not_found` | Microsoft-login mapping: no Minecraft ownership and no game profile (profile endpoint answered 404 without entitlements) |
| `username_already_bound` | Username is already bound and cannot be claimed or taken: returned by the core's `/internal/claim-user` when the username belongs to another user (passed through by `/admin/claim-user`), and by `/internal/proxy-register` when the username collides with an account that is not in an open mbe bind window |
| `captcha_disabled` | Graphical captcha is disabled |
| `captcha_invalid` | Graphical captcha is invalid or expired |
| `verification_code_already_sent` | Verification code sent too frequently |
| `verification_code_expired_or_missing` | Verification code expired or missing |
| `verification_code_invalid` | Incorrect verification code |
| `email_send_failed` | Email sending failed |
| `verification_status_update_failed` | Failed to update verification status |
| `invalid_username` | Username does not meet constraints |
| `invalid_profile_name` | Profile name does not meet constraints |
| `username_conflict` | Username conflict |
| `profile_name_conflict` | Profile name conflict |
| `profile_not_found` | Profile does not exist |
| `profile_deletion_expired` | The Minecraft profile recovery deadline has passed (HTTP 409) |
| `profile_access_denied` | No permission to access or modify profile |
| `profile_already_exists` | A profile has already been created for this account (HRPAuth-Yggdrasil-API) |
| `profile_uuid_conflict` | Requested profile UUID is already used by another local profile or permanently reserved (HRPAuth-Yggdrasil-API) |
| `profile_limit_exceeded` | `/player/profile` (HRPAuth-Yggdrasil-API): the account already carries the maximum number of profiles allowed by `yggdrasil.limits.max_profiles_per_account` (HTTP 403) |
| `totp_secret_required` | TOTP secret missing |
| `totp_not_configured` | TOTP not configured |
| `invalid_passcode` | Incorrect TOTP passcode |
| `webauthn_not_configured` | WebAuthn is not configured for the requested operation |
| `email_2fa_not_configured` | Email 2FA is not configured for the requested operation |
| `invalid_webauthn_flow` | WebAuthn flow_id is invalid, expired, or does not match the expected flow |
| `webauthn_credential_not_found` | Requested WebAuthn credential record does not exist |
| `webauthn_verification_failed` | WebAuthn ceremony verification failed |
| `recovery_key_already_configured` | Recovery key is already configured for the user |
| `recovery_key_not_configured` | Recovery key is not configured for the user |
| `invalid_texture_type` | Invalid texture type |
| `texture_file_required` | Texture file missing |
| `invalid_texture_file` | Invalid texture file format |
| `invalid_texture_model` | Invalid texture model |
| `texture_name_required` | Texture name missing |
| `invalid_texture_size` | Texture file exceeds the configured maximum file size (`max_texture_file_size`). Dimension mismatches are now soft warnings, not errors. |
| `texture_upload_failed` | Texture upload failed |
| `texture_delete_failed` | Texture deletion failed |
| `texture_read_failed` | Texture read failed |
| `texture_fetch_failed` | Failed to fetch texture from upstream (e.g. Mojang Session Server or texture CDN) |
| `profile_query_failed` | Profile texture query failed (HASkinLib). Defined in the HASkinLib constant table; no handler currently returns it |
| `upload_request_too_large` | Upload request is too large |
| `upload_rate_limited` | Upload rate limited |
| `texture_not_found` | Texture file does not exist |
| `preview_not_found` | Preview file does not exist |
| `storage_not_configured` | Storage directory not configured |
| `keygen_disabled` | Key generation endpoint is disabled |
| `keygen_failed` | Key generation failed |
| `oauth_invalid_client` | Invalid OAuth2 client credentials |
| `oauth_invalid_grant` | Invalid, expired, or revoked OAuth2 grant/token |
| `oauth_invalid_scope` | Requested OAuth2 scope is not allowed |
| `oauth_invalid_target` | Armorial resource-bound token request (400): the required HTTPS resource is missing, malformed, not granted to this client, or unsupported by the grant. |
| `oauth_unauthorized_client` | Client is not allowed to use this grant type |
| `oauth_invalid_redirect_uri` | Redirect URI is invalid or not whitelisted |
| `oauth_unsupported_grant_type` | Unsupported OAuth2 grant type |
| `oauth_invalid_code_challenge` | Invalid or missing PKCE code challenge |
| `oauth_insufficient_scope` | Token does not carry the required scope |
| `oauth_access_denied` | Access denied by OAuth2 authorization policy |
| `oauth_client_conflict` | A service-client ID or credential ID is already in use, or legacy registration attempted to recover a managed credential (HTTP 409). |
| `oauth_client_not_found` | The requested ordinary service client or credential does not exist (HTTP 404). |
| `invalid_client_metadata` | Self-service client registration metadata is invalid (Armorial core `POST /oauth/register`; the RFC 7591 §3.2.2 error code): the service name is not presence-registered, a requested scope lies outside the service's `oauth2.service_scope_allowlist` entry (or is a super/`db.*` scope), `client_name` is missing, the body is malformed, or the requested `client_name` collides with a legacy client row carrying the super client secret — such a row is refused, never returned (HTTP 400) |
| `oauth_login_required` | Missing Bearer access token |
| `login_ticket_required` | Missing login ticket |
| `invalid_login_ticket` | Login ticket is invalid or expired |
| `endpoint_deprecated` | Legacy service-client registration has been disabled (HTTP 410) |
| `hook_denied` | A registered webhook hook vetoed the request (Armorial core OAuth2 flow) |
| `hook_failed` | A required webhook hook failed and the fail policy closed the request (Armorial core OAuth2 flow) |
| `database_not_ready` | Database middleware rejected the request before the schema was ready (Armorial core; returned without the unified `error` alias and `meta` fields) |
| `route_not_found` | No registered route matched the request (Armorial core NoRoute handler) |
| `service_not_registered` | Service not registered; send `/services/presence` first |
| `relay_failed` | Relay forwarding to microservice failed |
| `relay_not_found` | Relay rule not found for deletion |
| `sdk_package_conflict` | A SDK package with the same name already exists (HTTP 409) |
| `sdk_package_not_found` | Requested SDK package does not exist (HTTP 404) |
| `sdk_package_invalid` | SDK package archive is malformed or unreadable (HTTP 400) |
| `sdk_package_invalid_manifest` | SDK package `manifest.json` is missing or fails validation (HTTP 422) |
| `sdk_package_invalid_path` | SDK package archive contains an illegal path (traversal / absolute / symlink) (HTTP 400) |
| `sdk_package_too_large` | SDK package exceeds the configured size limit (HTTP 413) |
| `sdk_not_found` | SDK package lookup failed. Defined in the Armorial core and Yggdrasil-API constant tables; no handler currently returns it (the sdk-package endpoints use `sdk_package_not_found`) |
| `migration_in_progress` | Scribe: the user's first authentication has started a migration that is not committed; all other requests remain blocked |
| `migration_not_found` | No migration journal exists for the supplied `migration_id` |
| `migration_conflict` | The same `migration_id` was reused with a different normalized payload, username/email mapping, or ownership claim |
| `migration_invalid_state` | The requested migration transition is not valid from the current state |
| `migration_target_not_empty` | The Armorial target unexpectedly contains a playable profile or assets that prevent an import; fail closed and require operator review |
| `migration_upstream_unavailable` | Scribe cannot determine the authentication winner because an upstream timed out, returned 5xx, or returned a malformed response; target state is unknown and no write is attempted |
| `migration_credential_conflict` | Legacy credentials succeeded but cannot be provisioned on Armorial without overwriting or changing an existing credential; fail closed |
| `migration_profile_conflict` | The legacy selected profile UUID or name conflicts with an existing Armorial profile or Core username; fail closed |
| `migration_asset_conflict` | Legacy and Armorial assets differ, or one side has an asset while the other does not; normalized RGBA comparison is authoritative |
| `migration_commit_failed` | The migration could not be committed and verified; reconcile/rollback must run before retrying |
| `migration_reconcile_failed` | The migration journal could not be reconciled against actual Core/Yggdrasil resources |
| `migration_rollback_failed` | Compensation could not remove all resources owned by an incomplete migration; fail closed and alert |
| `migration_rollback_not_allowed` | Rollback is forbidden because the coordinator reports a committed migration or resource ownership is missing/ambiguous; pre-existing Core users are preserved while eligible local resources may still be rolled back |
| `insufficient_auth_level` | Credential present but below the required auth level |
| `internal_error` | Unclassified internal error |
| `oauth_state_mismatch` | OAuth2 state parameter mismatch (CSRF / replay protection). Defined in the Armorial core and MatchCoreArena registries; no current implementation returns it. |
| `oauth_token_expired` | OAuth2 access token expired. Returned by MatchCoreArena's auth middleware (`401`); in the Armorial core expired tokens surface as `oauth_invalid_grant`. |
| `oauth_refresh_failed` | OAuth2 refresh token is invalid, expired, or revoked. Returned by MatchCoreArena `POST /api/auth/refresh`; in the Armorial core refresh failures surface as `oauth_invalid_grant`. |
| `oauth_revoke_failed` | OAuth2 token revocation request failed. Returned by MatchCoreArena `POST /api/auth/logout`. Defined in the Armorial core registry only; no core endpoint returns it. |
| `oauth_rate_limited` | Too many authentication requests. Used by MatchCoreArena login-ticket and Armorial external authentication flows. |
| `external_provider_unavailable` | External identity provider is disabled, unavailable, or no longer eligible for this flow |
| `external_flow_invalid` | External authentication flow or browser/provider proof is invalid |
| `external_flow_expired` | Valid external authentication flow proof arrived after its deadline |
| `external_assertion_conflict` | External result or requested transition is incompatible with the flow state |
| `external_identity_conflict` | External identity cannot be associated with or used for the selected Core account |
| `external_reauthentication_required` | A recent, independent Armorial site sign-in is required to confirm linking |
| `external_provider_forbidden` | External provider or operator credential has insufficient authorization for this operation |
| `oauth_hrpauth_down` | HRPAuth upstream unavailable during an auth flow or a service-to-service call (MatchCoreArena; since 2026-11-05 also the settlement identity-resolution failure: service credentials unavailable or HRPAuth outage, HTTP 502). The code string was misspelled `oauth_hrpaauth_down` until the spelling fix; no external consumer ever used the old form. |
| `mca_invalid_request` | MatchCoreArena: general parameter error |
| `mca_user_not_found` | MatchCoreArena: user does not exist. Since 2026-11-05 also returned (HTTP 404) when a match-report participant's UUID is unknown to HRPAuth (`GET /services/users/{uuid}` answered 404). |
| `mca_user_not_provisioned` | MatchCoreArena: settlement lazy-provisioning failed — the participant's HRPAuth UID could not get a local `users` row (e.g. the uid is held by a soft-deleted row), so the report aborts and rolls back (HTTP 409). Ordinary missing rows are auto-provisioned inside the settlement transaction since 2026-11-05 (author decision: lazy initialization; uid only from the verified resolution, rating from table defaults) and do not produce this code. |
| `mca_friend_not_found` | MatchCoreArena: friend relationship or friend request does not exist (HTTP 404). The friend endpoints are implemented in MatchCoreArena-Server (`internal/service/friend.go`); the earlier `501 mca_not_implemented` placeholder wording is obsolete. |
| `mca_friend_request_exists` | MatchCoreArena: friend request already exists, or the two users are already friends (HTTP 409). Emitted by the implemented friend endpoints (`internal/service/friend.go`). |
| `mca_team_not_found` | MatchCoreArena: team does not exist or has been dissolved (HTTP 404). Emitted by the implemented team endpoints (`internal/service/team.go`). |
| `mca_team_name_taken` | MatchCoreArena: team name is already in use (HTTP 409). Emitted by the implemented team creation endpoint (`internal/service/team.go`). |
| `mca_not_team_leader` | MatchCoreArena: only the team leader can perform this action (HTTP 403). Emitted by the implemented team endpoints (`internal/service/team.go`). |
| `mca_match_not_found` | MatchCoreArena: match does not exist |
| `mca_queue_already_joined` | MatchCoreArena: the user already has a matchmaking queue entry (HTTP 409); one queue entry per user overall |
| `mca_queue_not_joined` | MatchCoreArena: the user has no matchmaking queue entry to leave (HTTP 404) |
| `mca_not_implemented` | MatchCoreArena: the endpoint exists but the feature is explicitly unimplemented (HTTP 501). Registry reservation only — no code path returns it: the friend and team endpoints it used to stand in for are fully implemented and answer 2xx, refusing with the `mca_*` codes above. Kept for endpoints that land as stubs later. |
| `mca_report_inconsistent` | MatchCoreArena: a match report is self-contradictory and rejected before settlement (HTTP 400) — multiple winning teams, win/draw mixing, duplicate participant UUIDs, `initial_count` < 1 or `alive_count` outside [0, initial_count], negative kills/deaths/survival_time/duration, `perf_tweak` outside [0.95, 1.05], `finished_at` before `started_at`, or a positive `duration_seconds` disagreeing with the timestamp difference by MORE than the configured tolerance (`report.duration_tolerance_seconds`, default ±2s since contract 1.13.0; strict equality before). Validation parity with the ops panel's client-side checks. |
| `mca_game_id_conflict` | MatchCoreArena: a match report reuses a `game_id` that is already recorded with a DIFFERENT payload (HTTP 409). Identical-payload duplicates are not errors — they replay the existing record with HTTP 200 (`game_id` idempotency). |
| `mca_bedwars_room_inactive` | MatchCoreArena: the managed BedWars group is unavailable for settlement in its current room lifecycle state (HTTP 409). |
| `mca_bedwars_profile_required` | MatchCoreArena: a managed BedWars queue join or party-invitation acceptance omitted the caller's compact Minecraft profile UUID (HTTP 400). |
| `mca_bedwars_profile_not_owned` | MatchCoreArena: the supplied Minecraft profile UUID is invalid/unknown or is not an active profile owned by the authenticated Core account (HTTP 403). |
| `mca_bedwars_profile_mismatch` | MatchCoreArena: a BedWars room event or match report referenced a Minecraft profile UUID that is not bound to that group seat (HTTP 409). |
| `mca_bedwars_profile_unavailable` | MatchCoreArena: the Minecraft profile bound to a BedWars group seat was deleted or rebound before rejoin (HTTP 409). |
| `mca_party_already_in_party` | MatchCoreArena: a matchmaking party roster member is already in another queued party, or a user already in a queued party tries to solo-queue (HTTP 409). |
| `mca_party_full` | MatchCoreArena: a matchmaking party roster exceeds the mode's max team size (HTTP 409). |
| `mca_caller_not_in_roster` | MatchCoreArena: a party join (`POST /api/matchmaking/join` with `party_members`) whose roster does not contain the caller's own UUID (HTTP 400). Consent rule since contract 1.11.0. |
| `mca_consent_missing` | MatchCoreArena: a party join lists a member who has no accepted, unexpired, unconsumed invitation from the caller for this match_type (HTTP 409). Default deny since contract 1.11.0. |
| `mca_invite_not_found` | MatchCoreArena: the referenced party invitation does not exist (HTTP 404). |
| `mca_invite_exists` | MatchCoreArena: a pending invitation from the same inviter to the same invitee for the same match_type already exists (HTTP 409). |
| `mca_invite_expired` | MatchCoreArena: the party invitation expired before it was accepted/rejected or before the party join consumed it (HTTP 409). Expiry is evaluated lazily. |
| `mca_invite_resolved` | MatchCoreArena: the party invitation was already accepted or rejected; the state transition is terminal (HTTP 409). |
| `mca_not_invitee` | MatchCoreArena: only the invited player may accept/reject a party invitation (HTTP 403). |
| `mca_ranking_not_found` | MatchCoreArena: the user has no ranking entry for the requested type/season (`GET /api/rankings/me`, HTTP 404). |
| `mca_season_exists` | MatchCoreArena: a manual season rollover (`POST /api/seasons/roll`, contract 1.12.0) targeted a season that already exists (target <= current). Safe retry semantics: re-sending a succeeded rollover answers this instead of advancing again (HTTP 409). |
| `cascade_room_conflict` | Cascade management API: a room code is claimed by more than one backend and cannot be routed |
| `cascade_backend_unavailable` | Cascade management API: the owning backend is unhealthy or unreachable, so the request cannot be forwarded |
| `cascade_invalid_internal_key` | Cascade management API: the `X-Internal-Key` header is missing or does not match the key issued by Armorial Core |
| `cascade_database_not_configured` | Cascade management API: the endpoint needs the player-binding database, which is not available |
| `cascade_binding_not_found` | Cascade management API: no player binding exists for the given game UUID, or (on the claim path) no unclaimed binding exists (HTTP 404) |
| `cascade_competition_denied` | Cascade management API `/api/competition/*` (contract 1.4.0, planned): the bearer token is missing, unknown, or its principal lacks the scope (`create`/`control`/`renew`) required by the endpoint; callers are unconfigured-by-default (HTTP 401/403) |
| `cascade_competition_not_found` | Cascade management API `/api/competition/*` (contract 1.4.0, planned): the reservation id is unknown or the room was already reclaimed (HTTP 404) |
| `cascade_competition_invalid_participants` | Cascade management API `POST /api/competition/rooms` (contract 1.4.0, planned): the frozen roster is structurally invalid for the fixture (empty, duplicate participantRef, bad team/seat values) (HTTP 400) |
| `cascade_competition_invalid_operation` | Cascade management API `POST /api/competition/rooms/{id}/operations` (contract 1.4.0, planned): the operation type is unknown or its typed args failed host validation before consultation (HTTP 400) |
| `cascade_competition_operation_id_conflict` | Cascade management API `/api/competition/*` (contract 1.4.0, planned): an idempotency key (creation `requestId` or operation `operationId`) was reused with a different body; a byte-identical retry instead returns the existing result (HTTP 409) |
| `cascade_competition_capacity_unavailable` | Cascade management API `POST /api/competition/rooms` (contract 1.4.0, planned): no Avalon manager slot capacity is available for an on-demand room; the reservation is refused without queueing the caller into a retry storm (HTTP 503) |
| `cascade_competition_generation_mismatch` | Cascade management API operations (contract 1.4.0, planned): the request binds a room generation other than the reservation's current one — e.g. the room was reclaimed and reissued; never retried against the newer room implicitly (HTTP 409) |
| `cascade_competition_revision_stale` | Cascade management API operations (contract 1.4.0, planned): `expectedRevision` is below the current room revision; the proposal must be rebuilt from a fresh read (HTTP 409) |
| `cascade_competition_grant_revoked` | Cascade management API operations/renew (contract 1.4.0, planned): the bound `grantVersion` was rotated or revoked, so the caller's host grant no longer authorizes this operation (HTTP 409) |
| `invalid_operation_request` | Cupbearer-WebUI first-run operation: the operation request body is invalid — malformed JSON, an unknown `kind`/`mode`/`status`, a missing operation ID, or a malformed receipt body (HTTP 400) |
| `operation_not_found` | Cupbearer-WebUI first-run operation: no operation record exists for the given ID (HTTP 404) |
| `receipt_not_found` | Cupbearer-WebUI first-run operation: the operation exists but has no branch-specific completion receipt yet (HTTP 404). A preview, a dry run, an unrelated historical deployment or a single successful file registration in a larger restore never produces one. |
| `invalid_receipt` | Cupbearer-WebUI first-run operation: the completion receipt is rejected — the homepage is missing, is not an absolute http/https URL, or is the panel's own login address (HTTP 400) |
| `operation_store_failed` | Cupbearer-WebUI first-run operation: the operation store could not be read or written (HTTP 500) |
| `invalid_settings_request` | Cupbearer-WebUI shared settings form: the preview/apply/selection request body is invalid or the input cannot be resolved (HTTP 400) |
| `stale_preview` | Cupbearer-WebUI shared settings form: the submitted `preview_revision` no longer matches the recomputed plan — the source configuration or the input changed, so the preview is invalidated and nothing was written (HTTP 409) |
| `settings_blocked` | Cupbearer-WebUI shared settings form: the plan still carries blockers, so nothing was applied (HTTP 409). The blocker list is in `data.blockers`. |
| `settings_failed` | Cupbearer-WebUI shared settings form: the request could not be processed (HTTP 500) |
| `complete_draft_conflict` | Cupbearer-WebUI adoption gaps: a complete-the-deployment draft was requested for an operation that is not an adopt branch, or has no server-recorded gaps (HTTP 409) |
| `invalid_verification_request` | Cupbearer-WebUI static-site handoff: the homepage-verification request is invalid, or the receipt has no homepage and none was supplied (HTTP 400) |
| `homepage_fetch_failed` | Cupbearer-WebUI static-site handoff: the public homepage probe could not be completed — recorded as a pending verification outcome, not a transport error (HTTP 200 with `homepage_verified=false`) |
| `invalid_ledger_request` | Cupbearer-WebUI execution ledger: the checkpoint/rollback request body is invalid (missing name/resource/action, unknown status or kind), the retry step is absent (HTTP 400/404), or the step is not in a failed state so it is not retryable (HTTP 409) |
| `invalid_container_request` | Cupbearer-WebUI container review: the environment/plan request body is malformed JSON (HTTP 400). A missing Docker/Compose runtime is not an error — it is reported as failed prerequisites in a 200 plan |
| `invalid_import_request` | Cupbearer-WebUI import inspector: the inspect request body is invalid, or the upload is not a multipart request with a `file` field, or the staged upload is empty (HTTP 400) |
| `import_source_rejected` | Cupbearer-WebUI import inspector: the import source was refused — outside the configured import roots, archive traversal, absolute or escaping entries, oversized expansion, too many entries, a mismatched checksum, a missing developer manifest, or duplicate resolved projects (HTTP 400). The reasons are listed in `data.errors`. |
| `import_root_not_configured` | Cupbearer-WebUI import inspector: a server-side import source was requested but `server.import_roots` is not configured (HTTP 403) |
| `import_upload_too_large` | Cupbearer-WebUI import inspector: the uploaded file exceeds `server.import_max_bytes` (HTTP 413) |
| `import_upload_empty` | Cupbearer-WebUI import inspector: the uploaded file is empty (HTTP 400) |
| `import_upload_failed` | Cupbearer-WebUI import inspector: the upload could not be written to the private staging directory (HTTP 400) |
| `invalid_bootstrap_request` | Cupbearer-WebUI bootstrap wizard: the request body could not be read, or the submitted inputs are not valid JSON (HTTP 400) |
| `invalid_mirror_request` | Cupbearer-WebUI mirror area: a mirror-zone request was refused locally before any upstream call, because the JSON body was unreadable or a node identifier contains characters that must not reach a path segment (HTTP 400). Params: `reason` (`malformed_json` | `invalid_node_id`), `field` |
| `cupbearer_unreachable` | Cupbearer-WebUI orchestration proxy: the upstream HA-Cupbearer service is unreachable (transport failure, HTTP 502) |
| `deploy_token_missing` | Cupbearer-WebUI orchestration proxy: `cupbearer.token` is not configured on this instance, so the mutation was refused (HTTP 503) |
| `distribution_credential_missing` | Cupbearer-WebUI origin-site maintenance (contract 1.2.0): the panel holds no origin distribution admin credential, so the artifact action is refused before any upstream call is attempted and the area names where to configure it (HTTP 503). The credential is held server-side as of this version, so this state is never reported as a wrong-password failure. Params: `source` (the store consulted) |
| `unsupported_deploy_target` | Cupbearer-WebUI orchestration proxy: the capability gate rejected the requested action or target version against the Cupbearer manifest (HTTP 409). Per-project reasons are listed in `data.rejections` |
| `setup_state_failed` | Cupbearer-WebUI setup status: the first-run state could not be read or saved (HTTP 500) |
| `validate_*` (prefix group) | HA-Cupbearer manifest aggregate-validation findings (contract 1.16.0 i18n companions: `manifest.Report.error_messages` / `warning_messages`, bridged into the discovery report's `warning_messages` and candidate blocker `params.detail_codes`). Coverage: schema, duplicate project, dependency, port conflict, grail/image, volume, hook and smoke checks. Authoritative code list: HA-Cupbearer `internal/manifest/validate.go` |
| `preflight_*` (prefix group) | HA-Cupbearer deploy/rollback preflight findings, delivered as `detail_code` / `detail_params` on each preflight `CheckResult`. Coverage: install root, version dir, `current` symlink, workdir, env file, Tinyvisor reachability/key, port occupancy, disk space, dependencies, hooks, artifact. Authoritative code list: HA-Cupbearer `internal/orchestrator/preflight.go` |
| `run_*` (prefix group) | HA-Cupbearer orchestration run texts: `ProjectResult` / `StepRecord` / status-view `detail_code`, run `note_messages` (manifest duplicate handling, plugin registration, container-trigger infra/template notes). Authoritative code lists: HA-Cupbearer `internal/orchestrator/orchestrator.go`, `container_trigger.go`, `self.go` |
| `container_*` (prefix group) | HA-Cupbearer container-path run outcomes and refusals reported through the same step/project companions (cascade refused for a missing image, rollback skipped/target image missing). Authoritative code list: HA-Cupbearer `internal/orchestrator/container.go` |
| `docker_*` (prefix group) | Registry pull attribution surfaced via orchestration run step companions: `docker_pull_unauthorized`, `docker_pull_forbidden`, `docker_pull_not_found`, `docker_pull_rate_limited`, `docker_pull_failed` (params: `ref`, `cause`). Authoritative code list: HA-Cupbearer `internal/docker` |
| `discovery_*` (prefix group) | HA-Cupbearer deployment-directory discovery and confirmed import: root/source warnings (`discovery_warn_*`), candidate blockers (`discovery_blocker_*`), settings preview errors (`discovery_settings_*`), field validation (`discovery_validate_*` — import 400 `data.code` / `data.params`), import skips (`discovery_import_skip_*`). Authoritative code lists: HA-Cupbearer `internal/discovery` |
| `dist_*` (prefix group) | HA-Cupbearer distribution API message attribution (contract 1.16.0): operator envelopes gain top-level `message_code` / `message_params`, node-facing envelopes (which had no code field) gain top-level `code` / `params`. Coverage: catalog listing, publish/version/resource/blob/keyring/node/sync failures (`dist_artifacts_listed`, `dist_version_conflict`, `dist_resource_digest_malformed`, …). Authoritative code lists: HA-Cupbearer `internal/distribution/server` |
| `panel_project_invalid_request` | HA-Cupbearer panel lifecycle request is missing a project or has an invalid action (HTTP 400) |
| `panel_project_operation_failed` | HA-Cupbearer panel lifecycle request was blocked or the local panel operation failed (HTTP 400) |
| `panel_project_busy` | HA-Cupbearer cannot change a panel project during an active deployment run (HTTP 409) |
| `panel_*` (prefix group) | HA-Cupbearer Cupbearer-WebUI supervision detail codes (`GET /api/v1/deploy/webui` envelope `message_code` / `message_params`, `data.detail_message`): disabled, reused, managed, restart, binary-missing, ports-occupied, spawn/config failures. Authoritative code list: HA-Cupbearer `internal/webuimanager/manager.go` |
| `bootstrap_*` (prefix group) | HA-Cupbearer first-run bootstrap layer (contract 1.16.0): envelope outcome/refusal `code` + `params` on every `/api/v1/deploy/bootstrap/*` response (`bootstrap_status_ok`, `bootstrap_payload_invalid`, `bootstrap_inputs_invalid`, `bootstrap_run_in_progress`, `bootstrap_run_not_found`, `bootstrap_infra_ready`, `bootstrap_webui_not_wired`, …) plus structured texts (`bootstrap_validate_*` field errors, `bootstrap_plan_*` / `bootstrap_step_*` plan and run records, `bootstrap_infra_*` instance details, `bootstrap_hint_*` credential-hint provenance/detail). Authoritative code lists: HA-Cupbearer `internal/bootstrap` and `internal/server/handlers_bootstrap.go` |
| `rollback_not_available` | HA-Cupbearer `POST /api/v1/deploy/rollback` 400 refusal (contract 1.16.0 companion `code` / `params`): the rollback target cannot be pinned — no recorded image digest for the target, the target image was cleaned from the machine, or there is no previous version. Params: `project`, plus `target` when one was requested. Other rollback refusals keep the legacy uncoded shape. Classification: HA-Cupbearer `internal/server/handlers_deploy.go` |
| `release_channel_invalid` | HA-Cupbearer `POST /api/v1/deploy/release-channel` 400 (contract 1.16.0 companion `code` / `params`): the submitted `channel` is outside `default` / `release` / `candidate` / `ci`. Params: the rejected `channel` and the `available` list. Persistence failures stay uncoded. Classification: HA-Cupbearer `internal/server/handlers_deploy.go` |
| `container_stack_docker_unavailable` | HA-Cupbearer `POST /api/v1/deploy/container/trigger` 400 (contract 1.16.0 companion `code` / `params`): the docker daemon is unreachable or not permitted; `params.reason` carries the original cause text. Classification: HA-Cupbearer `internal/server/handlers_deploy.go` |
| `container_stack_no_enabled_projects` | HA-Cupbearer `POST /api/v1/deploy/container/trigger` 400 (contract 1.16.0 companion `code`): no container-path project declares a published image reference, so there is nothing to trigger. No params. Classification: HA-Cupbearer `internal/server/handlers_deploy.go` |
| `run_batch_too_large` | HA-Cupbearer `POST /api/v1/deploy/run` / `POST /api/v1/deploy/rollback` 400 (contract 1.19.0): the requested scope covers more deployment units than the configured batch limit, now `orchestration.limits.max_batch` (default 500) instead of a compile-time bound; the effective value is reported by `GET /api/v1/deploy/manifests` as `data.limits.max_batch` and by the status report. Refused before any preflight side effect. Params: `projects` (requested count), `max_batch`. Classification: HA-Cupbearer `internal/server/handlers_deploy.go`, which maps the structured `orchestrator.ErrBatchTooLarge` onto the 400 envelope; live since contract 1.21.0 |
| `layout_migration_required` | HA-Cupbearer bare-metal layout freeze (contract 1.19.0 rule, code and migration surface registered in 1.21.0; behaviour authority `docs/api/cupbearer-bare-metal-runtime-draft.md` §5): a `runtime_dir.layout` of `legacy_releases_current` freezes **regular updates** of that deployment unit until one explicit migration verifies, so `POST /api/v1/deploy/run` (and its `dry_run` twin) refuses before any side effect, preflight reports it as a blocker (`detail_code`), and `POST /api/v1/deploy/migrate` refuses a unit that cannot be migrated. The unit stays fully inspectable and its data and configuration are untouched; rollback is a recovery action and is deliberately **not** frozen, so the legacy soft-link rollback keeps working. The key is also the 409 envelope `code` of a refused migration, whose `data.plan` carries the blockers. Params: `project`, `layout`, `path` (the runtime directory inspected). Authoritative list: HA-Cupbearer `internal/orchestrator/migrate.go` (`CodeLayoutMigrationRequired`) |
| `layout_*` (prefix group) | HA-Cupbearer bare-metal runtime-directory layout gate (contract 1.21.0): reserved prefix for further layout refusals; the only member registered so far is `layout_migration_required`, and the group is declared here because the manifest, delivery, status and preflight views carry the layout verdict as data, not as an error |
| `snapshot_*` (prefix group) | HA-Cupbearer deployment snapshot catalogue (contract 1.19.0; routes live in contract 1.21.0, behaviour authority `docs/api/cupbearer-bare-metal-runtime-draft.md` §9). A snapshot is addressed by its ID in the path **plus** the required `project` query parameter — the deployment unit it belongs to, because an ID never addresses a payload on its own. Two uses: the `unavailable_reason_code` / `action_blocked_reason_code` companions on a snapshot record (and `required_for_code` on each `protected_by` entry), and the envelope `code` / `params` of the 404 / 409 bodies of `GET /api/v1/deploy/snapshots/{snapshot}`, `.../download` and `DELETE /api/v1/deploy/snapshots/{snapshot}`. Coverage: `snapshot_not_found`, `snapshot_payload_unavailable`, `snapshot_in_use`, `snapshot_download_unsupported`, `snapshot_backend_unavailable`, plus `snapshot_capture_failed` / `snapshot_verify_failed` recorded on the run step. Authoritative list: HA-Cupbearer `internal/orchestrator/snapshot.go` (sentinels and reason codes) with `internal/server/handlers_snapshots.go` (status and parameter mapping); a residual catalogue-store failure is a 503 carrying `snapshot_backend_unavailable`, never an uncoded 500 |
| `snapshot_not_found` | HA-Cupbearer snapshot catalogue 404 (contract 1.19.0): the ID addresses no snapshot Cupbearer recorded. A payload that expired, was deleted or went missing is **not** 404 — its record stays addressable with `availability` and `unavailable_reason`. Params: `project`, `snapshot` |
| `snapshot_payload_unavailable` | HA-Cupbearer `GET /api/v1/deploy/snapshots/{snapshot}/download` 409 (contract 1.19.0): the record exists but its payload cannot be streamed because retention expired it, an operator deleted it, or it was removed outside Cupbearer and reconciliation found it gone. Params: `project`, `snapshot`, `availability`, `backend` (the reason is in `message`, the full record in `data`) |
| `snapshot_in_use` | HA-Cupbearer `DELETE /api/v1/deploy/snapshots/{snapshot}` 409 (contract 1.19.0): the payload is pinned right now — a failed run still needs recovery, a pending merge job depends on it, or a deployment / rollback / download is in flight. Params: `project`, `snapshot` (the pinning consumers are structured in `data.protected_by`) |
| `snapshot_download_unsupported` | HA-Cupbearer snapshot download 409 (contract 1.19.0): the target's storage backend cannot produce a self-contained archive for this snapshot (no snapshot object to stream and no readable source path): emitted on the download route by `Orchestrator.OpenSnapshotArchive`, and recorded as a snapshot's `unavailable_reason_code` / `action_blocked_reason_code`. Params: `project`, `snapshot`, `availability`, `backend` |
| `snapshot_backend_unavailable` | HA-Cupbearer snapshot catalogue 503 (contract 1.19.0): the metadata store that keeps the catalogue is unreachable, so list, inspect, download and delete cannot answer. Params: `reason` |
| `snapshot_project_required` | HA-Cupbearer snapshot catalogue 400 (contract 1.21.0): the request addressed `GET/DELETE /api/v1/deploy/snapshots/{snapshot}` or `.../download` without the required `project` query parameter naming the deployment unit the snapshot belongs to. Params: `snapshot` |
| `snapshot_filter_invalid` | HA-Cupbearer `GET /api/v1/deploy/snapshots` 400 (contract 1.21.0): a list filter is outside the registered vocabulary — `kind`, `result` or `availability` does not match its contract enum, or `limit` is not a positive integer. Params: `filter`, `value` |
| `snapshot_cursor_invalid` | HA-Cupbearer `GET /api/v1/deploy/snapshots` 400 (contract 1.21.0): the opaque `cursor` is malformed — a page token is opaque, so a bad one is a client error and never an empty page pretending to be the end of the list. Params: `cursor` |
| `merge_*` (prefix group) | HA-Cupbearer deferred state-merge jobs (contract 1.19.0; behaviour authority `docs/api/cupbearer-bare-metal-runtime-draft.md` §10). Reported as companion codes rather than HTTP refusals: `MergeJob.recovery_state_code` for a blocked or recovering job, `MergeJob.progress.last_outcome_code` for a failed attempt, and the merge-outcome text of a project result whose maintenance window closed. Coverage: `merge_blocked_predecessor` (a due job waits because an earlier accepted state it depends on is still unmerged — deliberately distinct from a failed merge), `merge_failed` (this job's own attempt failed and stays retryable), `merge_baseline_drift` (the formal baseline no longer matches the recorded parent, so the merge is held), `merge_state_unavailable` (the accepted state identity, or the snapshot the job requires, is missing from durable storage), `merge_writer_gate_unavailable`, `merge_journal_recovered` (an interrupted merge was finished from the journal and the observed state). Authoritative list: HA-Cupbearer `internal/orchestrator/merge.go` (`CodeMerge*` constants; live, and the six above are the whole merge vocabulary) |
| `retention_*` (prefix group) | HA-Cupbearer snapshot retention (contract 1.19.0; behaviour authority `docs/api/cupbearer-bare-metal-runtime-draft.md` §10). Coverage: `RetentionUsage.capacity_pressure.reason_code`, the eviction reason text companion of an expired record (`RetentionEvictionReason` itself is the enum `boot` / `age` / `count` / `space` / `manual`, not a code), and the refusals `retention_capacity_exceeded` (HTTP 507 — pinned data prevents reserving storage, so an operation that would need it is refused rather than evicting state a merge or recovery requires), `retention_pinned_required` (HTTP 409 — the requested action would evict a snapshot a pending merge or a failed run depends on) and `retention_policy_invalid` (HTTP 400 — a configured cap is unusable). Params: `project`, `scope` (`operator` / `project`), `bytes` where a cap applies |
| `backend_*` (prefix group) | HA-Cupbearer storage backend probes for bare-metal deployment targets (contract 1.19.0; behaviour authority `docs/api/cupbearer-bare-metal-runtime-draft.md` §11). Surfaced as preflight blockers (`PreflightCheckResult.detail_code`), as `StorageBackendCapabilities.mount_probe.detail_code` / `blocker.reason_code`, and as the matching run refusals. Coverage: `backend_capability_unsupported` (the declared scope needs a capability this backend cannot offer), `backend_mount_denied` (a mount-capable backend is unusable in Cupbearer's actual execution context or privilege), `backend_same_volume_required` (staging and destination are on different filesystems, so no atomic-rename publish), `backend_storage_exhausted` (HTTP 507 — no capacity to reserve), `backend_probe_failed` (HTTP 503 — the probe could not run), `backend_readback_mismatch` (the sealed candidate does not read back identically), `backend_metadata_unsupported` (symlink, ownership or xattr semantics would be lost). Authoritative list: HA-Cupbearer `internal/orchestrator/backend.go` (`Backend*` constants, probed by `backend_probe.go`; live) |
| `mirror_*` (prefix group) | HA-Cupbearer mirror administration surface (contract 1.20.0, routes landed in 1.22.0; the authoritative source for this code list is Cupbearer `internal/distribution/mirror/codes.go`, behaviour authority `docs/api/cupbearer-mirror-and-orchestration.md` §4): the refusal `code` / `params` of `POST /api/v1/distribution/sync/runs`, `GET /api/v1/distribution/mirror/policy`, `POST .../policy/preview`, `POST .../policy/apply` and `GET /api/v1/distribution/nodes/{node}`, plus the reason companions of a policy view (`MirrorPolicyView.notes`, `MirrorPolicyPreview.reason_code`). Coverage: `mirror_not_configured`, `mirror_managed_externally`, `mirror_policy_invalid`, `mirror_policy_preview_stale`, `mirror_policy_digest_mismatch`, `mirror_resync_required`, `mirror_registration_unsupported`, `mirror_downstream_node_not_found`. Authoritative list: the `Code*` constants in HA-Cupbearer `internal/distribution/mirror/codes.go` |
| `mirror_not_configured` | HA-Cupbearer mirror administration 404 (`GET .../mirror/policy`) / 409 (`POST .../sync/runs`) (contract 1.20.0): this node has no upstream configured, so it is an origin (or a standalone listener) and there is no mirror policy to read and nothing to sync. The administration area shows "no mirror configured on this node" instead of an empty table. Params: `role` |
| `mirror_managed_externally` | HA-Cupbearer `.../policy/preview` / `.../policy/apply` 409 (contract 1.20.0): the node's distribution configuration is written by something other than this service, so the effective policy is read-only here and no partial write is attempted. Params: `source` (the configuration owner, as reported by `MirrorPolicyView.config_source`), `field` when one field is at fault |
| `mirror_policy_invalid` | HA-Cupbearer `.../policy/preview` / `.../policy/apply` 400 (contract 1.20.0): a proposed value cannot be installed — an interval below the floor the parent publishes, a channel outside `release` / `candidate` / `ci`, a negative budget, or a field this node does not manage internally. Nothing is written. Params: `field`, `reason` |
| `mirror_policy_preview_stale` | HA-Cupbearer `.../policy/apply` 409 (contract 1.20.0): the effective policy moved after the preview was computed, so the digest the operator confirmed no longer describes the change being applied; re-preview and apply again. Params: `expected`, `actual` |
| `mirror_policy_digest_mismatch` | HA-Cupbearer `.../policy/apply` 409 (contract 1.20.0): `preview_digest` matches no preview this node issued for the current policy — apply only accepts a change that was actually shown. Params: `preview_digest` |
| `mirror_resync_required` | HA-Cupbearer `.../policy/apply` 409 and `MirrorPolicyPreview.requires.resync` (contract 1.20.0): the subscription change cannot be satisfied incrementally and needs the existing fresh-store workflow; reported before anything is written and never performed implicitly. Params: `projects`, `bytes` |
| `mirror_registration_unsupported` | HA-Cupbearer `GET /api/v1/distribution/nodes/{node}` 409 (contract 1.20.0), and the state behind the `/setup/downstream` 404: this node does not accept downstream registrations at all, so inspecting or registering a child is refused with a reason instead of returning an empty registry that hides why. Params: `role` |
| `mirror_downstream_node_not_found` | HA-Cupbearer `GET /api/v1/distribution/nodes/{node}` 404 (contract 1.20.0): no such registration on this node (already revoked, or registered at another tier). Params: `node` |
| `sync_run_*` (prefix group) | HA-Cupbearer mirror sync run outcome detail (contract 1.20.0, routes landed in 1.22.0; the authoritative source for this code list is Cupbearer `internal/distribution/mirror/codes.go`, behaviour authority `docs/api/cupbearer-mirror-and-orchestration.md` §4): the specific reason inside a run's coarse `SyncRunOutcomeClass`, carried on `SyncRun.detail_code`, `SyncRunFailure.detail_code` and `MirrorPolicyView.upstream.last_error_code`. Coverage follows the four actionable axes: `sync_run_auth_rejected` (auth), `sync_run_keyring_untrusted`, `sync_run_manifest_signature_invalid`, `sync_run_digest_mismatch`, `sync_run_sequence_regressed` (verification), `sync_run_upstream_unreachable`, `sync_run_transfer_interrupted` (connectivity), `sync_run_stage_capacity_exceeded`, `sync_run_publish_failed` (storage), plus `sync_run_partial` and `sync_run_already_active` for run-level states. Authoritative list: the `SyncRun*` constants in HA-Cupbearer `internal/distribution/mirror/codes.go` (the same file as the `mirror_*` group, not a `sync` package) |
| `catalog_*` (prefix group) | HA-Cupbearer public catalogue site (contract 1.20.0, pages landed in 1.22.0; the codes are literals emitted in Cupbearer `internal/distribution/website/router.go`, not entries in `internal/distribution/mirror/codes.go`; `catalog_index_unavailable` is additionally reused verbatim as an ops-side 503 refusal in `internal/distribution/server/syncruns.go` and `internal/distribution/server/nodedetail.go`, behaviour authority `docs/api/cupbearer-mirror-and-orchestration.md` §3): the pages are document endpoints (standard HTTP status, no response envelope), so the code travels as an `X-Error-Code` response header beside the human-readable page, and the same value is what the administration surfaces report for that state. Coverage: `catalog_website_not_exposed`, `catalog_project_not_found`, `catalog_release_not_found`, `catalog_index_unavailable`. Authoritative list: the `catalog_*` literals in HA-Cupbearer `internal/distribution/website/router.go` |
| `catalog_website_not_exposed` | HA-Cupbearer catalogue page 404 (contract 1.20.0): website exposure is off on this node. Distinct from a private distribution listener — enabling the site never by itself makes anonymous artifact reads work, and a page on a node that cannot serve downloads says so rather than linking to a 401. Params: `exposure` |
| `catalog_project_not_found` | HA-Cupbearer `/projects/{project}` (and a release page's parent) 404 (contract 1.20.0): the project is not published in this node's effective distribution scope, or is hidden by limited-mode filtering. The page does not distinguish the two, because doing so would disclose the filtered set. Params: `project` |
| `catalog_release_not_found` | HA-Cupbearer `/releases/{project}/{version}` 404 (contract 1.20.0): no such published version here — unknown upstream, withdrawn past its grace display, or outside this node's subscription. A yanked or deprecated version is **not** 404: it keeps its page and states that condition on it. Params: `project`, `version` |
| `catalog_index_unavailable` | HA-Cupbearer catalogue page 503 (contract 1.20.0): the catalogue index cannot be read (store unavailable or still rebuilding), so pages render their "catalogue unavailable" state — an empty catalogue and an unreadable one must never look the same to a visitor. Params: `reason` |
| `site_*` (prefix group) | HA-Cupbearer static website delivery (contract 1.23.0, planned; behaviour authority `docs/api/cupbearer-static-sites.md`): the refusal `code` / `params` of `/api/v1/deploy/sites*` plus plan/execution companion codes. Authoritative lists will be Cupbearer `internal/siteops` and the guard plugin error table; unproved provider capabilities stay disabled. Coverage: the `site_*` rows below |
| `site_not_found` | HA-Cupbearer site surface 404 (contract 1.23.0): no such site ID in inventory or ownership records. Params: `site` |
| `site_binding_missing` | HA-Cupbearer site surface 400/409 (contract 1.23.0): the environment carries no binding for the site, or the effective (possibly imported) target manifest is stale and missing it; site management blocks until refreshed. Params: `site`, `source` |
| `site_capability_unsupported` | HA-Cupbearer site surface 409 (contract 1.23.0): the installed plugin/panel build lacks a proven capability for a required action; capability discovery gates every operation. Params: `site`, `capability`, `provider` |
| `site_ownership_conflict` | HA-Cupbearer site surface 409 (contract 1.23.0): ownership record mismatch, panel ID reuse, overlapping root, shared writer or unprovable attribution; approval cannot override. Params: `site`, `reason` |
| `site_domain_conflict` | HA-Cupbearer site surface 409 (contract 1.23.0): a requested name is bound by another site (including stopped/foreign entries) or violates the target's label-boundary policy. Params: `site`, `domain`, `holder` |
| `site_policy_denied` | HA-Cupbearer site surface 403 (contract 1.23.0): action, name, root, issuer, channel or certificate binding outside the target allowlists; unmatched actions stay read-only. Params: `site`, `action`, `rule` |
| `site_approval_required` | HA-Cupbearer site surface 409 (contract 1.23.0): adoption or retirement waits for operator approval (`operatorToken`); a deploy token, CI flag or publisher claim cannot satisfy it. Params: `site`, `plan_digest` |
| `site_plan_stale` | HA-Cupbearer site surface 409 (contract 1.23.0): relevant drift since preview (panel state, ownership, release, certificate or capabilities); re-preview and re-approve. Params: `site`, `expected`, `actual` |
| `site_archive_unsafe` | HA-Cupbearer site surface 400 (contract 1.23.0): the archive violates staging rules (limits, escapes, links, special files, control files, executable handlers, duplicate paths). Params: `site`, `reason`, `entry` |
| `site_tls_invalid` | HA-Cupbearer site surface 400 (contract 1.23.0): malformed/incomplete chain, mismatched key, invalid dates, missing SAN coverage, untrusted issuer under target policy or encrypted key. Params: `site`, `reason` |
| `site_verify_failed` | HA-Cupbearer site verification outcome companion (contract 1.23.0): probe/byte/redirect mismatch — a default-vhost 200 fails; recorded on execution steps and `DeploySiteVerifyResult`, not necessarily an HTTP refusal. Params: `site`, `host`, `path` |
| `site_recovery_failed` | HA-Cupbearer site rollback companion (contract 1.23.0): rollback could not restore and verify the prior state; the actual serving state is reported and further automatic mutation is blocked. Params: `site`, `step` |
| `site_removal_unsafe` | HA-Cupbearer site surface 409 (contract 1.23.0): retirement blocked — remaining dependents, shared resources, uncertain affected set or unrestorable backup. Params: `site`, `reason` |
| `site_producer_conflict` | HA-Cupbearer site surface 409 (contract 1.23.0): producer binding mismatch, output relocation that would orphan a bound site, or producer retirement with a bound site; requires explicit migration or retirement first. Params: `site`, `producer` |
| `site_busy` | HA-Cupbearer site surface 409 (contract 1.23.0): a serialized site/domain/root or panel-wide configuration/certificate/reload operation is in progress. Params: `site` |
| `operator_token_missing` | Cupbearer-WebUI orchestration proxy: `cupbearer.operator_token` is not configured, so an operator-approval forwarding is refused (HTTP 503) |
| `dist_delivery_schema_unsupported` | Grail origin `POST /v1/deliveries` 400 (contract 0.6.0): `schema_version` outside the supported set (absent/1 legacy, 2 website variant). Params: `schema_version` |
| `dist_delivery_sites_invalid` | Grail origin `POST /v1/deliveries` 400 (contract 0.6.0): malformed `sites[]` (shared-namespace duplicate IDs, grail site without artifact, producer site with artifact or unknown `producer_service_id`, missing/ambiguous env binding, dependency cycle, enum violations). Params: `site`, `reason` |
| `dist_delivery_intent_mismatch` | Grail publisher CLI failure (contract 0.6.0): the returned signed payload does not contain the complete submitted intent (sites dropped or `schema_version` downgraded — e.g. a legacy origin discarding unknown fields); the whole plan blocks before any member mutates. Params: `delivery_id`, `missing` |

| `rw_login_restart` | Withdrawn standalone RW sign-in (410). The challenge is unknown, expired, consumed or invalidated. Historical only; the standalone login flow is withdrawn as of Gyllir contract 0.6.0. |
| `rw_factor_unsupported` | Withdrawn standalone RW sign-in (403). After successful password verification, none of the required methods can be completed by this provider. Historical only. |
| `rw_login_rate_limited` | Withdrawn standalone RW sign-in (429). An attempt or email resend limit applies. Historical only. |
| `rw_request_invalid` | Gyllir, Arena RW or Cascade RW (400): invalid, oversized or unsupported request body. |
| `rw_selection_invalid` | Gyllir or Arena RW (409): stale listing, expired snapshot, changed endpoint, disabled lobby, unknown/foreign/retired invitation code or unauthorized transfer. Refresh before a new attempt. |
| `rw_profile_limit` | Gyllir (409): the account has reached the profile allocation limit. |
| `rw_profile_rename_required` | Gyllir (409): the selected profile name would be rewritten by Rusted Warfare build 176. Rename the profile with the same ID before a new online grant. Historical profiles remain readable and editable. |
| `rw_profile_deletion_pending` | Gyllir (409): a profile awaiting deletion must be restored before it can be edited. |
| `rw_profile_deletion_expired` | Gyllir (409): the profile recovery period has elapsed. |
| `rw_profile_unknown` | Gyllir (404): absent profile or a profile owned by another account. |
| `rw_attempt_unknown` | Gyllir, Arena RW or Cascade RW (404): unknown attempt or one not owned by the caller. |
| `rw_attempt_expired` | Gyllir, Arena RW or Cascade RW (410): the attempt deadline has passed; begin a new attempt. |
| `rw_attempt_conflict` | Gyllir, Arena RW or Cascade RW (409): duplicate registration, consumed grant, incompatible transition or a reused write idempotency `request_id` with a different payload. Never reuse a consumed grant. |
| `rw_identity_conflict` | Arena RW or Cascade RW (409): another account owns the RW identity; ownership is not disclosed. |
| `rw_auth_refused` | Gyllir, Arena RW or Cascade RW (401/403): credential, audience, scope, deployment, launch, profile or human account check failed. |
| `rw_dependency_unavailable` | Gyllir, Arena RW or Cascade RW (503): status or authorization could not be established. No stale or unauthenticated fallback. |

HA-Cupbearer i18n companion convention (contract 1.16.0, additive only):
every legacy human-readable (Chinese) field is preserved verbatim; stable
`lower_snake_case` codes and their interpolation params ride alongside as new
fields (`*_code` / `*_params`, structured `*_messages` arrays) or envelope
keys (`code` / `params` on refusals, `message_code` / `message_params` on
distribution and webui envelopes). Consumers localize by code and fall back
to the original text; legacy clients ignore the companions. The prefix rows
above register whole families — the authoritative per-code lists live in the
named upstream `internal/` packages, which are their single source.

Cascade note: the backend-facing `/v1` surface is governed by
`docs/dev/Cascade/Cascade-Backend-v1.md`, whose stable `UPPER_SNAKE` error
codes (`FORBIDDEN`, `SESSION_NOT_FOUND`, `ROOM_CONFLICT`, ...) are forwarded
verbatim through the Cascade management API when a backend error is passed
through; they are registered in that contract, not in this registry.


## Cascade transfer operations

| Code | Meaning |
| --- | --- |
| `cascade_transfer_denied` | The caller lacks the transfer scope or grant. |
| `cascade_transfer_not_found` | No eligible session or caller-owned receipt exists. |
| `cascade_transfer_conflict` | A request changed, the source is ambiguous, or another transfer is in flight. |
