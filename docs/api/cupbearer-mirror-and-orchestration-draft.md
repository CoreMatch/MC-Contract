# Cupbearer public mirror and administration specification

Status: Draft for owner review. Section 7 records decisions needed to set the first release scope.

## 1. Goal

Cupbearer offers a public mirror website when its deployer enables it. Visitors can browse the published collection, see its freshness and download files. Mirror operators manage publication and synchronization in a private administration area. Service operators use a private orchestration area to inspect and change managed services.

The public website can be deployed without an orchestration instance. Operators can use either administration area with the public website disabled. A disabled or unavailable capability has a clear state in the relevant area. A failed deployment does not prevent visitors from downloading artifacts from a healthy mirror.

## 2. Current baseline

| Surface | Implemented in the current main checkouts | Gap addressed by this draft |
| --- | --- | --- |
| Distribution node | Cupbearer can run an origin or a downstream mirror standalone or alongside its deployment listener. Grail publishes signed releases to the origin. Mirrors pull from their immediate parent, verify origin signatures and apply channel subscription rules. `node.public` allows anonymous `release` reads. The canonical download serves local bytes or follows the existing redirect policy. | Anonymous visitors lack a public catalogue, browse pages and a human-readable freshness view. |
| Mirror operations | Cupbearer-WebUI shows node role and upstream host and can inspect projects, versions and local resource availability. An authorized origin operator can withdraw or restore a release and start or cancel its removal grace period. The node API and CLI can register and remove direct downstream nodes. Mirror upstream and subscription settings are YAML-backed. Periodic sync runs in the distribution process and reports outcomes in its logs. | Operators lack a dedicated mirror area, durable sync history and browser workflows for routine mirror operations. |
| Service orchestration | Cupbearer and Cupbearer-WebUI already expose discovery and import, manifest validation, preflight, service status, runs, deployment, rollback, release-channel control and container triggers. Bootstrap has its own first-run flow. | Operators need a stable entry point and a coherent flow from service state through a proposed change to its verified outcome. |
| Access | Distribution has channel read/publish credentials, downstream identity and origin-admin authorization. WebUI sessions use the deploy token for login today and the WebUI proxies deployment calls. Origin version maintenance also requires the origin-admin credential. | The public surface and both classes of administrative operation need explicit access boundaries. |

The current wire contracts are [Grail distribution](openapi/grail.yaml), [Cupbearer](openapi/ha-cupbearer.yaml) and [Cupbearer-WebUI](openapi/cupbearer-webui.yaml). The [bare-metal runtime draft](cupbearer-bare-metal-runtime-draft.md) covers run recovery and protected state. The Grail–Cupbearer delivery design covers signed delivery envelopes, target-side policy and topology planning. A panel action may advertise a planned capability only after the connected backend supports its contract.

## 3. Public mirror website

- The deployer explicitly enables the website. Deployments that omit the setting gain no public page or anonymous access. Enabling the site authorizes only the selected public collection. An existing `node.public` setting continues to control anonymous Grail reads under the current contract.
- The website has a browsable home, collection and entry pages with stable, shareable URLs. Visitors can find available collections, drill down to downloadable entries, and see applicable size, checksum, publication or sync time, and availability. List views are bounded. Empty collections, missing entries and an unavailable catalogue have distinct outcomes. The site shows the download or configuration instructions that apply to the entry.
- Pages are driven by the eligible public dataset on the connected source. For Grail, project discovery is derived from eligible `release` records rather than every project in the keyring, and availability comes from the verified local version record and blob state. `candidate` and `ci` never appear in anonymous pages, their data responses or any public export. Withdrawn releases are excluded from normal public browsing. Grace periods and externally hosted or upstream-only resources, if listed, are clearly marked. A redirect is labelled as upstream and never counted as local availability. Existing canonical Grail paths and their response semantics continue to work.
- The public freshness view shows the latest completed successful update and a coarse state such as current, stale or not yet synchronized. A failed refresh preserves the previous usable catalogue and indicates its age. First synchronization and partial synchronization are distinguishable from a fully available local mirror. Internal hostnames, paths, credentials, diagnostics and private project counts stay inside administration.
- The public service exposes only read operations. The deployment or reverse proxy can expose it without passing through admin, deployment, node registration, sync or publishing routes. Public paths are resolved against explicit export metadata or an approved export root. Directory listing and file access must have the same publication scope. CDN and proxy caching must respect disablement and publication changes within a documented freshness window.

## 4. Mirror administration

An operator can open the mirror administration area directly and see which node or sources they are managing, the effective public exposure, storage availability, sync freshness and actionable failures.

| Workflow | Required behavior |
| --- | --- |
| Inspect catalogue | Browse projects or mirror collections, inspect entries and identify local files, upstream-only entries and transfer failures. Grail origin and mirror expose role-appropriate actions. |
| Inspect synchronization | Show configured sources, effective schedule and subscription policy, latest attempt, last complete success, progress, outcome and recent run history. Protected detail identifies failed transfers and distinguishes authentication, verification, connectivity and storage errors. History survives a service restart. |
| Trigger or retry synchronization | An authorized operator can request a sync and open its run record. Manual and periodic requests share the same execution path and exclude overlapping writes for the same source. Repeated clicks return the active run or a clear conflict. A retry resumes using durable verified state. A failed sync leaves the last usable catalogue accessible. |
| Manage mirror policy | An authorized operator can inspect the effective source, schedule, subscription and public exposure. Where policy is editable in the selected release, validate and preview changes, show the expected effect on storage and publication and retain the previous policy if apply fails. Each setting has a single authoritative owner, with managed and externally supplied settings identified. |
| Maintain origin releases | Preserve the existing authorized withdraw, restore and grace-period workflows. A downstream mirror can show the resulting state and sync lag. Only the origin can change the signed release state. |
| Manage direct downstream nodes | Where enabled, display the directly registered nodes, their authorized channel scope and credential state. Reuse the existing registration and revocation semantics. A node operator can manage its own children. Show issuance material only through the authorized handoff and omit it from later reads, logs and audits. |

