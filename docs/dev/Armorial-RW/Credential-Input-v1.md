# Java agent credential input v1

> **Status note · 2026-12-20.** SamuelClient v0.4.0 is the released provider and constructs this local frame in its `armorial-rw` launch mode. The standalone launcher and the Arena provider mentioned below are withdrawn or retired ([Standalone-Login-v1](Standalone-Login-v1.md), [Arena launch](../Cascade/RW-Arena-Lobby-Draft.md)); the provider boundary and frame remain unchanged.

**Local API v1 · 2026-12-17.** Part of the [Gyllir draft](Specification-Draft.md#pre-launch-verification). The [JSON Schema](credential-input-v1.schema.json) describes the credential object. The Linux build 176 injector implements this input in its `armorial-rw` startup mode.

## Provider boundary

The online startup path takes a credential source. Every source yields exactly one launch credential for one selected RW profile. The agent owns online validation, connection approvals and game hooks. The provider owns obtaining the credential. No launcher identity, window, port, callback, login method or parent process lifetime is part of the API.

Illustrative Java 8 interface inside the agent, with the value types defined below.

```java
interface CredentialSource {
    LaunchCredential acquire(LaunchContext context) throws IOException;
}
```

- `LaunchContext` holds the independently configured HTTPS API root, expected issuer from trusted metadata, detected game build and a cancellation deadline. The provider cannot change the authority. Select a built-in provider explicitly. Never load code named in a credential.
- `LaunchCredential` contains the fields below. Keep the RW token private in memory and redact diagnostics. Discard the agent copy when the process exits. The launcher alone owns the cached copy and refresh secret.
- The first provider reads a private input stream. A launcher, CLI or test harness may write it and exit. A later browser provider can return the same value directly in memory. How users authenticate and choose a profile stays outside this contract.

## First provider

Select the new startup mode explicitly. Keep the existing agent argument forms for configuration files and Arena v1 separate. The agent argument is `-javaagent:/path/to/rw-mod-injector.jar=armorial-rw=/path/to/rw.properties`. The public properties file contains `api_root=https://rw.example.invalid` and `credential_input=stdin`. Use the pinned desktop Linux build 176 JVM and game JAR. The shipped stream provider uses the Linux descriptor table to verify that stdin is an anonymous pipe. Credentials never appear in JVM arguments, system properties, environment variables, agent configuration, logs or URLs. A launcher may retain them in its protected credential store.

Supply standard input as a private anonymous pipe owned by the launching process. Write a four-byte unsigned big-endian length, then exactly that many UTF-8 JSON bytes and close the writer. The length excludes the prefix. Use a single frame of 1–4096 bytes. Reject a terminal, partial input, timeout, duplicate keys, malformed UTF-8, extra fields, unsupported version or trailing bytes. Bound the read including EOF to five seconds once the stream provider starts. A browser provider would have its own interaction deadline.

Synthetic example, unusable for login.

```json
{
  "v": 1,
  "type": "rw.launch",
  "issuer": "rw.example",
  "profile_id": "8cf010c2436048fe8dfbec74b0b3866e",
  "launch_id": "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8",
  "rw_token": "ICEiIyQlJicoKSorLC0uLzAxMjM0NTY3ODk6Ozw9Pj8"
}
```

| Field | Contract |
| --- | --- |
| `v`, `type` | Integer 1 and literal `rw.launch`. The local API version is independent of game protocol versions. |
| `issuer` | Opaque identifier from the selected satellite. Compare exactly with trusted metadata. Never dereference this value. |
| `profile_id` | Nonzero compact UUID returned by profile selection. The service supplies the canonical name during validation. |
| `launch_id` | Fresh correlation value from the satellite for this process only. No authorization value by itself. |
| `rw_token` | RW profile login bearer issued by the satellite. It can outlive this launch. Both opaque fields encode independent 32-byte random values using canonical unpadded base64url. |

## Mapping from the satellite API

The [player authentication OpenAPI](../../api/openapi/armorial-rw-business.yaml) defines all HTTP shapes. The standalone launcher and the [Arena provider](Specification-Draft.md#automatic-arena-launch) construct the same local frame. The launcher finishes account authentication and selects one profile before requesting a launch. Passwords, factor values, pending challenges, account sessions and refresh secrets stay outside the agent. A provider must discard a pending handoff if its account or selected profile changes. The satellite checks the credential type even if an incorrectly supplied value has the expected length.

| Source | Frame |
| --- | --- |
| Local constants | `v = 1`, `type = rw.launch` |
| Successful `POST /v1/auth/launch` | Copy `data.issuer`, `data.launch_id` and `data.selected_profile.id` into `issuer`, `launch_id` and `profile_id`. |
| Bearer used for that launch | Copy the matching cached or freshly issued `data.rw_token` from exchange or refresh. The launch response contains no secret. |

Send one frame per process. The initial draft's single-use `ticket` field is retired. Never accept a ticket, an Armorial token or a launcher refresh credential as an alias. This revision stays within the unimplemented draft. The installed Arena transport retains its separate bootstrap.

## Online validation

1. The provider obtains a new launch ID before spawning the game. It checks the profile and issuer against the token record and the intended account. No launcher login is needed inside the Java agent.
2. During `premain`, parse the frame and compare the trusted issuer. Send `POST /v1/auth/validate` to the independently configured HTTPS root with `Authorization: Bearer <rw_token>`. The JSON body contains only `issuer`, `profile_id`, `launch_id` and the locally detected `game_version`.
3. Check the response status, success envelope, issuer, launch, game version, selected profile ID and expiry. Take the canonical name from the service. Require a positive online response, [isolated profile preferences](#isolated-profile-preferences) and valid hooks before RW main runs. Failure stops online startup. On success the agent emits a fixed readiness line, `[RW-Mod-Injector] Armorial RW ready.`, before game main. Observing this line is optional for external providers. Do not follow redirects, refresh in the agent or silently change modes.
4. Send the same bearer only to the trusted satellite for `POST /v1/session/join` on each eligible connection. Never send it to Cascade, Avalon, the directory, stock endpoints or an address in game data. Each approval needs its own socket challenge. Repeated validation cannot extend the login or approve a socket.
5. Discard the in-memory credential at normal exit. Do not invalidate a reusable login merely because a process ended. A failed handoff may revoke the specific launch through the provider. An intentional credential logout invalidates the login.

## Isolated profile preferences

**Target behavior for the next agent build.** Keep the v1 launch frame and validation response unchanged. All credential providers use the same sequence.

1. During `premain`, finish the online validation above before touching preferences. Take the canonical name and UUID from `data.selected_profile`. Never accept a locally supplied replacement identity.
2. Select an isolated preferences file per installation, trusted issuer and selected profile ID. Keep the path stable across renames. On first use inherit ordinary settings and key bindings from the installation when available. A clean installation may start from defaults. Direct both RW reads and subsequent saves to the isolated file, including after a crash or profile switch. Never swap out the Original file, even temporarily.
3. Check the RW `[settings]` fields `lastNetworkPlayerName` and `networkClientId`. Write the canonical name and the same 128-bit profile UUID in lowercase hyphenated form. Preserve unrelated preferences and key bindings. Apply the native escaping rules. If values already match, avoid rewriting. Otherwise update atomically and verify by reading back. Stop before readiness and game main on validation, parsing, isolation or write failure.
4. Install the build-specific settings hooks before readiness. Ensure the engine uses the selected values after loading, on save and when computing its first registration digest. Keep `networkClientIdMachineKey` handling local. A machine change must not cause a new random client UUID for this online profile. Leave `networkServerId` under stock server control. Never write credentials to preferences or send machine keys to the issuer.
5. Signal readiness and let RW main proceed. The native client ID remains an input to the game's registration digest. Only a successful connection proof authorizes the server's verified identity projection.

Apply the [online profile startup rules](Online-Lobbies-and-Invitations.md#online-profile-startup) before readiness. The online nickname is read-only. Require an owner rename for a legacy name that cannot round-trip through build 176. Keep the same profile ID and leave Original untouched.

An isolated Linux build 176 test used synthetic preferences and the bundled JVM. The engine loaded the supplied name and UUID. Calling `j.ad.Z()` with a stale machine key replaced the UUID, while the matching-key case preserved it. This checks engine behavior only. Agent acceptance must additionally cover the running game.

## Conformance cases

| Case | Enforcement |
| --- | --- |
| Missing `rw_token`, legacy `ticket`, or extra `client_token`, `token_id`, `password`, `core_uuid`, `access_token`, `account_token`, `challenge_token`, callback URL or provider class | Schema rejects the frame. |
| Second frame, duplicate key, zero length or incomplete prefix | Stream reader rejects before validation. |
| Account credential substituted for the profile bearer | A malformed value fails local parsing. A syntactically valid substitution fails online validation before game main. |
| Same profile and game build launched by two different providers | Both use the six fields above. Each has its own launch ID. Neither requires an additional provider field or a live callback. |
| Correct shape but different issuer | Agent rejects before transmitting the token. |
| Profile P bearer with sibling Q, unrelated launch, wrong build, disabled profile or rotated token | Satellite refuses validation. No fallback to the default profile. |
| Same bearer in two sequential launches | Each provider invocation allocates a distinct launch ID. Prior challenges and transfers stay bound to the original launch. |
| External provider exits after writing | The agent can list, join and reconnect until expiry or revocation. |
| Future browser provider returns the same object | Identical validation and join behavior without a pipe. |
| Original launch after normal exit or a crash | Original preferences remain byte-identical after online use. Original launch retains the previous identity. |
| First use, rename, switch from P to Q and back, or change machine | Before readiness verify the selected name and UUID. At first connection verify native digest inputs, displayed name, server registration and roster. Preserve unrelated settings and keep profiles isolated. |
| Invalid validation response, corrupt or unwritable profile preferences, or unavailable hook | No readiness line and no RW main. A rejected validation leaves all preferences untouched. |
