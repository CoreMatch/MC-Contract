# Cupbearer bare-metal runtime and rollback specification

Specification, 2026-12-14. Section 8 records the owner decisions. The [published OpenAPI contract](openapi/ha-cupbearer.yaml) applies until the corresponding changes are released.

## 1. Runtime directory

Each managed bare-metal deployment unit has a stable runtime directory and a stable executable path. The executable is a regular file at `<runtime-dir>/<binary-name>`. Tinyvisor and the aaPanel guard start and verify that path. The working directory, arguments, and environment come from the unit's launch configuration.

The runtime directory contains the live executable and files owned by the service, such as its configuration, templates, assets, and data. Cupbearer owns only its declared executable path inside that directory. Cupbearer keeps release directories, pointers, incoming packages, release metadata, transaction journals, rollback snapshots, and generated launch files outside it. The service owns the lifecycle and version compatibility of its other files, including application and database migrations. Cupbearer can back up and restore explicitly declared paths during deployment recovery as specified in §3. Services that ship read-only assets with their binary may embed those assets at build time.

Each deployment unit manages exactly one executable and has its own deploy and rollback history. Container image rollout, plugin installation, static site publishing, and topology changes have their own deployment contracts.

## 2. History and staging

- The deploying Cupbearer instance keeps immutable executable bytes and deployment history in Cupbearer-owned storage outside every managed runtime directory. History identifies the deployment target, project, artifact version, platform, and verified digest. Reusing a version label with different bytes must never silently change the meaning of a rollback target.
- A deployment stores and verifies the candidate and confirms the currently installed executable is recoverable before replacing it. The first deployment of a new unit records an empty baseline. Adoption of an existing unit records the verified running baseline with its provenance before any replacement.
- Rollback uses locally retained bytes and can run with the artifact origin offline. Status and eligible rollback targets derive from the local deployment history and verification of the installed executable. A copy in a distribution cache with its own eviction policy is insufficient to establish rollback availability.
- Cupbearer stages the replacement outside the runtime directory, on the destination filesystem. Preflight checks that an atomic rename is possible and that there is space and permission to stage both deployment and recovery. Cupbearer may use a separate, Cupbearer-owned staging path when history is on another filesystem.
- Carry forward the existing fixed bare-metal policy per target. Keep the active release and at most one rollback release, preferring the former active release. With imported history and no recorded predecessor, the newest eligible historical release is the fallback. Continue to accept the legacy `keep_releases` field with the effective value fixed to two total releases. Pruning runs after a verified outcome and protects artifacts required by unfinished transactions. The separate Grail distribution policy retains two selectable releases per project and channel, with older eligible releases entering a grace period. Local rollback history follows the deployment target's active and previous releases. [Bare-metal retention](https://github.com/CoreMatch/Cupbearer/commit/ffb10f6), [Grail retention](https://github.com/CoreMatch/Cupbearer/commit/fb60b9e).

## 3. Project-declared file and directory backups

- A project may declare the files and directory trees it needs backed up before an executable update. The declaration opts those paths into deployment recovery. Preflight shows the paths and destination, validates access and available space, and requires explicit project ownership. A declared path must resolve within the target's authorized roots. Capture directory contents recursively, record missing paths and the metadata needed for restoration, and preserve symbolic links without following them outside the authorized paths.
- Complete and verify the backup before replacing the executable. Take a consistent snapshot of the declared paths. If that requires quiescing writers, the deployment plan must account for the resulting interruption. A failed or inconsistent backup blocks replacement. Keep the complete snapshot in Cupbearer-owned transaction storage outside the runtime directory until verification or recovery completes.
- If the candidate fails and automatic recovery runs, quiesce writers to the declared paths, restore the previous executable from binary history, and restore the declared paths from the transaction snapshot before starting the previous version. Restoration is limited to the declared paths. Record binary, file, and service verification outcomes. If automatic recovery is disabled or the service still fails verification after recovery, use the ordinary failed-run status and retain the snapshot. Handle a partial restore as an unfinished recovery, with enough state to retry safely.
- After acceptance succeeds, move the snapshot to a private, per-run location under `/tmp` or the project-designated temporary directory outside the runtime directory. Record its location on the run. If the move fails, keep the complete snapshot at its original location, record the cleanup failure, and allow the move to be retried. Temporary storage may be cleaned independently of Cupbearer's executable history.

## 4. Deploy and rollback

