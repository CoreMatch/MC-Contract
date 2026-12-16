# Static website delivery through Grail, Cupbearer and aaPanel or 宝塔

Implementation proposal · 2026-12-16

The owner decisions in §§1, 3 and 6 set the scope. The remaining design and example fields are proposals for implementation. Current wire contracts remain unchanged.

## 1. Product outcome and owner decisions

A team can include a static website and its backend in one signed delivery. Cupbearer shows what will change on the target, applies authorized actions through the installed guard plugin and verifies the site as a visitor would. Operators can restore the last verified Grail archive without rebuilding it. For producer-owned sites, Cupbearer restores panel configuration and the producer controls content recovery. MatchCore-Portal is the first acceptance project.

| Decision | v1 behavior |
| --- | --- |
| Hosting | Native static websites on Apache 2.4. Certify aaPanel and 宝塔 independently. Reject unsupported servers at preview. Defer Nginx, OpenLiteSpeed, SSR and managed Node processes. |
| Armorial | Declare Armorial-WebUI as a producer-owned static SPA within SDKHandler's service manifest. Apache serves the output directly. SDKHandler owns content upgrades and Cupbearer manages website settings. No automatic content rollback for this source. |
| Ownership | Create new sites and support explicit adoption of a compatible existing site after read-only comparison, approval and verified backup. A matching domain or directory confers no ownership. |
| Automation | Allow Grail content releases, creation and settings changes within explicit target allowlists. Require separate operator approval for adoption and retirement. Keep DNS external. |
| Settings | Manage domains, document root, static or SPA routing, optional TLS and optional HTTPS redirect. Preserve unrelated custom configuration. Support operator-supplied certificates through Cupbearer-WebUI and the plugin. |
| Retirement | Only an explicit, approved retirement may remove a panel registration. Verify identity and dependencies, back up affected configuration and prove protected data survives. Block unsafe removal. Omission from a delivery or environment only reports a difference. |

## 2. Evidence and constraints