The distribution service owns policies that it applies, verified distribution data and sync records. The web component reads live capability and state from the connected service. It does not run a parallel poller or derive authoritative run results from UI state. Mutations record the authenticated operator, scope, target, requested action and resulting run or outcome.

## 5. Service orchestration administration

- The service overview shows declared and observed state, effective version or image digest, target, runtime manager, health, and the last relevant run. It makes clear when a status is stale, unsupported or unavailable. Discovery and import require explicit selection and review before a new project is taken under management.
- Service operators select targets and versions, inspect the dependency-aware plan or existing dry run, and see blockers, interruption, recovery points and affected services before applying the change. The UI shows the actual effect of release-channel selection on eligible Grail deployments and the existing container update workflow. Any approval required by the target environment is bound to the plan and its inputs.
- Deployment, rollback and later topology operations use Cupbearer APIs and their backend authorization. The UI attaches to the server-side run ID, shows per-target steps, health evidence, failure and recovery outcome, and can reopen a run after browser or service restart. An interrupted run remains distinct from a completed failure. Retry and recovery actions appear only when the backend reports them as allowed.
- When signed-delivery planning is available, the area can show registered deliveries, artifact readiness, plan diffs, policy disposition, approval and apply results. Topology changes follow the delivery design's target-side policy. A topology editor, if in scope, uses the same preview, approval and reconciliation path, and an explicit retire operation preserves data under the existing design.
- Operators can navigate from a service's deployed artifact identity to its distribution record if authorized for both. They can still inspect the deployed identity with orchestration access alone. Public download requests have no orchestration side effects.

## 6. Access, compatibility and acceptance

The public website requires no sign-in. Administrative permissions are checked by the server at action time. Origin-admin and deploy credentials authorize their respective backend actions. Public browser state carries no administrative credential. If the owner selects role separation, the role matrix must also be enforced on direct API calls, with independent mirror and orchestration authorization and an explicit combined administrator assignment. The two areas must handle a missing connected capability explicitly and independently.

Preserve Grail CLI publishing, authenticated multi-tier synchronization and existing artifact and deploy clients. Keep current endpoint semantics. New JSON API operations need their auth level, response schema and stable error codes in the appropriate OpenAPI contract and registry before implementation. Public HTML and artifact bytes use standard HTTP responses. This draft defines behavior and does not assign wire routes or change schemas.

| Scenario | Acceptance criterion |
| --- | --- |
| Existing installation | Upgrade a private origin, an existing `node.public` origin and a downstream mirror. Existing CLI operations and authorization still work. No website is published by the upgrade alone. |
| Public installation | Enable the site on a configured node with orchestration disabled. An anonymous visitor browses, sees source freshness and retrieves a published file with the advertised bytes and checksum. Disabling the site removes access to its pages and public-only exports. |
| Private metadata | A public visitor cannot discover private channels, credential material, internal paths or operator APIs through pages, queries, downloads, redirects or public cache responses. |
| Sync failure and recovery | Interrupt a refresh or supply an invalid signed update. The last usable catalogue remains readable. The admin area shows the failed attempt and last success separately. After recovery, a scheduled or manual run completes and its outcome is visible after restart. |
| Role and node boundaries | Administrative calls require the selected authorization even when made directly. A mirror cannot change origin-signed state. A public reverse proxy exposes no administrative action. |
| Service run | On a supported instance, inspect a service, preview an update, apply it and reopen its run after a browser reload. Exercise a failure and an eligible rollback. The result shows the actual effective version and health. |
| Scope-specific behavior | Exercise the selected source types, download protocols, permission model and topology workflows against their dedicated end-to-end cases. |

## 7. Owner decisions for the first release

| Decision | Recommended baseline | Consequence of a broader scope |
| --- | --- | --- |
| Mirror sources | Cupbearer/Grail release artifacts. Reuse the signed store and tiered synchronization. | Third-party mirrors need their own upstream source, file tree, synchronization strategy, publication handoff, and operator views. The public website can host both under separately identified collections if selected. |
| Download protocols | HTTPS browsing and downloads. | Public read-only rsync requires its own opt-in exposure, selected modules and a dedicated public export. Inbound rsync synchronization is a separate source capability. |
| Administration deployment and permissions | Reuse Cupbearer-WebUI with independent mirror and orchestration entry points and permissions. Deploy the public surface independently. | Independent admin deployments need separate service/session configuration. A shared admin role can use a simpler login but grants both operational domains to the same identity. |
| Orchestration scope | Integrate current operations and expose approval-based topology plans as the delivery backend becomes available. | Editing service declarations, dependencies and retirement from the UI requires a declared configuration owner, revision checks and a workflow that persists changes through the target environment's plan pipeline. |
