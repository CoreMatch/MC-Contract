# First-Release Competition Acceptance Fixtures

Contract-first acceptance examples for the approved first-release plugin
decisions (`docs/dev/Cascade/Cascade-Avalon-Plugin-Spec.md#approved-first-release-decisions`)
and the registered wire surfaces: Cascade proxy contract 1.4.0 `/api/competition/*`,
Cascade backend contract 1.11.0 hosted-room operations, Avalon plugin contract
1.4.0 `room.operation.check` / `match.settled`. Runtime tests in Avalon,
Cascade and the reference SDK must reproduce these payloads byte-for-byte.

## Files

| File | Covers |
|---|---|
| `avalon-plugin/room-op-check.request.json` | Versioned check proposal: generation, revision 14, typed start proposal, frozen fixture expectation (1A) |
| `avalon-plugin/room-op-check.verdict-allow.json` | Success verdict bound to generation + checkedRevision 14 |
| `avalon-plugin/room-op-check.verdict-deny.json` | Failure verdict: explicit denial with mandatory reason |
| `avalon-plugin/room-op-check.verdict-stale.json` | Failure verdict: checkedRevision 13 — stale, must be discarded, zero engine calls |
| `avalon-plugin/match-settled.win.json` | Explicit `win` outcome with starters frozen at start; matchId is the once-per-match scoring key (4B) |
| `avalon-plugin/match-settled.unknown.json` | Explicit `unknown` outcome (forced end): must stay out of automatic scoring |
| `cascade-control/create-room.request.json` | Authorized service push: fixture + rosterRevision + policyVersion + scoped roster (1A, 2A) |
| `cascade-control/create-room.response.json` | Reservation with generation, grantVersion, revision, presence deadline; no player credentials echoed (2A) |
| `cascade-control/operation.receipt-waiting.json` | Required check without verdict: `waiting` receipt, room stays editable pre-start, timeout counted separately (3A) |
| `cascade-control/operation.receipt-denied.json` | Explicit denial cancels the operation with sanitized reason (3A) |
| `cascade-control/error.revision-stale.json` | Unified error envelope with registered code `cascade_competition_revision_stale` |

## Signing the Avalon→plugin fixtures

Each signed fixture has a sibling `*.headers.json` carrying
`X-Avalon-Timestamp` (constant `1797400000`) and `X-Avalon-Signature`
computed as `v1 = hex(HMAC-SHA256(timestamp + "." + raw_body, secret))` with
the deliberately fake test secret `fixture-secret-2026-12-16`. `raw_body` is
the exact bytes of the adjacent `.json` file (indent=2, UTF-8, trailing
newline); never re-serialize before signing. Verify:

```sh
python3 - <<'PY'
import hmac, hashlib, json, pathlib
d = pathlib.Path("avalon-plugin")
for f in sorted(d.glob("*.headers.json")):
    body = f.with_name(f.name[: -len(".headers.json")] + ".json").read_bytes()
    h = json.loads(f.read_text())
    mac = hmac.new(b"fixture-secret-2026-12-16",
                   h["X-Avalon-Timestamp"].encode() + b"." + body,
                   hashlib.sha256).hexdigest()
    assert h["X-Avalon-Signature"] == "v1=" + mac, f
print("all signatures verified")
PY
```

Verdict files are plugin→Avalon responses signed by the plugin with its own
secret; recompute the same way with the negotiated secret when a test needs
response headers. Regenerate everything with
`python3 scripts/gen-competition-fixtures.py`.