| Observed behavior | Design consequence |
| --- | --- |
| [Grail delivery schema](openapi/grail.yaml) defines the primary artifact as an executable. [Grail CI](https://github.com/CoreMatch/Grail/blob/fa4222c/ci_config.go) requires a binary for a deployable project and selects artifacts by environment platform. | Publishing an archive already works. A static target needs an explicit kind and independent platform selection so a Linux backend and a site can ship together. |
| [Cupbearer validation](https://github.com/CoreMatch/Cupbearer/blob/c39fea6/internal/manifest/validate.go) recognizes services, plugins and external dependencies. Its [planner](https://github.com/CoreMatch/Cupbearer/blob/c39fea6/internal/delivery/plan.go) blocks missing local projects and unsupported topology differences. | Introduce a website-specific planner and executor. A target authorization record must allow first creation before any panel ID exists. Keep the [executable runtime](cupbearer-bare-metal-runtime-draft.md) separate. |
| [Current plugin](https://github.com/CoreMatch/Cupbearer-aaPanel/blob/8b19092/ha_service_guard/core/lifecycle.py) proves ownership of Go projects from executable paths. [Its client](https://github.com/CoreMatch/Cupbearer/blob/c39fea6/internal/panelguard/client.go) invokes a local CLI with arguments and includes stderr in failure details. | Keep the local plugin transport. Add separate website identity, operation schemas and a secret-safe input path. |
| [Grail CI all](https://github.com/CoreMatch/Grail/blob/fa4222c/ci.go) enables automatic approval. [Grail's delivery loop](https://github.com/CoreMatch/Grail/blob/fa4222c/ci_delivery.go) can approve a changed plan. | The target must distinguish an operator's approval from ordinary CI authority. Client flags alone cannot enforce this boundary. |
| [MatchCore-Portal](https://github.com/CoreMatch/MatchCore-Portal/blob/ae054a2/package.json) builds Astro output with a [status snapshot](https://github.com/CoreMatch/MatchCore-Portal/blob/ae054a2/scripts/status-snapshot.mjs) containing time and probe results. [Two legacy redirects](https://github.com/CoreMatch/MatchCore-Portal/blob/ae054a2/public/_redirects) are present. | Pin the actual packaged bytes. Reuse the signed release on retry. An Apache deployment must implement both redirects explicitly. A negative arena status is valid snapshot data. |
| [SDKHandler](openapi/webui-sdkhandler.yaml) owns Armorial's assembled application. Its [publisher](https://github.com/CoreMatch/HA-WebUI-SDKHandler/blob/282da60/internal/publish/publish.go) replaces a fixed output directory. | Keep the Go service and its website independently identifiable. Require a declared output binding. See §3 for producer-owned content. |

### Panel evidence

[宝塔's site actions](https://docs.bt.cn/api/site/actions/) describe pure-static creation with PHP version `00`, adding domains, custom PEM deployment and site removal. The [API overview](https://docs.bt.cn/api/site/) warns that versions differ. The [aaPanel implementation](https://github.com/aaPanel/aaPanel/blob/d31df7bda9a90d444d83ee9aa1a1c3d7b95e42ee/class/panelSite.py) exposes related local methods. Use the documented semantics through the local plugin without requiring a remote panel API key.

Read-only inspection of the available host found a panel version marker of 8.0.8, Apache 2.4.71 and loaded rewrite, alias, dir, SSL, headers, MIME and authorization modules. The local panel model includes site create, delete, domain binding, path, certificate and redirect operations. Its Apache template permits overrides and its site creation writes default files. Method presence doesn't prove safe execution, plugin compatibility or successful rollback. No panel mutations were performed during research.

| Operation | Candidate local interface | Required proof on each supported build |
| --- | --- | --- |
| Inventory | Read site and domain records, effective Apache vhosts, run path, TLS metadata and rewrite state | Read-only preview causes no initialization writes, reloads or private key output. Distinguish the panel site name, numeric ID, bound names and effective document root. A static site may have a PHP project label. Verify its effective handlers. |
| Create | `AddSite` in pure-static mode, FTP and database disabled | Read back the new ID, domains and root. Isolate [panel-generated files](https://github.com/aaPanel/aaPanel/blob/d31df7bda9a90d444d83ee9aa1a1c3d7b95e42ee/class/panelSite.py#L552-L615) from release bytes. Verify no dynamic handlers or default placeholder page remain public. |
| Modify | `AddDomain`, `DelDomain`, `SetPath`, `SetSiteRunPath` and supported Apache configuration hooks | Validate both HTTP and HTTPS vhosts after panel regeneration. Detect primary-name limitations. Block changes requiring an unplanned recreation. |
| TLS | `SetSSL`, `GetSSL`, `HttpToHttps`, `CloseToHttps` | [Certificate installation](https://github.com/aaPanel/aaPanel/blob/d31df7bda9a90d444d83ee9aa1a1c3d7b95e42ee/class/panelSite.py#L1392-L1459) may move credentials, touch related certificate state and reload the server. Require protected temporary handling and independent recovery. Return only public metadata. |
| Remove | `DeleteSite` after an explicit retirement | [aaPanel removal](https://github.com/aaPanel/aaPanel/blob/d31df7bda9a90d444d83ee9aa1a1c3d7b95e42ee/class/panelSite.py#L753-L891) touches vhosts, rewrite files and logs. 宝塔 documents possible certificate and log removal. Turning off webroot deletion alone is insufficient. |

## 3. Composition and contract changes

The following examples describe proposed inputs. Existing tools must reject unsupported kinds or versions. [Grail](openapi/grail.yaml), [Cupbearer](openapi/ha-cupbearer.yaml) and [Cupbearer-WebUI](openapi/cupbearer-webui.yaml) remain authoritative until implementation updates them.

### Build and target example

The project owns the recipe and route expectations. The environment owns the site binding. The target administrator owns the allowed roots, names, issuers, environments, channels, actions, HTTPS policy and credentials. The example uses a reserved test name. Its domain bindings describe panel configuration only. External DNS records remain the operator’s responsibility.

```yaml
# Proposed project entry in delivery.yaml
projects:
  matchcore-portal:
    kind: static_site
    content_source: grail
    repo: .
    git_repo: CoreMatch/MatchCore-Portal
    service_id: matchcore-portal
    grail_project: matchcore-portal
    channel: ci
    build:
      build:
        - npm ci
        - npm run build
        - mkdir -p build
        - tar -czf build/site.tar.gz -C dist .
      platforms: [static]
      artifacts:
        - {resource: web-dist, platform: static, path: build/site.tar.gz}
    depends_on: []
    desired:
      routing: static
      index: index.html
      redirects:
        - {from: /hrpauth, to: /armorial, status: 301}
        - {from: /zh-cn/hrpauth, to: /zh-cn/armorial, status: 301}
      probes:
        - {path: /, status: 200, file: index.html}
        - {path: /zh-cn/, status: 200, file: zh-cn/index.html}
        - {path: /status.json, status: 200, file: status.json}
        - {path: /missing-asset.js, status: 404}
```

```yaml
# Proposed entry in the pinned environment manifest
sites:
  - service_id: matchcore-portal
    manager: aapanel
    server: apache
    install_root: /www/wwwroot/matchcore-portal
    primary_domain: portal.example.test
    aliases: [www.portal.example.test]
    tls: {mode: http, redirect_https: false}
    intent: present
```

1. Grail must resolve the selected environment entry by stable ID and sign its normalized values alongside the environment path, revision and digest. Today the environment file is pinned by reference. A digest alone cannot tell a target which domains to bind. Reject ambiguous IDs, missing entries and fields supplied by competing sources. Changes to topology may reuse an existing signed artifact and must produce a new delivery identity.
2. For `content_source: grail`, build from a clean pinned checkout with a recorded Node/npm toolchain, lockfile and local `ha-ui` inputs. Include the postbuild step. Package the contents of `dist/` at archive root. Pin project, channel, version, resource, platform, digest and size. Resolve `static` per website even in a `linux-amd64` environment. Preserve binary selection for services. Never infer a site from a companion archive or the presence of `package.json`.
3. Define a versioned signed delivery variant for website-bearing plans. Preserve legacy service fields, signatures and digest calculation. A proposed `sites[]` collection sits beside `services[]` in the new version, with at least one target across both. Use one ID namespace, dependency graph, plan, approval and execution history. Permit site-only deliveries, mixed deliveries and retirement without a fabricated executable or fresh build. A retirement pins the previously applied site identity and baseline. Reject cycles, duplicate IDs, ambiguous artifact bindings and unsupported schema versions.
4. Require explicit support from publisher, origin, mirror path and receiver before publishing a mixed plan. Use a versioned submission and discovery boundary that legacy clients cannot partially execute. An older origin may discard unknown JSON fields. Verify the returned signed payload against the complete submitted intent, including all sites. Missing fields, downgraded versions and unknown required capabilities block the entire plan before any member mutates. Preserve byte-for-byte signed payloads through mirrors.
5. Expose a `static_site` target in local inventory and preflight. Allow creation from an administrator-authorized binding even when no site exists. Route website actions around binary installation, PID discovery, process restarts and service port probes. A panel installation that only advertises Go support provides no website capabilities.

### Producer-owned content from SDKHandler

**Owner decision.** The compiled Armorial-WebUI is an ordinary `static_site` with SPA routing. SDKHandler remains a Go service and the sole writer of its output. Apache serves that directory directly. Cupbearer manages the panel registration and settings. The same rule applies to any service producing a complete static directory on its target. Keep one website kind, one Apache adapter and two explicit sources of content.

| Responsibility | `grail` · MatchCore-Portal | `producer` · Armorial-WebUI |
| --- | --- | --- |
| Delivery pins | Site intent and signed archive coordinates | Site intent, producer ID, manifest revision and digest, and output binding. The Go binary retains its own signed coordinates. |
| Content changes | Cupbearer verifies, stages and activates a release | SDKHandler builds and replaces its output independently. Apache sees it in place. |
| Document root | Cupbearer's selected release through `current` | The declared output directory under the producer's effective install root |
| Recovery | Verified previous content and panel settings | Recover panel settings only. Content recovery belongs to SDKHandler. |
| Panel operations | Create, adopt, configure, verify and retire under §§4–7 | Same operations and approval policy. No write access to the producer's files is implied. |

#### One declaration in the producer repository

Extend [SDKHandler's deploy-manifest.yaml](https://github.com/CoreMatch/HA-WebUI-SDKHandler/blob/282da60/deploy-manifest.yaml) as follows. This proposed fragment merges into the existing service manifest. Keep its process, binary, ports, health, dependency, smoke checks and protected paths. The existing `facts.static_assets` string supplies the path once. Only an explicit `facts.static_site` opts into website management.

```yaml
kind: service
project: ha-webui-sdkhandler
facts:
  static_assets: ./dist
  static_site:
    service_id: armorial-webui
    content_source: producer
    routing: spa
    index: index.html
    probes:
      - {path: /, status: 200, file: index.html}
      - {path: /login, status: 200, file: index.html}
      - {path: /config.json, status: 200, file: config.json}
      - {path: /assets/missing.js, status: 404}
```

Grail reads the declaration at the same pinned revision as the producer project. Resolve the parent from `project` and require it to match the [existing delivery service ID](https://github.com/CoreMatch/HA-WebUI-SDKHandler/blob/282da60/delivery.yaml). Expand it into one `sites[]` member keyed by `armorial-webui`, with `producer_service_id: ha-webui-sdkhandler`. No second frontend recipe, repository checkout by Grail, SDK-specific plugin, archive upload or SDKHandler API change is required. Reject duplicate declarations and any site containing both a producer binding and archive coordinates. Existing manifests with only `static_assets` retain their current behavior.

Use the normal environment binding for the website ID, including domains, TLS, intent and authorization. Derive its root from the producer instead of supplying a second install root. The panel website ID is distinct from the Go project ID. A service-only delivery remains possible without a site binding and the preview must explicitly show the site as unmanaged in that delivery. A requested website operation with a missing binding or unsupported consumer must fail before mutation. A settings-only plan can reference the already installed producer and must verify its pinned binding. A combined plan orders the producer before site configuration. When a new producer has no output yet, report pending content and resume after a successful build and renewed preflight. Never expose a placeholder or mark the website healthy merely because the service started.

Cupbearer must compare the signed declaration with the effective target manifest, including any imported copy. A stale copy missing the binding blocks site management until refreshed. The target may restrict the binding, but cannot silently redirect it. Website settings permissions never authorize changing the producer's build configuration.

#### Direct serving and the safety boundary

- **Binding.** Resolve `./dist` under the effective SDKHandler install root. The approved output must match the actual `build.artifacts_dir`, which [SDKHandler resolves relative to its configuration](https://github.com/CoreMatch/HA-WebUI-SDKHandler/blob/282da60/internal/config/config.go). The [publisher](https://github.com/CoreMatch/HA-WebUI-SDKHandler/blob/282da60/internal/publish/publish.go) writes there even when `build.current_link` differs. Confirm the configured path during enrollment and recheck on configuration changes. Treat runtime observations as evidence only. Never select a path from a build response. Keep SDKHandler's optional HTTP file serving disabled for this binding.
- **Path control.** Permit only the declared child of its own producer as an exception to §4's root overlap check. The target must authorize the exact binding. Reject absolute or escaping output paths, symlinks, shared writers, another site's root, the service root itself, state, work and configuration paths. Recheck after directory replacement. Keep binary management and site ownership records separate. The plugin must never populate the output with default pages, alter its permissions, write panel metadata into it or remove it. Use an isolated panel bootstrap path if needed. Block operations that cannot preserve this boundary.
- **Adoption.** Read-only inspection found both HTTP and HTTPS Apache vhosts serving `/www/wwwroot/sdkh/dist` with `serve_artifacts: false`. The observed vhosts permit overrides and contain handler directives. Inspect effective handlers, aliases, proxy rules and TLS before approval. Preserve existing behavior through reviewed typed rules and a verified backup. If static-only execution and routing cannot be demonstrated, leave the site unmanaged. A manifest addition alone cannot adopt it.
- **SPA.** Armorial ships a [root .htaccess](https://github.com/CoreMatch/Armorial-WebUI/blob/e73c3f8/public/.htaccess). Leave producer files intact. Require Apache to ignore overrides throughout the served tree, deny access to control files and disable dynamic execution. Apply the typed SPA rules at vhost level for [client routes](https://github.com/CoreMatch/Armorial-WebUI/blob/e73c3f8/src/App.tsx), including SDK-injected routes. Verify that [runtime configuration](https://github.com/CoreMatch/Armorial-WebUI/blob/e73c3f8/src/utils/config.ts) contains nonempty `baseUrl` and `skinlibUrl`. Check a real referenced asset and ensure missing assets and API paths never return the SPA shell. Never expose build or maintenance listeners through the website.
- **Independent builds.** SDK polling, template updates and manual triggers remain SDKHandler's responsibility. A new build alone causes no Grail submission, panel mutation, service restart or approval request. Observe availability and content separately from configuration drift. Recheck stable files across a bounded probe window if a build overlaps verification. A changing output invalidates that sample. Configuration approval binds the producer and its path, independent of the latest observed build ID.
- **Recovery limits.** Today's publisher removes the old directory before renaming the replacement. A brief gap or missing old asset is possible. [Build state](https://github.com/CoreMatch/HA-WebUI-SDKHandler/blob/282da60/internal/state/state.go) retains one record. Display producer health, latest observed build when available, actual site probes and configuration health separately. A successful build record cannot prove which bytes a visitor received. Do not advertise signed frontend bytes, gap-free cutover, prior asset retention or automatic content rollback. On persistent content failure, report degraded status and direct recovery to the producer. Roll back failed panel changes independently. Do not restore, prune, snapshot as a managed release or replace the output, including during binary rollback.
- **Retirement.** Removing the approved website registration must preserve SDKHandler, its output, configuration, SDK inputs and state. Refuse a producer removal or output relocation that would orphan a bound site until an explicit migration or retirement resolves the dependency. An ordinary producer restart may leave the last output available. Never cascade deletion in either direction.

### Example plan

For a group containing an API and Portal, preview the pinned dependency and each website action before making any changes.

| Step | Expected result | Failure handling |
| --- | --- | --- |
| Verify both artifacts, permissions and baseline | All dependencies and required provider capabilities resolve | Block both targets before any write |
| Deploy a changed API dependency | Its own health and smoke checks pass | Keep the active Portal release |
| Stage Portal and reconcile its approved bindings | The correct ID and document root serve the candidate | Restore the previous binding or isolate a failed first creation |
| Check the visible release on every name | Localized pages, CSS, redirects and any requested HTTPS checks pass | Restore the previous website release, evaluate dependency recovery and report both actual versions |

### Interfaces to specify before coding

| Component | Required behavior |
| --- | --- |
| Grail and distribution | Validate project and environment input, sign and verify the website variant, enforce issuer scope for every project, replicate it, and support dry runs, retries, version reuse and status output. |
| Cupbearer | Extend plan, approval, execution and recovery projections with identity, observed and desired values, domain conflicts, public certificate metadata, pending actions, evidence, rollback candidate and explicit blockers. Add authenticated site inventory, preview, adoption, certificate installation, rollback and retirement operations where the current delivery surface is insufficient. |
| Cupbearer-WebUI | Add guarded operator views and server-side forwarding. Reuse delivery detail and execution history. Keep automation credentials, panel paths to keys and certificate contents out of browser responses. |
| Guard plugin | Add versioned capability discovery and typed operations for inspect, validate, create, bind, configure, install certificate, verify, restore and remove. Support replay by execution and step ID. Return normalized outcomes and observed identity with a bounded diagnostic. Never accept arbitrary shell, Python, Apache text or a caller-selected panel method. |

Define API shapes, authorization levels and examples in the three OpenAPI files before adding routes. Preserve existing envelopes, including the plugin's local transport. New business endpoints follow the shared success, message, data, code and request ID conventions. Register stable lower-snake-case errors in the [registry](error-codes.md) for capability, ownership, conflicting domain, policy denial, stale plan, unsafe archive, TLS validation, verification, recovery and unsafe removal. Run the business API drift check when routes change. Obtain owner review before any breaking shared interface change.

## 4. Planning, ownership and authorization

| Observed state and intent | Result |
| --- | --- |
| No matching site, root available, explicit target binding | Plan creation with the verified initial content. Require every operation to pass target policy. |
| Existing panel entry without ownership | Show a comparison only. An explicit adoption operation names the numeric ID, domain set, current root, effective vhost and backup scope. Prevent accidental adoption through a normal deploy. |
| Owned entry, equal content and configuration | Verify and report unchanged. Do not reload Apache or rotate backups. |
| Owned entry with a new artifact or configuration | Show each change with old and new values. Only operations within the target allowlists may auto-apply. Recheck drift before writing. |
| Ownership mismatch, ID reuse, overlapping root, shared domain, multiple writers or unknown capabilities | Block with evidence. Approval cannot override an unsafe operation. |
| Omitted entry or explicit retirement | Omission is informational. Retirement identifies the expected ID and last verified binding, requires operator approval, and follows §7. |

### Target policy

Derive effective actions from observed differences. A change labelled content that also adds a domain requires domain permission. Match the issuer, environment, channel, site ID, allowed DNS names, canonical install root, server, action and any certificate binding. Match DNS labels exactly or by explicit label-boundary policy. Normalize case and international names consistently. Reject conflicting aliases, wildcard overlaps, redirects outside local paths, parent or child site roots, and any root outside the permitted subtree. Reconcile listeners and all relevant vhosts, including stopped and foreign entries. No broad legacy service rule may implicitly authorize website mutations. Unmatched actions stay read-only until target policy grants them.

### Plan approval

Bind the digest to the signed delivery, target identity, policy revision, live panel ID, effective vhost and ownership fingerprints, active Grail release or producer binding, public certificate fingerprint, plugin capabilities, dependency order and intended operations. Require an authenticated operator with separate target-side approval authority for adoption and retirement. A shared deploy token, `grail ci all`, `--approve`, a comment or a publisher's claim cannot satisfy it. Show the blocked step and return a pending result without auto-approval loops. An approval covers one exact plan. Re-read state under lock before execution. Any relevant drift requires a new preview and, where applicable, fresh approval. Block the whole mixed plan before starting if any required authorization or capability is missing.

### Ownership

Store a target-local, integrity-protected record outside served content, bound to target, environment, stable site ID, panel ID, panel name, canonical root and generation. Derive the allowed previous state from the last successful execution. Keep a durable creation intent for the gap before the panel returns an ID. Read back after a timeout. If attribution cannot be proved, stop for inspection. Never claim a site by name, remark or directory alone.

### Adoption

First compare root and run path, aliases, handlers, redirects, TLS, custom includes, logs, external writers, dependencies, file ownership and data volume. Reject dynamic sites, ambiguous configuration or unsafe backup scope. Show a reversible migration and downtime estimate. After approval, capture and verify the baseline before changing ownership. Preserve existing content in place and record its original serving path. Repoint only during a separate verified cutover. Restore that baseline on first-release failure. For an existing producer-owned site, preserve the approved direct path and recover configuration only. Never move unrelated files into release retention.

## 5. Apache deployment and recovery

Cupbearer journals the plan for both content sources. The archive staging, activation, retention and content recovery steps below apply only to `grail`. A `producer` site follows §3 for content and uses the same inspection, configuration, live probes, panel recovery and first-creation safeguards. The guard alone mutates panel state and Apache configuration. Serialize overlapping site, domain and root changes. Serialize panel-wide configuration writes, certificate changes and reloads across sites. If a panel call reloads internally, treat that call as a visible cutover and verify it immediately.

1. **Inspect.** Check the panel build, provider, loaded modules, host bindings, actual run path, filesystem, permissions, disk quota, rollback space, existing configuration validity and backup capability. Use a tested combination of panel, plugin and Apache versions. Disable unsupported actions individually. Inspect without invoking panel constructors that mutate state.
2. **Stage.** Verify origin signature, pinned coordinates, byte length and SHA-256. Extract into an empty private directory on the destination filesystem. Enforce declared limits for compressed and expanded bytes, entries, path length and depth. Accept regular files and directories only. Normalize harmless `./` prefixes. Reject escapes, duplicate paths, links, special files, privileged modes, executable handlers, `.htaccess`, `.user.ini`, hidden control files and reserved challenge paths. No build scripts run on the target. Validate the index, required files and a content inventory before publication. Serve only static types permitted by target policy.
3. **Separate files.** Under the approved install root, keep immutable `releases/<digest>/` trees and one `current` pointer. Serve only the selected tree. Keep panel-created files in a separate bootstrap directory, and journals, ownership, backups and secrets outside every served root. A provider must prove panel writes, default pages, run-path handling and symlink resolution cannot modify a release or expose its parent. Reject a panel that canonicalizes the vhost to a stale release. Root relocation stages a new verified tree and preserves the old one until cutover succeeds.
4. **Configure.** Use the supported panel interface. For new sites, pre-stage verified content and prevent a default page or unintended HTTP exposure during provisioning. Where necessary, use a tested isolated provisioning path. Preserve unrelated configuration and custom includes. Apply only typed changes to owned directives. Test the actual Apache configuration and use a [graceful reload](https://httpd.apache.org/docs/2.4/programs/apachectl.html) when configuration changes. Verify HTTP and HTTPS vhost selection after panel regeneration. A content-only update requires no service restart.
5. **Activate.** Persist the old and candidate release IDs and the intended step before switching. Create a sibling pointer and [atomically rename it](https://man7.org/linux/man-pages/man2/rename.2.html) over `current` on the same filesystem. Persist the directory change. Do not unlink the live pointer first. Validate follow-symlink behavior on the actual server. For content-hashed bundles, keep prior asset URLs reachable for the configured cache window through a restricted immutable asset store or an equivalent tested mechanism. Do not fall back to old HTML or arbitrary removed files.
6. **Verify.** Probe a fixed target address with the correct HTTP Host and TLS SNI for each name. Compare bytes or a release-specific content digest, content types, redirect destinations and negative paths. A 200 from a default vhost, generic fallback page or previous release fails. Bound redirects to declared local destinations. Show origin verification separately from external DNS and visitor reachability. Preserve the distinction between an unavailable external check and a passing check.
7. **Commit or recover.** Save verified state and keep the previous verified release available offline. Protect all versions used by incomplete transactions, cache retention or recovery. On failure, restore the prior pointer and affected panel, TLS and routing state, validate and probe again. For first creation without a predecessor, isolate or disable only the proven new entry, preserve evidence and report recovery needed. Never silently remove a registration to undo a failed create. A failed rollback reports the actual serving state and blocks further automatic mutation.

Each step records intent, outcome and recovery reference under a stable execution ID. After interruption, inspect actual panel state, pointer, vhost and served content before resuming or compensating. An unknown outcome must not trigger a second create or delete. Respect dependencies in apply order and compensate eligible steps in reverse order. Report partial outcomes when another service cannot safely roll back. A mixed delivery has no cross-system atomicity guarantee.

### Route behavior

- **Static** serves files and directory indexes, with a real 404 for missing resources. Convert the two Portal redirects to exact typed 301 rules. A bundled `_redirects` file is never interpreted as arbitrary Apache configuration.
- **SPA** serves existing files first and falls back to `index.html` only for declared browser navigation routes. Exclude APIs, asset prefixes, missing file requests and reserved paths. Test a deep link and a missing script separately. Exercise a disposable SPA fixture and the producer-owned Armorial case in v1.
- Use [Apache directory handling](https://httpd.apache.org/docs/2.4/mod/mod_dir.html), [controlled rewrite rules](https://httpd.apache.org/docs/2.4/rewrite/flags.html) and [name-based vhost matching](https://httpd.apache.org/docs/2.4/vhosts/name-based.html). Disable directory listing, content negotiation surprises, executable handlers and release-supplied overrides. Block an incompatible existing rewrite or proxy rule instead of overwriting it.

## 6. Optional TLS and the operator workflow

HTTP-only sites are supported. Operators may select an existing panel certificate or provide their own PEM chain and key in Cupbearer-WebUI. Automatic issuance, ACME renewal and DNS management are deferred. Only protected storage on the target and restricted local recovery backups may persist private keys. There is no central certificate vault.

| Mode | Behavior |
| --- | --- |
| `http` | Create an HTTP-only site. Reject HTTPS redirect. Omission on adoption or later updates preserves existing TLS. Disabling existing TLS requires an explicit authorized change and a recovery plan. |
| `existing` | Resolve a target-local panel certificate by opaque reference and confirm the expected public fingerprint, names, dates and trust before activation. Do not expose its key. |
| `uploaded` | An authorized operator supplies the full chain and matching private key once per installation or rotation. Bind the action to a target, site and expected baseline. The plugin installs it through the panel. A delivery may reference the resulting target-local binding. Only public metadata and opaque references leave the target after installation. |

1. **Review.** The site view shows the domains, current binding, public fingerprint, issuer, expiry, redirect state and target. Let the operator select an existing certificate or provide PEM files or paste PEM. Show the proposed names and fingerprint before submission. Reject mismatched keys, malformed or incomplete chains, invalid dates, untrusted issuers under the target trust policy, unsupported encrypted keys and missing subject alternative names. Support explicit target-local private CA trust. Never disable certificate verification to accommodate a LAN.
2. **Forward once.** Authenticate the operator and check action scope and CSRF protection. Require secure administrative transport independent of the site's HTTP mode. Use verified TLS across hosts and an authenticated local channel on the target. Limit body sizes, disable request-body logging, buffering to disk, caching, telemetry, redirects and automatic retries across the proxy chain. Stream the payload through the WebUI backend and Cupbearer to the local plugin over a private pipe or standard input. Never use arguments, environment variables, URLs, delivery manifests, persistent queues, browser storage or general-purpose audit payloads. Clear form contents and release buffers after submission. Return sanitized errors without raw subprocess output.
3. **Install.** Lock the site and certificate operations. Recheck identity, domain coverage and expected fingerprint. Independently back up the old binding and affected configuration in restricted target-local recovery storage. Validate [chain and key pairing](https://pkg.go.dev/crypto/tls#X509KeyPair) and [host coverage](https://pkg.go.dev/crypto/x509#Certificate.VerifyHostname) on the target. Use a panel adapter proven to protect keys throughout installation, including temporary copies and error cleanup. Block unsupported handling. Check whether the old certificate is shared or externally renewed and prevent collateral changes.
4. **Confirm.** Test the live [Apache TLS configuration](https://httpd.apache.org/docs/2.4/mod/mod_ssl.html) for every bound name with SNI, expected chain and fingerprint. Only then enable a requested HTTPS redirect. Check host, path, query and absence of loops. When removing TLS, disable the redirect first. A domain addition to an HTTPS site requires coverage before cutover. Never silently downgrade after failure. Restore and verify the previous binding on failure.
5. **Recover and rotate.** After a lost response, query the operation ID and public fingerprint. If no installation can be proved, request a new submission. Never replay stored private bytes from WebUI. A new HTTPS site without a usable binding must remain pending until a safe install is possible. An expired or rotated certificate invalidates a pending plan pinned to the previous certificate. If the panel needs an entry first, create it in isolation under the approved plan. Show expiry warnings and a replacement action. Keep restricted key backups separate from downloadable snapshots and general retention. Follow [OWASP guidance on secret handling](https://cheatsheetseries.owasp.org/cheatsheets/Secrets_Management_Cheat_Sheet.html).

## 7. Retirement and removal

1. Preview the exact site, ID, names, current binding, consumers, traffic impact, files and panel side effects. Verify there are no remaining required dependents or unsafe shared resources. Require an explicit retirement intent, fresh operator approval and a target policy allowing removal.
2. Under lock, revalidate the ownership record and live identity. Inventory every path the tested panel version can affect, including prefix-matched logs, shared certificates, custom includes, backups and bindings. Capture a verified recovery set and prove that protected data will remain available. Block before mutation if the affected set is uncertain, the provider cannot preserve required data, or backups cannot be restored.
3. Call the version-specific registration removal operation with site root, database and FTP deletion disabled. Never directly delete panel database rows. Preserve content, prior releases, user data, protected logs and certificates. Data purge is outside v1. Verify registration absence, domain release, protected data integrity, valid configuration and unaffected neighboring sites. A successful panel response is insufficient.
4. Record a retirement marker with the old identity and outcome. Replays are no-ops only when the recorded retirement and actual absence agree. Never delete a newly created site reusing the same name. If removal partially succeeded, reconcile surviving state and require a reviewed restore or re-registration plan when identity cannot be recovered automatically.

## 8. Implementation order and release criteria

| Stage | Work and exit condition |
| --- | --- |
| 1. Provider proof | Build a disposable Apache fixture for each panel family. Record panel build, plugin revision, server modules, supported actions and side effects. Prove isolated creation, root switching, regeneration, PEM handling and removal with sentinel files. Keep any unproved capability disabled. |
| 2. Contracts and Grail | Add versioned schemas, examples, validators, compatibility fixtures and error registration. Test site-only, mixed and retirement deliveries at the origin, mirror and receiver. Confirm old service deliveries retain their signed bytes and execution behavior. |
| 3. Guard and Cupbearer | Implement the typed local operations, authorization boundary, protected state, immutable staging, verified cutover, rollback, crash reconciliation and explicit retirement. Validate against both real providers and failing test doubles. |
| 4. Cupbearer-WebUI | Add website inventory and diffs, approval, certificate upload and selection, verification results, recovery and retirement. Require the same permission on server actions and UI controls. Record operator, plan, action, timestamp and result without secrets. |
| 5. Portal pilot | Add the recipe, target binding, registration and environment entry. Exercise a disposable hostname with the real Portal build. Gate production enablement on the matching panel build and passing evidence. |
| 6. Producer pilot | Declare the website in SDKHandler's manifest and use an authorized disposable binding. Exercise direct publishing and adoption separately from the Portal archive tests. Keep SDKHandler source and Armorial's build flow unchanged. |

### Required tests

| Case | Pass condition |
| --- | --- |
| Compose and retry | A real static build and Linux service share one delivery. The site waits for its dependency. Mirror delay, duplicate event, previous signed bytes and a settings-only revision produce no accidental rebuild or downgrade. A legacy participant cannot deploy just the backend. |
| Policy and takeover | Auto-create, publish and modify on an allowed target. Reject unlisted names, roots or actions, a forged content-only classification, ownership drift, ID reuse and conflicting sites. Ordinary CI cannot approve adoption or retirement, even after a plan change. |
| Adoption | A read-only comparison leaves panel files and serving state unchanged. Refuse an incompatible site. Demonstrate backup restoration after an approved adoption and failed first cutover. |
| Apache and content | Exercise Portal home, localized pages, status JSON, two 301 targets, a real hashed asset, a prior cached asset and missing files. Test SPA navigation and API exclusions separately. Verify aliases, unrelated vhosts and panel regeneration. Reject unsafe archives before activation. |
| Upgrade and recovery | Switch A to B, force content verification failure, restore A offline. Repeat with an invalid configuration, interrupted pointer change, failed reload, insufficient disk, concurrent update and interrupted first creation. Confirm no duplicate mutations. |
| Producer binding | Compose one SDKHandler service and one Armorial site from the same manifest. Validate that a bare `static_assets` field does nothing. Refuse an arbitrary root, conflicting writer, mismatched output or unapproved adoption. A first build can become ready without a second service deployment. |
| Independent builds | Publish A then B via the unchanged producer. Verify Apache serves B, the configuration is unchanged and no second release is created. Simulate a missing output during publication, an invalid configuration file and a failed build. Report actual availability without reverting content or conflating build health with site health. |
| Producer isolation | Test deep links, injected routes, JSON, real assets, API exclusions and ignored overrides. Verify configuration rollback and approved site removal preserve all producer files and its running service. Block an orphaning producer retirement. |
| Certificates | HTTP-only works. Bind an existing certificate, upload and rotate a test pair through WebUI, verify SNI and redirects, reject expired, mismatched and wrong-host input. Simulate loss of response and failure after installation. Confirm old TLS survives. Search process arguments, logs, temporary files, history, snapshots and browser storage for a unique test key marker. Only approved target storage may contain it. |
| Removal | Omission does nothing. Test blocked retirement with a dependent, shared resource, unsafe log cleanup or missing backup. On a safe owned fixture, remove only the registration, confirm all protected sentinels survive, then replay after name reuse. |
| Operator experience | A user can identify the exact site and version, understand why a change is blocked, inspect the scope of a pending approval, replace a certificate and distinguish successful rollback from manual recovery. No action appears available solely because Go projects are supported. |

### Research verification and remaining work

A local, unprivileged Fedora Apache 2.4.71 instance served a copy of MatchCore-Portal's existing built output with a temporary test certificate. The configuration passed syntax validation. Loopback probes checked HTTPS home and Chinese pages against the original files, exact status JSON and hashed CSS, both legacy 301 destinations and their localized landing pages, 404 responses for absent assets and a path outside the served root, and HTTP redirection. Replacing the active symlink with a candidate and then restoring it served the expected bytes each time without a reload.

This experiment covered Apache behavior only, using an existing build and a synthetic candidate. The installed panel and SDKHandler binding in §3 were inspected read-only. The producer declaration, end-to-end Grail delivery, real panel writes, UI upload, certificate rotation, adoption, safe retirement and recovery still require implementation and acceptance testing. Record the exact tested build of each panel family before claiming compatibility.
