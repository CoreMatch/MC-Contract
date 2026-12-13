# Cupbearer bare-metal runtime and rollback specification

Draft for owner review, 2026-12-14. The decisions in §7 are open. This draft proposes filesystem and deployment behavior for Cupbearer, its process managers, and managed services. The [published OpenAPI contract](openapi/ha-cupbearer.yaml) applies until the corresponding changes are approved and released.

## 1. Runtime directory

Each managed bare-metal deployment unit has a stable runtime directory and a stable executable path. The executable is a regular file at `<runtime-dir>/<binary-name>`. Tinyvisor and the aaPanel guard start and verify that path. The working directory, arguments, and environment come from the unit's launch configuration.

The runtime directory contains the live executable and files owned by the service, such as its configuration, templates, assets, and data. Cupbearer owns only its declared executable path inside that directory. Cupbearer keeps release directories, pointers, incoming packages, release metadata, transaction journals, rollback snapshots, and generated launch files outside it. The service owns the lifecycle and version compatibility of its other files, including application and database migrations. Services that ship read-only assets with their binary may embed those assets at build time.

The proposed deployment unit is one executable. Container image rollout, plugin installation, static site publishing, and topology changes have their own deployment contracts.

## 2. History and staging

- The deploying Cupbearer instance keeps immutable executable bytes and deployment history in Cupbearer-owned storage outside every managed runtime directory. History identifies the deployment target, project, artifact version, platform, and verified digest. Reusing a version label with different bytes must never silently change the meaning of a rollback target.
- A deployment stores and verifies the candidate and confirms the currently installed executable is recoverable before replacing it. The first deployment of a new unit records an empty baseline. Adoption of an existing unit records the verified running baseline with its provenance before any replacement.
- Rollback uses locally retained bytes and can run with the artifact origin offline. Status and eligible rollback targets derive from the local deployment history and verification of the installed executable. A copy in a distribution cache with its own eviction policy is insufficient to establish rollback availability.
- Cupbearer stages the replacement outside the runtime directory, on the destination filesystem. Preflight checks that an atomic rename is possible and that there is space and permission to stage both deployment and recovery. Cupbearer may use a separate, Cupbearer-owned staging path when history is on another filesystem.
- Retention protects the active executable and the artifacts needed to recover an unfinished transaction. Pruning runs after a verified outcome and only affects Cupbearer-owned storage. The default number of completed historical versions is pending D2.

## 3. Deploy and rollback

1. Lock the deployment target and verify that the live executable and launch configuration match the baseline. Unexpected filesystem or manager state blocks mutation and is reported as drift. Preflight and dry run report the proposed target, live path, and rollback availability.
2. Persist the intended change and the prior verified baseline. Prepare the candidate with the ownership, mode, and executable attributes required for launch. Atomically replace the stable executable path using the staged file. An interruption must leave a complete old or new executable at that path. If the installed digest already matches and the running process passes verification, record a no-op. If only the process needs recovery, restart and verify it without rewriting the executable.
3. Restart through the registered manager. Verify the running process against the intended executable path and digest, then run the configured health and smoke checks. Record the version as active only after verification. A failed start or verification records the failed version and follows the configured automatic rollback policy. When that policy calls for recovery, restore the previous verified executable, restart it, and verify it. On a first deployment without a baseline, report that binary rollback is unavailable.
4. Operator-requested rollback selects a retained version, defaulting to the previous verified version when no target is given. It verifies the selected bytes, atomically restores them to the same path, and performs the same restart and verification. A missing or corrupt target stops the operation before mutation. The behavior after a manual rollback fails verification is pending D4.
5. After a Cupbearer restart, reconcile incomplete transactions against the journal, live executable digest, and process state before accepting another deployment for that target. An unexpected digest or failed recovery is reported explicitly. The run record distinguishes the requested version, the installed executable, and the verified running version when they differ.

An ordinary deploy or rollback may replace the executable and restart the unit. It preserves service-owned files and the registered launch configuration. Changes to runtime paths, launch parameters, or non-executable files belong to an explicit topology or service-owned operation. A project that currently relies on `hooks.after_file_update` to change service files must move that behavior to its service-owned lifecycle before adopting this layout.

## 4. Existing deployments

Migration from `current` and `releases/` is a distinct operation. For each target, confirm the actual executable and working directory, record the live binary and eligible historical binaries in Cupbearer history, and verify which service-owned files and relative paths the process needs. Reconfigure the manager to use the stable path, then verify startup, health, and the rollback target. Keep the old launch target available until this verification succeeds. Clear obsolete layout files from the runtime directory only after identifying their ownership and verifying that live references and recovery no longer depend on them. The rollout policy for existing projects is pending D1.

Samuel Portal is the motivating example. Its observed Portal layout was `current/app/portal` with service assets alongside the binary, while the install root held upload archives, historical releases, switch snapshots, and PyBot files. A migration must validate the Portal asset paths and identify the PyBot launch unit separately. A Portal rollback restores the Portal binary. Services that require coordinated rollback with a companion executable are covered by the decision in D3.

## 5. Contract compatibility

The proposal reuses existing deploy, status, preflight, and rollback operations. The current OpenAPI descriptions still specify a version directory and `current` symlink. Once decisions are approved, update the manifest contract and the relevant OpenAPI descriptions for the new layout, including status and failure handling. Confirm compatibility with the WebUI and both manager adapters before rollout. This draft introduces no live API or manifest changes.

## 6. Acceptance criteria

| Scenario | Required result |
| --- | --- |
| Upgrade and manual rollback | The same regular executable path runs the expected digest after each operation. The runtime directory contains no Cupbearer history, links, upload packages, or launch wrappers. Fixture configuration, assets, and data are identical before and after each operation. |
| Restart or health/smoke failure | The configured automatic recovery restores the previous verified binary when available. Failed recovery and first deployment without a rollback target are distinguishable. |
| Offline or corrupt history | Rollback succeeds while the artifact origin is offline when the selected local bytes are valid. A missing or corrupt target fails before mutation. |
| Interruption and concurrent requests | Interrupt at staging, replacement, restart, and verification boundaries. On recovery, reconcile the actual file and process without overwriting the only recoverable copy. Concurrent operations on the same target do not interleave. |
| Separate filesystems | Replacement uses verified staging on the destination filesystem outside the runtime directory. Preflight blocks when the target cannot support that arrangement. |
| Legacy adoption | Exercise Tinyvisor and aaPanel. The stable path launches a verified process, retained history supports rollback, and service-owned paths and files survive cleanup. |

## 7. Owner decisions

| ID | Question | Proposed decision |
| --- | --- | --- |
| D1 | How do existing installations move to the mandatory flat layout? | Make it the default for new deployments. Migrate existing targets individually through an explicit operation, keeping the legacy deployment path available during the migration window. |
| D2 | How many verified historical executables are kept locally per target? | Keep one previous verified version in addition to the active version by default. Permit a higher per-target retention limit. |
| D3 | Can one deployment unit own more than one executable that must be upgraded and rolled back together? | Keep one executable per unit. A companion such as PyBot has its own deployment unit or is packaged with its service. Add grouped deployment only if a confirmed dependency needs it. |
| D4 | What happens when a manual rollback installs its target and that target then fails verification? | Attempt to restore and verify the version that was running before the rollback. Record the rollback request as failed and report the recovery result separately. |
