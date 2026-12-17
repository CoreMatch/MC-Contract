"""Exercise the published schemas with synthetic values, without a running RW service."""

import json
import unittest
from pathlib import Path

import yaml
from jsonschema import Draft202012Validator, FormatChecker

DOCS = Path(__file__).resolve().parents[2] / "docs"
API = yaml.safe_load((DOCS / "api/openapi/armorial-rw-business.yaml").read_text())
FRAME = json.loads((DOCS / "dev/Armorial-RW/credential-input-v1.schema.json").read_text())
ACCOUNT = "/v1/account"
PROOF = {"issuer": "rw.test", "account_client_token": "A" * 43}
CHALLENGE = {"challenge_token": "rwc1." + "B" * 42 + "A"}
INFO = {
    "issuer": "rw.test",
    "session_id": "C" * 42 + "A",
    "account_id": "D" * 42 + "A",
    "display_name": "Player",
    "expires_at": "2027-01-16T12:00:00Z",
}
GRANT = dict(INFO, state="signed_in", account_token="rwa1." + "E" * 42 + "A")
PROFILE = {"issuer": "rw.test", "profile_id": "1" * 32, "game_version": 176, "client_token": "F" * 42 + "A"}


def body(path, status=None, method="post"):
    operation = API["paths"][ACCOUNT + path][method]
    item = operation["responses"][status] if status else operation["requestBody"]
    if "$ref" in item:
        item = API["components"]["responses"][item["$ref"].split("/")[-1]]
    schema = item["content"]["application/json"]["schema"]
    return Draft202012Validator({"components": API["components"], **schema}, format_checker=FormatChecker())


def success(data):
    return {"success": True, "message": "ok", "data": data, "meta": {"request_id": "test"}}


class StandaloneLogin(unittest.TestCase):
    def test_credentials_are_disjoint(self):
        groups = {
            None: ["account/login", "account/login/email", "account/login/verify"],
            "RWAccount": ["account", "account/refresh", "account/logout", "account/profiles",
                          "account/profiles/{profile_id}", "account/exchange", "account/revoke"],
            "CoreUser": ["profiles", "profiles/{profile_id}", "auth/exchange", "auth/revoke"],
            "RWPlayer": ["auth/launch", "auth/refresh", "auth/validate", "auth/invalidate", "session/join"],
            "CascadeService": ["session/challenges/register", "session/challenges/consume"],
        }
        for scheme, paths in groups.items():
            for path in paths:
                for method, op in API["paths"]["/v1/" + path].items():
                    if method in {"get", "post", "patch"}:
                        self.assertEqual(op["security"], [{scheme: []}] if scheme else [], (method, path))

    def test_login_results_and_restore(self):
        request = dict(PROOF, email="user@example.invalid", password="example")
        login = body("/login")
        login.validate(request)
        self.assertFalse(login.is_valid(dict(request, identifier="user")))
        pending = dict(CHALLENGE, issuer="rw.test", state="factor_required",
                       factors=["totp", "email"], expires_at=INFO["expires_at"])
        result = body("/login", "200")
        result.validate(success(pending))
        result.validate(success(GRANT))
        for invalid in [dict(pending, factors=[]), dict(pending, factors=["webauthn"]),
                        dict(pending, **GRANT), dict(pending, login_ticket="ticket"),
                        dict(GRANT, account_token="A" * 43), dict(GRANT, access_token="core"),
                        dict(GRANT, refresh_token="core"), dict(GRANT, **PROOF)]:
            self.assertFalse(result.is_valid(success(invalid)), invalid)
        restore = body("", "200", "get")
        restore.validate(success(INFO))
        self.assertFalse(restore.is_valid(success(GRANT)))
        for path in ["/login/verify", "/refresh"]:
            completed = body(path, "200")
            completed.validate(success(GRANT))
            self.assertFalse(completed.is_valid(success(pending)))

    def test_factor_proof(self):
        challenge = dict(PROOF, **CHALLENGE)
        send = body("/login/email")
        send.validate(challenge)
        self.assertFalse(send.is_valid(dict(challenge, email="other@example.invalid")))
        verify = body("/login/verify")
        for factor in ["email", "totp", "recovery_key"]:
            verify.validate(dict(challenge, factor=factor, value="012345"))
        for bad in [123456, "12345", "1234567", "12345a", "123456\n"]:
            self.assertFalse(verify.is_valid(dict(challenge, factor="totp", value=bad)))
        self.assertFalse(verify.is_valid(dict(challenge, factor="webauthn", value="x")))

    def test_throttling(self):
        error = {"success": False, "message": "wait", "code": "rw_login_rate_limited",
                 "meta": {"request_id": "test"}}
        for path in ["/login", "/login/email", "/login/verify"]:
            body(path, "429").validate(error)
            self.assertFalse(body(path, "default").is_valid(error))
            body(path, "default").validate(dict(error, code="rw_login_restart"))

    def test_account_and_profile_proofs(self):
        proof = dict(PROOF, session_id=INFO["session_id"])
        for action in ["/refresh", "/logout"]:
            operation = body(action)
            operation.validate(proof)
            self.assertFalse(operation.is_valid(PROFILE))
            self.assertFalse(operation.is_valid(dict(proof, client_token=PROFILE["client_token"])))
        exchange = body("/exchange")
        exchange.validate(PROFILE)
        self.assertFalse(exchange.is_valid(dict(PROFILE, **PROOF)))
        revoke = body("/revoke")
        launch = {"launch_id": "G" * 42 + "A"}
        family = {"token_id": "H" * 42 + "A"}
        revoke.validate(launch)
        revoke.validate(family)
        for invalid in [{}, proof, dict(launch, **family), dict(launch, session_id=INFO["session_id"])]:
            self.assertFalse(revoke.is_valid(invalid))

    def test_agent_boundary(self):
        agent = Draft202012Validator(FRAME)
        frame = dict(v=1, type="rw.launch", issuer="rw.test", profile_id=PROFILE["profile_id"],
                     rw_token="I" * 42 + "A", launch_id="J" * 42 + "A")
        agent.validate(frame)
        for field in ["account_token", "account_client_token", "session_id", "client_token", "login_ticket"]:
            self.assertFalse(agent.is_valid({**frame, field: "A" * 43}))
        self.assertFalse(agent.is_valid(dict(frame, rw_token=GRANT["account_token"])))


if __name__ == "__main__":
    unittest.main()
