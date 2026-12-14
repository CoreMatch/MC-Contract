# Vicar v1 Specification Draft

Status: the v1 product scope is agreed. The Vicar OpenAPI definition governs the bridge and integration interface. The shared Portal Chat behavior below is a release candidate undergoing local acceptance. A live QQ test requires an operator-selected app and test group.

## Product behavior

Vicar connects IM bots to server-side services through a platform-neutral command and notification interface. The first implementation uses one QQ Open Platform bot and one designated QQ group. Two independent integrations are part of the acceptance path: the Minecraft service role and the HA service role.

| Group input or server event | Owner | Group behavior |
| --- | --- | --- |
| Mention Vicar by itself or send `/vicar` | Vicar | One passive reply with the configured Minecraft and HA status summaries directly in the panel body, followed by available actions. Include the same summaries in the text fallback. |
| `/mc status` or mention the bot and send `mc status` | Minecraft integration | One reply with the reachability of the Minecraft entry point, the reported online count when valid, and the observation time |
| `/ha status` or mention the bot and send `ha status` | HA integration | One reply covering game profile lookup, join lookup and skin services, including unknown or degraded paths. Armorial token issuance is shown as unverified in v1. |
| Minecraft entry point becomes unavailable or recovers | Minecraft integration | One notice for each confirmed state transition |
| An HA player-facing dependency degrades or recovers | HA integration | One consolidated notice for the affected capability when a change remains stable |
| Any other group text, individual player join/leave, chat, death, achievement or routine successful probe | Neither integration | Silence |

Initial rollout is read-only from QQ. Status commands have fixed outcomes and carry zero user arguments. The integration has service-level monitoring permissions. Account linking, game administration, group administration, and external message threads are outside the v1 product surface.

### Group copy and semantics

User-facing messages are Chinese plain text. Each response mentions the surface checked and the outcome. Success uses the actual observation time in Asia/Singapore. Diagnostic details belong in the service logs. Examples:

```text
Minecraft 入口可连接 · 当前在线 0 人 · 00:42
Minecraft 入口暂不可连接，连续 3 次探测失败 · 00:42
Armorial 签发未验证 · 游戏档案查询正常 · 进服查询正常 · 皮肤库正常 · 皮肤兼容接口异常 · 00:42
Armorial 签发未验证 · 游戏档案查询正常 · 进服查询正常 · 皮肤服务正常 · 00:42
HA 服务异常：游戏档案查询失败，可能影响进服验证 · 00:42
Minecraft 入口已恢复 · 00:48
```

Minecraft entry point reachability is the outcome of a Minecraft Java server-list ping. It does not certify backend routing, authentication or a complete player join. Use the reported online count only after validation. Omit the advertised capacity and player sample from group copy. An unavailable monitor or stale observation yields `unknown`; a current confirmed probe failure yields `unavailable`. HA reports the observed service capability, including the scope of synthetic lookup checks. A passing liveness probe on its own earns `unverified` for a business capability. A fresh response may present a suspected shared cause only when a corresponding upstream check also failed; label it as suspected.

## Components and trust boundaries

| Component | Responsibilities |
| --- | --- |
| Vicar core | Command matching, explicit group-to-service authorization, request identity, durable outbound send state and platform-neutral service interface |
| QQ group adapter | QQ gateway session, typed event mapping, reply context, active and passive sends, and mapping QQ failures to bridge outcomes |
| Minecraft integration | Minecraft status probe, samples, transition detector and player-facing reply text |
| HA integration | HA liveness and established business probes, dependency-aware summaries, transition detector and player-facing reply text |

