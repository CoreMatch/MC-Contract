#!/usr/bin/env python3
"""One-shot generator for the first-release competition acceptance fixtures.

Writes docs/api/fixtures/first-release-competition/** with exact-byte JSON
bodies and a headers.json beside each signed Avalon->plugin request so the
documented HMAC (v1=hex(HMAC-SHA256(timestamp + "." + raw_body, secret))) can
be re-verified against the file bytes. Safe to delete after use.
"""
import hashlib
import hmac
import json
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), os.pardir)
OUT = os.path.normpath(os.path.join(ROOT, "docs", "api", "fixtures", "first-release-competition"))
SECRET = "fixture-secret-2026-12-16"
TS = "1797400000"

FILES = {}

SERVER = {"serverId": "r1-lnb", "serverName": "HA Relay 1", "coreVersion": "1.14.0"}

ROOM = {
    "kind": "competition",
    "code": "K7QX2M",
    "generation": "gen_01JZQ9K7W3T5V8XN2B4CFGHJKM",
    "revision": 14,
}

FIXTURE_EXPECT = {
    "fixtureId": "fx_autumn_cup_r16_m03",
    "rosterRevision": 2,
    "participants": [
        {"participantRef": "ha:10001", "team": 0, "seat": 0},
        {"participantRef": "ha:10042", "team": 0, "seat": 1},
        {"participantRef": "ha:10107", "team": 1, "seat": 0},
        {"participantRef": "bot:ai-kira", "team": 1, "seat": 1},
    ],
}

FILES["avalon-plugin/room-op-check.request.json"] = {
    "eventId": "evt_01JZQ9K7W3T5V8XN2B4CFGHJP1",
    "event": "room.operation.check",
    "eventVersion": 1,
    "occurredAt": "2026-12-16T09:00:00Z",
    "server": SERVER,
    "room": dict(ROOM),
    "operation": {
        "operationId": "op_01HZXA3Q7WE0start0001",
        "type": "start",
        "actor": {"kind": "service"},
        "proposal": {"map": "mp_drought", "slots": 4},
        "fixture": FIXTURE_EXPECT,
    },
}

FILES["avalon-plugin/room-op-check.verdict-allow.json"] = {
    "allowed": True,
    "checkedGeneration": ROOM["generation"],
    "checkedRevision": 14,
}

FILES["avalon-plugin/room-op-check.verdict-deny.json"] = {
    "allowed": False,
    "reason": "team 1 roster entry does not match the frozen draw",
    "checkedGeneration": ROOM["generation"],
    "checkedRevision": 14,
}

FILES["avalon-plugin/room-op-check.verdict-stale.json"] = {
    "allowed": True,
    "checkedGeneration": ROOM["generation"],
    "checkedRevision": 13,
}

FILES["avalon-plugin/match-settled.win.json"] = {
    "eventId": "evt_01JZQ9K7W3T5V8XN2B4CFGHJP2",
    "event": "match.settled",
    "eventVersion": 1,
    "occurredAt": "2026-12-16T09:42:10Z",
    "server": SERVER,
    "room": dict(ROOM, revision=15),
    "match": {
        "matchId": "m_01JZQ9K7W3T5V8XN2B4CFGHJP3",
        "fixtureId": "fx_autumn_cup_r16_m03",
        "rosterRevision": 2,
        "outcome": "win",
        "terminalReason": "completed",
        "winnerParticipantRefs": ["ha:10001", "ha:10042"],
        "participants": [
            {"participantRef": "ha:10001", "name": "-lnb-", "team": 0, "seat": 0, "bot": False},
            {"participantRef": "ha:10042", "name": "Mirror", "team": 0, "seat": 1, "bot": False},
            {"participantRef": "ha:10107", "name": "Kestrel", "team": 1, "seat": 0, "bot": False},
            {"participantRef": "bot:ai-kira", "name": "AI Kira", "team": 1, "seat": 1, "bot": True},
        ],
        "startedAt": "2026-12-16T09:05:00Z",
        "endedAt": "2026-12-16T09:42:03Z",
        "mapName": "mp_drought",
        "durationSec": 2223,
        "stats": {
            "ha:10001": {"kills": 18, "deaths": 7, "objectives": 3},
            "ha:10042": {"kills": 11, "deaths": 9, "objectives": 5},
            "ha:10107": {"kills": 14, "deaths": 12, "objectives": 1},
            "bot:ai-kira": {"kills": 8, "deaths": 15, "objectives": 2},
        },
    },
}