1. Lock the deployment target and verify that the live executable and launch configuration match the baseline. Unexpected filesystem or manager state blocks mutation and is reported as drift. Preflight and dry run report the proposed target, live path, and rollback availability.
2. If the installed digest already matches and the running process passes verification, record a no-op. If only the process needs recovery, restart and verify it without rewriting the executable. For a replacement, persist the intended change and the prior verified baseline and complete the declared backup. Prepare the candidate with the ownership, mode, and executable attributes required for launch. Atomically replace the stable executable path using the staged file. An interruption must leave a complete old or new executable at that path.
3. Restart through the registered manager. Verify the running process against the intended executable path and digest, then run the configured health and smoke checks. Record the version as active only after verification. A failed start or verification follows the configured automatic rollback policy and the recovery sequence in §3. On a first deployment without a baseline, report that binary rollback is unavailable.
4. Operator-requested rollback selects a retained version, defaulting to the previous verified version when no target is given. By default it verifies and restores only that executable at the stable path, then restarts and verifies the service. The operator may explicitly select a still-available snapshot taken before a deployment when its baseline matches the rollback target. Preview the paths to overwrite, verify that the snapshot belongs to the same deployment unit and matches the target baseline, and restore those paths with writers quiesced before restart. A missing or corrupt binary or explicitly selected snapshot stops the operation before mutation. A failed restart or verification follows the ordinary failed-run path.
5. After a Cupbearer restart, reconcile incomplete transactions against the journal, live executable digest, and process state before accepting another deployment for that target. An unexpected digest or failed recovery is reported explicitly. The run record distinguishes the requested version, the installed executable, and the verified running version when they differ.

An ordinary deploy or rollback uses the registered launch configuration. During an update, the service owns any application changes to non-executable files. Cupbearer may restore declared paths as part of recovery. Changes to runtime paths or launch parameters belong to an explicit topology operation. A project that currently relies on `hooks.after_file_update` to change service files must move that behavior to its service-owned lifecycle before adopting this layout.

## 5. Existing deployments

New targets use the flat layout. Freeze Cupbearer updates through the legacy `current` and `releases/` layout while existing targets are migrated individually. An existing target remains eligible for status inspection and explicit migration, and resumes regular updates after the migration verifies. For each migration, confirm the actual executable and working directory, record the live binary and eligible historical binaries in Cupbearer history, and verify which service-owned files and relative paths the process needs. Reconfigure the manager to use the stable path, then verify startup, health, and the rollback target. Keep the old launch target available until this verification succeeds. Clear obsolete layout files from the runtime directory only after identifying their ownership and verifying that live references and recovery no longer depend on them.

Samuel Portal is the motivating example. Its observed Portal layout was `current/app/portal` with service assets alongside the binary, while the install root held upload archives, historical releases, switch snapshots, and PyBot files. A migration must validate the Portal asset paths and identify the PyBot launch unit separately. Portal and PyBot each deploy and roll back their own executable.

## 6. Contract compatibility

The proposal reuses existing deploy, status, preflight, and rollback operations. The current OpenAPI descriptions still specify a version directory and `current` symlink. Once decisions are approved, update the manifest contract and the relevant OpenAPI descriptions for the new layout, including status and failure handling. Confirm compatibility with the WebUI and both manager adapters before rollout. This draft introduces no live API or manifest changes.

## 7. Acceptance criteria

| Scenario | Required result |
| --- | --- |
| Upgrade and manual rollback | The same regular executable path runs the expected digest after each operation. The runtime directory contains no Cupbearer history, links, upload packages, or launch wrappers. Fixture configuration, assets, and data are identical before and after each operation. |
| Project-declared backup | Snapshot a complete declared tree and a missing path before replacement. On acceptance, the snapshot is present in the private temporary destination. On failed deployment with automatic recovery, the previous executable and declared paths are restored before restart. Undeclared fixture paths retain their post-attempt contents. |
| Optional snapshot on manual rollback | A default rollback succeeds with no snapshot and preserves changes made after acceptance. With a matching snapshot explicitly selected, restore its declared paths before restart. An explicit selection that is missing, corrupt, or bound to another baseline fails before changing the binary or files. |
| Backup or relocation failure | An incomplete backup stops replacement. A relocation failure after acceptance leaves a complete snapshot available for a retry, with the failure visible on the run. |
| Restart or health/smoke failure | The configured automatic recovery restores the previous verified binary when available. Failed recovery and first deployment without a rollback target are distinguishable. |
| Offline or corrupt history | Rollback succeeds while the artifact origin is offline when the selected local bytes are valid. A missing or corrupt target fails before mutation. |
| Interruption and concurrent requests | Interrupt at staging, replacement, restart, and verification boundaries. On recovery, reconcile the actual file and process without overwriting the only recoverable copy. Concurrent operations on the same target do not interleave. |
| Separate filesystems | Replacement uses verified staging on the destination filesystem outside the runtime directory. Preflight blocks when the target cannot support that arrangement. |
| Legacy adoption | Exercise Tinyvisor and aaPanel. A regular update is blocked before migration. After explicit migration, the stable path launches a verified process, retained history supports rollback, and service-owned paths and files survive cleanup. |

## 8. Owner decisions

| ID | Topic | Decision |
| --- | --- | --- |
| D1 | Legacy migration | Explicit migration per target. Freeze legacy-layout updates until the target migrates. |
| D2 | Binary retention | Carry forward the verified existing policy of the active release plus at most one rollback release per target. |
| D3 | Deployment unit | One executable per unit. Units deploy and roll back independently. |
| D4 | Declared paths | Take a complete pre-update backup of project-declared files and directories. Move the backup to `/tmp` or the project's temporary directory after acceptance. A failure that remains after recovery follows ordinary failure handling. |
| D5 | Manual rollback after acceptance | Restore only the executable by default. The operator may explicitly select a still-available snapshot to restore the declared files and directories. |