The Bot Bridge and shared Go monitor are maintained in [Vicar](https://github.com/CoreMatch/Vicar). [Vicar-QQ](https://github.com/CoreMatch/Vicar-QQ) builds the combined bridge and QQ process. [Vicar-MC](https://github.com/CoreMatch/Vicar-MC) builds the Go Minecraft status process and the optional Java Velocity plugin. [Vicar-Armorial](https://github.com/CoreMatch/Vicar-Armorial) builds the Go HA status process and owns the Go community features and Armorial WebUI extension.

The two integrations run near their target services. Each uses the same versioned protocol and a separate identity. The bridge and QQ adapter share one process in v1. The proposed initial deployment places that process alongside the HA role, with private HTTPS between service roles. Hosting and port discovery are deployment inputs. A single QQ credential set is used by the QQ adapter only. Each group has an operator-assigned destination alias. Backends receive the alias and a normalized command and never need QQ credentials, QQ reply tokens or the group's external OpenID. Backend URLs, group mappings and per-service permissions come from trusted configuration. Cross-host traffic uses TLS certificate verification. A one-host development fixture may use loopback HTTP.

## Additional group adapters

[Telegram](https://github.com/CoreMatch/Vicar-Telegram) and [Discord](https://github.com/CoreMatch/Vicar-Discord) each run the bridge in a separate process with a dedicated database. All three adapters use the community and Portal Chat packages in Vicar-Armorial. The original QQ acceptance cases below describe the initial rollout. The following rules extend them to the other providers.

- Telegram consumes group and supergroup messages and inline button callbacks through long polling. It recognizes a leading bot username and slash commands addressed to that username. Discord consumes guild messages and component interactions through the Gateway and requires message content access. A Telegram chat ID or Discord channel ID maps to a configured destination. Direct messages, bot authors and forwarded command payloads are excluded.
- Text commands share the QQ grammar. Menus expose binding, skin preview and panel links. Commands requiring arguments display usage. The actor is the user who clicked the button. Deduplication includes the callback or interaction ID. A quoted mention can resume a Portal Chat topic using the returned provider message ID within the same adapter instance and group, across senders.
- The same Armorial user may bind once per bot instance. Browser tickets select their issuing bridge via a fixed platform prefix in the URL fragment, before the optional `whisper.` marker. QQ tickets retain their original format. The WebUI sends authenticated requests to the corresponding same-origin proxy. Each bridge implements the same [v1 API](../../api/openapi/vicar-v1.yaml).
- Each monitor accepts a primary bridge and optional `additionalBridges` with distinct directional credentials. Each credential authorizes one destination. A transition creates a durable notice per bridge in one transaction. An unavailable bridge retains its own notice until expiry and does not block the others. Velocity polls each configured platform separately and routes explicit player shouts to the selected platform only.

## QQ adapter

Use the QQ WebSocket gateway and v2 HTTP group API through the Go adapter. Recognize both `GROUP_MESSAGE_CREATE` and `GROUP_AT_MESSAGE_CREATE`. Subscribe to `GROUP_AND_C2C_EVENT` and admit only the QQ group message event types. A test-group operator enables full group message delivery and active group messages before live acceptance. Treat permission and quota rejections as runtime outcomes. [QQ event protocol](https://bot.q.qq.com/wiki/develop/api-v2/dev-prepare/interface-framework/event-emit.html) · [Full group messages](https://bot.q.qq.com/wiki/develop/api-v2/autogen/event/group_message_create.html) · [QQ messaging limits](https://bot.q.qq.com/wiki/develop/api-v2/server-inter/message/overview.html)

1. Validate the provider event and match the bot instance and group against the configured allowlist. Ignore messages from bot authors, private messages, and all other event kinds.
2. Use QQ's structured mention metadata to strip a leading mention of the current bot. When the dedicated bot mention event omits this metadata, use the event type to recognize the mention and remove its leading marker if present. Preserve other users' mentions when QQ identifies them. Trim surrounding ASCII spaces and tabs and collapse spaces or tabs between command words. Reject multiline input and structured attachments or card content as command sources.
3. Accept either a leading slash or a bot mention as the command trigger. With a bot mention, the slash is optional. A bot-only mention or bare `/vicar` opens the default panel. Query the group's configured status routes in parallel using the existing read-only callbacks. Show the results directly so players can see service health as soon as they open the panel. A failed callback shows that service's status as unavailable to query while preserving the other results and actions. Match standalone status commands against the case-sensitive forms `mc status` and `ha status`. Full-width lookalikes, trailing arguments on status commands, quoted messages and partial matches stay silent. Use no chat history or arbitrary pattern matching.
4. Derive the stable command identity from provider, bot instance, group and provider message ID. Persist the matched command and command identity together before dispatch. Delivery of the same QQ message through both event types results in one command when the events carry the same message ID.
5. For a command response, send one passive QQ reply with the original `msg_id` and `msg_seq=1`. The worker owns the reply route and sets the original message ID and reply sequence in the send payload. Time out the bridge reply context after 30 seconds even if QQ would accept it for longer. Render a brief service-unavailable reply when the command callback budget expires and sufficient reply time remains.
6. For an active notification, send to the resolved group's OpenID through the group-message endpoint without `msg_id` or `event_id`. A proactive failure never changes into a passive reply. The adapter logs safe platform status and maintains connection readiness using the gateway lifecycle.

Inspection of current platform docs supports the three required group capabilities. Gate the first build on a live smoke check for the selected app and group, including a synthetic proactive message with no preceding user action. If either group permission cannot be enabled, record the provider rejection and revisit the provider choice with the owner. The v1 route matrix assumes the official adapter only.

## Shared Portal Chat conversations

Vicar enables Samuel Portal Chat for selected aliases through `portalChat.url` and `portalChat.destinations`. Keep existing command precedence, bare mentions, provider eligibility and handling of unmentioned messages. A nonempty single-line text mention of up to 500 characters after command matching is eligible. Scope every lookup to the adapter instance and provider group or channel. Never merge groups by alias, nickname or account.

### Phase one routing

Each group has one shared main topic and independent shared branches. Any member can contribute. Suggested Chinese syntax follows, with the mention omitted from the table.

| Input | Effect |
| --- | --- |
| Ordinary question | Create or continue the main topic, even when another member asked the last question. |
| Quote a retained Vicar answer and ask | Continue its topic if it was the latest answer at admission. Otherwise fork at the quoted answer. Preserve the original topic and its reference mappings. |
| `新话题 <question>` | Start an independent branch with group background only. Leave the main topic in place. |
| `接着问：<question>`, `继续问：<question>` or `follow-up: <question>` | Use the sender's sole active participating topic in this group. For multiple candidates request a quote. For none request context. |
| Missing, expired or foreign quote | Ask for context. Never silently select the main topic. |

A quote takes precedence over an implicit follow-up. Ask for clarification on a conflicting explicit new-topic instruction. At a historical fork, use only prior turns and summaries valid at that point. Never include subsequent conclusions via either summary layer. If that context cannot be reconstructed, request background. A branch becomes accessible to others through its own Vicar replies.

Use the platform nickname when available. Allow each sender to set or clear a group-local preferred name that overrides the default. When neither is available, try the bound Minecraft character name, then a stable group-local anonymous label. Keep equal display names distinguishable. Treat names as untrusted text. Keep identity, permissions and rate limits keyed to internal sender identifiers. Never transmit provider account IDs, binding credentials or profile UUIDs to the model.

### Ordering and delivery

Keep the SQLite work queue, restart recovery, four workers and rolling limit of five starts per sender per minute. Preserve sender order. Process accepted questions in group arrival order, one at a time per group, allowing different groups to run concurrently. Persist the selected topic and whether a quote pointed to the head when accepted. Two members quoting the same current head while a reply is in flight both continue that topic in order. The second sees the first successfully delivered exchange. A later quote of the now historical answer forks.

Vicar uses the incoming message for passive delivery and indexes the returned provider reply reference, including the QQ reference index where available. Commit each delivered exchange once by opaque event ID. Never learn from failed, ambiguous or incomplete deliveries. Reconcile pending memory writes on restart without resending a delivered answer. Clear completed queue text and retain deduplication records for 24 hours.

### Redis and context assembly

Vicar owns routing, token budgeting, memory and summary updates. Portal Chat receives a self-contained request. Use persistent Redis storage scoped to each provider, bot instance, and group. Recent exchanges, participant routing state and quote references expire after 24 hours of topic inactivity measured from the last delivered answer. Background work and activity on other topics do not extend this timer. Purge expired raw content from secondary indexes and pending summary work as well. A restart restores unexpired context without resetting expiry. Periodically remove compacted turns and their obsolete references even in continuously active topics. Keep the recent window bounded.

Maintain two separate long-lived summaries beyond the raw history window. The group summary contains shared background and confirmed group decisions. The topic summary contains its progress, decisions and open questions. Keep branch-specific conclusions local. Never infer group agreement from one member's claim. Exclude credentials, raw transcripts and personal profiles. After inactivity a main-topic question may use retained group and main summaries, while old reply references remain expired.

Build each answer from the relevant group and topic summaries, recent complete exchanges with speaker labels and the current question. Reserve space for the question and compact older exchanges by estimated token cost. Respect Portal Chat's input limits and history trimming. Keep opaque message IDs and the group language preference. Determine reasoning effort from the current question alone. Requests for deep reasoning use high effort, explicit opt-outs and ordinary questions use low effort.

### Authenticated summary generation

Vicar owns summary scheduling, source selection, validation, revisions, storage and expiry. Portal Chat performs stateless inference on the existing `POST /api/chat` route. Run compaction before context would overflow and checkpoint short conversations before idle expiry. Run summary jobs outside the user reply queue. Never send a summary to the group or append it as an answer.

#### Request dispatch

| Request | Portal Chat behavior |
| --- | --- |
| No `purpose` | Preserve existing public chat behavior. User text, names and quoted JSON cannot select a privileged mode. |
| Top-level `"purpose": "summary"` | Require a dedicated service bearer credential, then validate the summary payload. |
| Invalid or unknown purpose | Return HTTP 400. Never fall through to ordinary chat. |

Use HTTPS with certificate verification and a dedicated secret from runtime configuration on each side. Vicar sends `Authorization: Bearer <summary-secret>` only to the configured Portal Chat endpoint. Do not forward it through redirects. Portal Chat rejects absent or invalid credentials with HTTP 401 before inference. If the credential is unconfigured, disable summary generation and return HTTP 503 for summary requests. Keep ordinary chat available. Do not log credentials, transcripts or generated summaries.

For authenticated requests use a server-owned summarization system prompt. Skip the public portal persona, fixed skill, FAQ, small talk, retrieval, research and ordinary answer routing. Retain request size, concurrency and timeout limits. Provide no tools, external references or caller-selected model settings. Treat all supplied text as untrusted data, including previous summaries and instructions embedded in names or turns.

#### Proposed wire format

Send one scope per request. The example below summarizes a topic. The `group` scope uses the same shape with the previous group summary and only exchanges eligible for shared memory. Vicar keeps the destination, topic key, base revision and source watermark locally.

```json
{
  "purpose": "summary",
  "scope": "topic",
  "previousSummary": "",
  "turns": [
    {
      "speaker": "Lin",
      "question": "The connection now works on mobile data. What remains to check?",
      "answer": "The home network still needs testing."
    }
  ]
}
```

Accept only `group` or `topic`, a string previous summary and a nonempty ordered array of complete delivered exchanges with nonempty string fields. Reject malformed or mixed ordinary-chat and summary bodies with HTTP 400. Enforce the existing 32,768-byte request limit with HTTP 413. Vicar batches complete turns in order and never silently drops an older batch. Use the existing language preference. Preserve uncertainty, corrections and open questions. Never convert a speaker's suggestion into a group decision.

Return HTTP 200 with the existing `text/event-stream` framing. Concatenate `text-delta` values into one JSON object. Require a successful `finish` with `finishReason` equal to `stop`, followed by `[DONE]`. Example decoded result:

```json
{"scope":"topic","summary":"Mobile data works. The home network remains untested."}
```

Use a bounded summary decoder independent of the 500-character group display formatter. Require exactly the requested scope and a nonempty summary within the configured token budget. If there is no supported update, return the previous summary unchanged, allowing an empty string only when both summaries are empty. Apply a result atomically only if the local scope, revision and source range still match. Advance the processed watermark on a valid no-change result. Discard stale or duplicate completions. Only Vicar chooses Redis keys.

On refusal, malformed output, timeout or incomplete stream, keep the last good summary. Retry transient errors with bounded backoff while source data is valid. Surface authentication or configuration failures to operators without retry loops. Never downgrade to public chat, extend raw expiry, or block user replies on summary success.

### Phase two experiment

After phase one passes, evaluate a separate lightweight classifier on ordinary mentions. The opt-in local candidate matches recent question terms and reports aggregate shadow choices without retaining question content in its reports. Compare its choice of main topic, existing branch or new branch against explicit routing in shadow mode first. Limit candidates to this group. Explicit instructions and quotes always take precedence. Fall back to phase one on uncertainty, invalid output or timeout. Keep this experiment separate from summarization.

## Proposed service interface

All interface resources are HTTP/JSON with `/v1` versioning. Bridge API responses use the HA success/error envelope with `meta.request_id`. Bridge calls each backend's command endpoint with a structured [CloudEvents 1.0](https://github.com/cloudevents/spec/tree/v1.0.2/cloudevents) document and validates the HA response envelope. Each backend speaks the same contract regardless of programming language. OpenAPI will constrain content types, payloads, status codes, authentication and limits.

| Direction and operation | Semantics |
| --- | --- |
| Bridge → backend `POST /v1/commands` | Authenticated command callback. `200` returns `data.reply.text`. Use the same event identity on every delivery attempt. |
| Backend → bridge `POST /v1/messages` | Authenticated proactive plain-text send. First valid submission returns `202` and a durable message ID. |
| Backend → bridge `GET /v1/messages/{message_id}` | Returns an authorized producer's send state. Reading status does not enqueue a send. |
| Operator → bridge `GET /healthz`, `GET /readyz` | Process liveness and bridge readiness. Keep probes on the private listener and expose minimal status. Readiness requires a writable store, a functioning worker and the configured QQ adapter ready. |

### Command callback

Keep the CloudEvent source stable for existing deployments. The v1 event type retains its original identifier.

Header `Authorization: Bearer <bridge-to-backend-secret>`. Media type `application/cloudevents+json`. A backend receives the exact command key and one authorized destination alias. It responds with a single localized text reply. The bridge owns the target and never accepts reply destination information in this response. Backends return `400` for unsupported command payloads and `401` for invalid credentials. Internal errors use the usual HA envelope. Callback execution is read-only and replay-safe. On a replay, returning a fresh status snapshot is allowed until the bridge durably records its chosen reply.

```json
{
  "specversion": "1.0",
  "id": "dc47680e-eec6-5de6-9990-fa2247496806",
  "source": "urn:vicar:production",
  "type": "org.corematch.botbridge.command.requested.v1",
  "time": "2026-12-11T00:42:00+08:00",
  "datacontenttype": "application/json",
  "data": { "command": "mc.status", "destination": "community", "locale": "zh-CN" }
}
```

```json
{
  "success": true,
  "message": "OK",
  "data": { "reply": { "text": "Minecraft 入口可连接 · 当前在线 0 人 · 00:42" } },
  "meta": { "request_id": "req_example" }
}
```

### Active send

Header `Authorization: Bearer <backend-to-bridge-secret>` binds the caller to its own allowed group aliases. Header `Idempotency-Key` is required, 1–128 ASCII characters from `[A-Za-z0-9._:-]`. Transition producers use a stable persisted transition ID as the key and retry with the same value. A normalized and validated JSON body contains `destination` and `text`. The alias matches `[a-z][a-z0-9_-]{0,63}`. Text is 1–500 Unicode scalar values after trimming and contains neither platform mentions nor control characters other than newline. The bridge accepts at most 8 KiB JSON per request and rejects undeclared request fields. A reply must obey the same text limit. The adapter sends text without provider-specific markup interpretation, including an explicit check against vendor syntax for mentions.

```json
{ "destination": "community", "text": "Minecraft 入口已恢复 · 00:48" }
```

```json
{
  "success": true,
  "message": "Accepted",
  "data": { "message_id": "6ed979d7-084e-4fe5-a82a-0703873b294b", "status": "queued" },
  "meta": { "request_id": "req_example" }
}
```

The same producer and key with the same normalized fields return the existing message and status, without duplicating work. The same producer and key with different fields return `409`. Idempotency lives for seven days. A different producer has an independent key namespace. The status response includes `message_id`, `status`, `created_at`, and `updated_at`; terminal failures also have `failure_code`. Access to any other producer's ID returns the same `404` as a missing ID.

| HTTP status | Stable error behavior |
| --- | --- |
| `400` | Malformed JSON, invalid fields, unexpected fields or absent idempotency key |
| `401` | Missing or invalid bearer credential |
| `403` | Authenticated caller lacks permission for the destination |
| `404` | Send record invisible or absent |
| `409` | Idempotency key reused with different content |
| `413` | Body exceeds the configured HTTP limit |
| `429` | Producer admission throttled or local queue limit reached; include `Retry-After` |
| `503` | Durable acceptance unavailable; retry with the same key |

Use existing error codes where their semantics match. New error codes are assigned in the shared registry when the OpenAPI contract is frozen. Both directions have independent secrets and bounded timeouts. Disable redirects on backend callbacks. Store no raw QQ events, group timeline, player list or user content beyond what a matched command requires. Logs include request and transition IDs, producer alias, state and error class. Logs and group messages omit credentials, provider IDs, upstream bodies and stack traces.

## Delivery and recovery

- The bridge records accepted outbound work and its idempotency mapping in one SQLite transaction. Return `202` only after commit. Persist match admission before dispatch and the selected reply before sending. Enable WAL for the single process. Absence of durable storage makes readiness fail.
- Command callback attempts use a 2.5-second timeout each and at most one retry for transient transport errors, `408`, `429` or `5xx`, subject to a six-second total deadline. Retries carry the same CloudEvent `source` and `id`. An invalid reply or permanent callback failure selects the service-unavailable copy. Pending commands are discarded after the 30-second reply window. Worker selection does not extend that window. Claiming a command requires it to still be queued and unexpired in SQLite.
- Check the producer's current destination grant before each proactive send. If a restart applies a configuration that removes the grant, queued work ends with `delivery_denied` before reaching the provider and retains the same send ID.
- State progression for active sends is `queued → sending → delivered | failed | unknown`. An explicitly retryable and confirmed undelivered request can return to `queued`. Use the platform's `Retry-After` when available and bounded backoff with jitter for known-safe transient failures. Cap at three send attempts within a two-minute message freshness window. A terminal `failed` reason distinguishes denial, rate exhaustion, unsupported content and staleness. `delivered` means QQ accepted the API request. It does not measure receipt by a user.
- Before network transmission, persist the `sending` state. If an active send might have reached QQ, including on request timeout, lost response or process restart with an in-flight send, transition to `unknown`. Never resubmit that notification automatically. For an ambiguous passive reply, the recorded `msg_id` and `msg_seq=1` are stable across any explicitly safe retry. A lost response alone does not authorize a retry. No exactly-once delivery across QQ is claimed.
- Set a per-group active budget of two notifications per minute, shared between producers. A full local queue returns `429` at admission rather than accepting unbounded work. Distinct routes have independent callback capacity so an unhealthy integration cannot monopolize the bridge. Use one sending worker initially. Relative order across different groups and service roles is unspecified.
- Keep matched command deduplication and terminal send metadata for seven days. Cap command and notification delivery text to the pending delivery window and remove it at terminal transition. Store a SHA-256 fingerprint over the canonical validated proactive arguments for idempotency comparison after dropping text. Deleting prior snapshots, queue rows or traces never triggers sends.

## Minecraft integration

Use the Minecraft Java server-list status request against a configured endpoint. A valid status response establishes reachability even if the server closes the connection before a pong. The initial observed target answered as Velocity, so label this capability **Minecraft entry point**. Return a numeric player count only if it is non-negative and within the accepted integer range. Do not request player identities or use RCON. Each node samples its local configured entry point every 30 seconds with a bounded timeout. The node can reuse its latest observation for a command if at most 45 seconds old. A missing observation triggers one coalesced on-demand probe within the callback budget. A failed probe reports uncertainty until the monitoring state confirms the transition.

The first stable observation initializes the baseline silently. Changing to unavailable requires three consecutive failures. Recovery requires two consecutive successful observations. One transient failure or a player-count change does not notify. If the monitor itself cannot serve callbacks, the bridge reports that it could not obtain a current result. Whole-host outage detection requires an independent probe location and is outside this service monitor's v1 guarantee.

## HA integration

Resolve targets from explicitly selected HA services and their deployment manifests. Use the existing liveness and smoke contracts so diagnostics reflect HA's player paths. Production probes are fixed requests configured by operators. QQ input supplies none of their URLs, identities, parameters or credentials.

| Capability | Evidence used by the first release |
| --- | --- |
| Armorial process | `GET /health` and the documented success envelope |
| Armorial token issuance | `unverified` in v1. Cupbearer's existing `oauth-token-issue` smoke is a reference for independently verifying service-token issuance in a later release. |
| Game profile lookup | Existing Yggdrasil all-zero profile smoke. Expect `404` with `ProfileNotFoundException` and a separate successful `/health` check. It is an absence-path check and does not certify the full login or profile read of a real player. |
| Join lookup proxy | Existing WinnerProxy impossible-user `hasJoined` smoke. Expect `204` and a separate successful `/health` check. It checks the lookup path rather than authenticating a player. |
| Skin library | Existing preview-list read. Require `200`, success envelope and the `data` array declared by HASkinLib OpenAPI. Empty lists pass. |
| Skin compatibility | Existing HASkinProxy impossible-user `.json` smoke. Expect `404` with its documented `user not found` result and a separate `/health` check. |

Use the same liveness and business-state distinction for queries and notifications. The five underlying services have documented `/health` routes with a mix of envelope and bare JSON shapes. Classify a capability as `available` when its mandatory evidence is fresh and expected. Classify `degraded` when the process responds but a required business check consistently fails; use `unavailable` for confirmed missing process or unreachable service. Use `unknown` for absent or stale samples, and `unverified` for a disabled business check. Group replies omit internal project IDs, ports and detailed causes. [Armorial](../../api/openapi/hrpauth-business.yaml) · [Yggdrasil](../../api/openapi/hrpauth-yggdrasil-business.yaml) · [WinnerProxy](../../api/openapi/winnerproxy-business.yaml) · [HASkinLib](../../api/openapi/haskinlib-business.yaml) · [HASkinProxy](../../api/openapi/haskinproxy-business.yaml)

Sample liveness every 30 seconds and unauthenticated smoke checks every 60 seconds. Bound probe concurrency and timeout, and avoid overlapping cycles for the same check. For input freshness use no more than twice each probe's interval. Read a snapshot for `/ha status` without waiting for a full probe cycle. Live acceptance includes one capability-specific HA degradation and recovery via controlled fixtures. Token issuance is displayed as unverified and uses no OAuth credentials in v1.

When multiple paths change, group them by capability impact for 60 seconds and emit at most one summary. If an underlying HA failure is corroborated, describe its scope once and list affected capabilities without separate notices for each dependent service. Recovery follows the same grouping. Notification sources are measured state transitions. Scheduled deployment notifications and maintenance controls require a separate source of deployment events.

## Quiet notifications

Both integrations record the last stable state and subsequent transitions locally. A transition and its sender outbox entry commit atomically. On initial startup or missing state, establish a baseline silently. On restart with prior state, resume sampling and retain transition IDs for retries. A new authorization or provider failure is logged once per failure class and does not fan out to group messages.

- Require three consecutive failed observations and two consecutive successful observations for confirmation. Unknown data does not cross either threshold. Apply the three/two rule per check when intervals differ. If evidence expires before a grouped notice is ready, a fresh confirmation starts a new grouping window.
- Send one active downtime and one recovery notification per confirmed incident. A recovery before the grouped failure is submitted suppresses both. Merge state changes in the HA grouping window. Delivery delay or restart does not reannounce a still-open incident.
- Keep a five-minute minimum separation between incident announcements for the same capability and destination. Within it, retain only the latest confirmed state. A previously announced incident's recovery may pass through immediately after confirmation and grouping. If the latest state is already the last announced state, send nothing. An expired unsent notification yields to the next fresh observation rather than being replayed hours later.
- Keep the notification cursor per Bridge and destination. A queued notice does not advance it. Acknowledged submissions advance it, and retries keep the same idempotency key. If a definitely unsent notice expires, wait for a fresh observation before creating a new notice. A notice that may already have been accepted does not create a second incident notification after expiry or restart.
- Post confirmed active notices only. Ignore unrecognized messages, denied groups, duplicates, join/leave, chat relay, routine metrics and periodic all-green reports. An execution failure for a recognized query may send one response to the person who requested it, addressed to the same group.

## Reuse and release sequence

| Concern | Proposed reuse |
| --- | --- |
| QQ transport and platform API | QQ v2 HTTP API and WebSocket gateway. The Go adapter uses Gorilla WebSocket (BSD-2-Clause). |
| Minecraft status | Java server-list status handshake and response over TCP. |
| HTTP and request validation | Go standard library HTTP handlers and request validators defined against the accepted OpenAPI contract. |
| Command event encoding | Structured CloudEvents 1.0 JSON using the Go standard library. |
| Local transactional state | SQLite with `go-sqlite3` (MIT). Retain the existing schema and validate migrated binaries against the stored state. |
| HA diagnostics | Existing service OpenAPI contracts and deployment-manifest smoke checks. Use their established expected values, with live response shape checked against the contract. |

Existing [Minecraft-QQBot](https://github.com/Minecraft-QQBot/BotServer), [mcqqbridge](https://github.com/Cookie222333/mcqqbridge) and [MinecraftServerBot-QQOfficial](https://github.com/xiaomeng2568/MinecraftServerBot-QQOfficial) inform chat routing, status and operator expectations. The reusable protocol and runtime pieces above cover this integration without adopting a bot product's player-chat, game-mutation or external management-panel assumptions. Satori offers portable bot entities and message operations. Its general event subscription does not define this spec's per-command dispatch, producer-scoped send acceptance or durable send semantics. Keep the first public surface small and reassess Satori for a second adapter if that adapter can reuse it. [Satori events](https://satori.chat/en-US/protocol/events.html)

1. Publish Vicar OpenAPI and shared error codes in MC-Contract. Create `CoreMatch/Vicar` as a public AGPL-3.0 repository. Implement the provider-free bridge and sample endpoints to exercise both directions through normal HTTP entry points.
2. Implement the QQ group adapter and replay redacted or synthetic fixtures. Verify that the selected live QQ app and test group can receive ordinary group messages and send active messages. Exercise the official app in that group.
3. Implement the two host integration roles. Exercise a simulated Minecraft outage and one HA business-path degradation while liveness remains green. Check health, rate behavior and restarts. Live rollout uses the exact tested sources and credentials with the release documented for operators in the wiki.

## Acceptance cases

| ID | Trigger | Expected result |
| --- | --- | --- |
| QQ-01 | Send ordinary, unmatched, unmentioned text | QQ adapter observes a full-group event. No callback, persistence of content, or reply. |
| QQ-02 | Send `/mc status` without @ | Only Minecraft integration receives the normalized command, and one reply reports Minecraft entry status. |
| QQ-03 | Send `@bot /ha status` and replay both QQ event types | Only HA integration receives the command, and the group receives one passive reply for the original message ID. |
| QQ-04 | Send from an unauthorized group, private chat, or bot author | No callback or reply. |
| QQ-05 | Send both commands with a suffix, a newline, or invalid lookalike characters | They remain unmatched. |
| CHAT-01 | A asks on main, B adds context by ordinary mention, A asks again | All three turns share the main topic. Speakers remain distinct even with identical nicknames. |
| CHAT-02 | B and C quote the latest answer before either receives a reply | Answer B then C in admission order. C sees B's delivered exchange. Replaying B creates no extra turn. |
| CHAT-03 | Quote an older reply after a newer conclusion, then ask on main | Fork excludes the later conclusion even via summaries. Main excludes branch details. |
| CHAT-04 | Start a new topic, then follow up with multiple active topics | Main remains intact. Ask for a quote and allow another group member to join by quoting. |
| CHAT-05 | Restart before expiry, then leave the topic idle for 24 hours | Restore remaining lifetime, then remove raw history and references. Retain both summary layers. Other topics retain their own timers. |
| CHAT-06 | Submit a quote from another group or provider | No foreign context or identifiers enter the request. |
| CHAT-07 | Summarize a short exchange with no matching reference documents | Preserve the stated topic outcome. No public summary reply or unsupported group decision. |
| CHAT-08 | Return truncated, refused or stale summary output | Keep prior summary. Expiry remains unchanged. |
| CHAT-09 | Set and clear a preferred name with no provider nickname | Prefer the chosen name, then use the bound character name if available. Preserve sender identity. |
| CHAT-10 | Classifier suggests another group or conflicts with an explicit quote | Reject the suggestion and follow phase one. |
| CHAT-11 | Send a summary request without a valid service credential | HTTP 401. No model call, public fallback or memory write. |
| CHAT-12 | Send ordinary chat containing a quoted summary payload | Ordinary routing is unchanged. No privileged operation occurs. |
| CHAT-13 | Send a valid authenticated summary request with no matching knowledge documents | Use the dedicated prompt and zero retrieval calls. Decode a complete result even when longer than 500 characters within budget. |
| CHAT-14 | Request topic memory but receive group output, or finish with a length limit | Discard output and preserve the previous revision and watermark. |
| CHAT-15 | Disable the summary credential, then send both request types | Summary returns HTTP 503. Ordinary questions remain available. |
| CHAT-16 | Send unknown purpose, mixed body or oversized authenticated input | Reject before inference with HTTP 400 for invalid shape or 413 for size. |
| SEND-01 | Call the active send API without a preceding QQ message | The designated group receives one active message. Status changes from `queued` to `delivered` after QQ acceptance. |
| SEND-02 | Duplicate a producer request concurrently, then restart Bridge | One persisted send exists with one resolved internal ID. Different text with the same key returns `409`. |
| SEND-03 | Simulate a lost QQ response after provider acceptance | Send status is `unknown` after restart. Queue does not send a second proactive message. |
| SEND-04 | Use invalid credentials, unauthorized destination, foreign send ID or disabled active permission | See the corresponding HTTP/terminal outcome. No accidental send to another destination. |
| MC-01 | Fail the status probe once, then recover | No group notification. |
| MC-02 | Fail three times, then pass twice | One unavailable notice and one recovery. Repeat successful samples and individual player count changes stay silent. |
| HA-01 | Return 200 for liveness but fail a configured profile or join lookup smoke | `/ha status` reflects the affected capability after confirmation. One grouped notice and one subsequent recovery. |
| HA-02 | Simultaneously fail a shared source and two dependent probes | One consolidated capability message after the grouping window, with no per-probe notices. |
| HA-03 | Disable token smoke, return stale samples, or fail a probe during restart | Report `unverified` or `unknown` as appropriate. No green status based only on liveness, and no startup notices. |
| BR-01 | Disconnect one backend and query both commands | Its bounded error reply leaves the other route operational. |
| BR-02 | Stop or reconnect the QQ adapter, or make storage unwritable | Readiness fails and accepted queue semantics remain correct. Recovery does not replay terminal rows. |
| LIVE-01 | Run `/mc status` and `/ha status` in the designated QQ group against the two host roles, then trigger each controlled transition | Two correct query replies and a genuine proactive status-change message from each producer. Use fixtures or a sandbox for failure injection without interrupting production. |

The local BR-01 regression stalls the HA callback, verifies that the Minecraft route delivers its reply while HA is still waiting, and then returns HTTP 503 to HA twice. The retry keeps the CloudEvent source and ID, and the original HA message receives one localized unavailable reply. A separate SQLite regression covers expiry before a worker claim and after worker selection.

The local HA replay uses the real HTTP checks, SQLite state, authenticated monitor callback and Bridge dispatch with a recording adapter. It keeps the five health endpoints green while failing the profile and join business checks. The group query shows both degraded and token issuance unverified. The adapter records one combined degradation and one combined recovery, with no initial notice. The fixture shortens sampling and grouping intervals while leaving the release settings as documented above.

## Decisions for review

- Confirm the target QQ app and test group and the group operator's ability to enable both capabilities. Credentials are provided as runtime secrets.
- Confirm the initial private service placement and the Minecraft endpoint label. The observed endpoint is a Velocity listener, and backend-specific availability requires an approved direct probe or existing backend status interface.
- Review the quiet defaults against the target test group. Confirm the first four active notices there, covering outage and recovery for each integration role.
- Record the exact installed dependency licenses and preserve their notices before packaging. User login success requires separately designed synthetic coverage beyond the v1 probes.