FILES["avalon-plugin/match-settled.unknown.json"] = {
    "eventId": "evt_01JZQ9K7W3T5V8XN2B4CFGHJP4",
    "event": "match.settled",
    "eventVersion": 1,
    "occurredAt": "2026-12-16T10:12:44Z",
    "server": SERVER,
    "room": dict(ROOM, revision=17),
    "match": {
        "matchId": "m_01JZQ9K7W3T5V8XN2B4CFGHJP5",
        "fixtureId": "fx_autumn_cup_r16_m07",
        "rosterRevision": 1,
        "outcome": "unknown",
        "terminalReason": "forced_end",
        "winnerParticipantRefs": [],
        "participants": [
            {"participantRef": "ha:10001", "name": "-lnb-", "team": 0, "seat": 0, "bot": False},
            {"participantRef": "ha:10107", "name": "Kestrel", "team": 1, "seat": 0, "bot": False},
        ],
        "startedAt": "2026-12-16T10:01:00Z",
        "endedAt": "2026-12-16T10:12:40Z",
        "mapName": "mp_crossroads",
    },
}

FILES["cascade-control/create-room.request.json"] = {
    "requestId": "fx_autumn_cup_r16_m03@2",
    "fixtureId": "fx_autumn_cup_r16_m03",
    "rosterRevision": 2,
    "policyVersion": "autumn-cup-policy-v3",
    "maxPlayers": 4,
    "participants": [
        {"participantRef": "ha:10001", "name": "-lnb-", "accountRef": "10001", "team": 0},
        {"participantRef": "ha:10042", "name": "Mirror", "accountRef": "10042", "team": 0},
        {"participantRef": "ha:10107", "name": "Kestrel", "accountRef": "10107", "team": 1},
        {"participantRef": "bot:ai-kira", "name": "AI Kira", "team": 1, "bot": True},
    ],
}

FILES["cascade-control/create-room.response.json"] = {
    "reservationId": "res_01HZXA2P7QMN3XK9TJYVWZB4CD",
    "state": "ready",
    "fixtureId": "fx_autumn_cup_r16_m03",
    "rosterRevision": 2,
    "policyVersion": "autumn-cup-policy-v3",
    "generation": ROOM["generation"],
    "revision": 0,
    "grantVersion": 1,
    "roomCode": "K7QX2M",
    "expiresAt": "2026-12-16T09:15:00Z",
    "participants": [
        {"participantRef": "ha:10001", "team": 0, "joined": True},
        {"participantRef": "ha:10042", "team": 0, "joined": True},
        {"participantRef": "ha:10107", "team": 1, "joined": True},
        {"participantRef": "bot:ai-kira", "team": 1, "joined": True},
    ],
}

FILES["cascade-control/operation.receipt-waiting.json"] = {
    "operationId": "op_01HZXA3Q7WE0start0001",
    "generation": ROOM["generation"],
    "status": "waiting",
    "reason": "required check lineup-fixture has no verdict (timeout)",
    "matchId": "m_01JZQ9K7W3T5V8XN2B4CFGHJP6",
    "verdicts": [
        {"check": "lineup-fixture:room.operation.check@1", "result": "timeout"},
        {"check": "team-balance:room.operation.check@1", "result": "allow"},
    ],
    "createdAt": "2026-12-16T09:00:00Z",
    "updatedAt": "2026-12-16T09:00:04Z",
}

FILES["cascade-control/operation.receipt-denied.json"] = {
    "operationId": "op_01HZXA4R8WF1start0002",
    "generation": ROOM["generation"],
    "status": "denied",
    "reason": "team 1 roster entry does not match the frozen draw",
    "verdicts": [
        {"check": "lineup-fixture:room.operation.check@1", "result": "deny",
         "reason": "team 1 roster entry does not match the frozen draw"},
    ],
    "createdAt": "2026-12-16T09:10:00Z",
    "updatedAt": "2026-12-16T09:10:01Z",
}

FILES["cascade-control/error.revision-stale.json"] = {
    "success": False,
    "code": "cascade_competition_revision_stale",
    "message": "expected revision 13 is below current room revision 14",
    "meta": {"request_id": "9f2c41d0e5b64a7c8e1f0d3a5b7c9e11"},
}


def dumps(obj):
    return (json.dumps(obj, ensure_ascii=False, indent=2) + "\n").encode("utf-8")


for rel, obj in FILES.items():
    path = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    body = dumps(obj)
    with open(path, "wb") as f:
        f.write(body)
    if rel.startswith("avalon-plugin/"):
        sig = hmac.new(SECRET.encode(), TS.encode() + b"." + body, hashlib.sha256).hexdigest()
        with open(path[: -len(".json")] + ".headers.json", "w") as f:
            json.dump(
                {"X-Avalon-Timestamp": TS, "X-Avalon-Signature": "v1=" + sig},
                f,
                indent=2,
            )
            f.write("\n")

print("fixtures written under", OUT)
