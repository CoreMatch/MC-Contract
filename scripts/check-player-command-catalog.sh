#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
catalog="$root/docs/dev/Cascade/Player-Command-Catalog.json"
cascade="${CASCADE_REPO_DIR:-$root/../Cascade}"
avalon="${AVALON_REPO_DIR:-$root/../Avalon}"

python3 - "$catalog" <<'PY'
import json
import re
import sys

with open(sys.argv[1], encoding="utf-8") as source:
    catalog = json.load(source)

if set(catalog) != {"cascade", "avalon"}:
    sys.exit("Expected Cascade and Avalon command owners")
for owner, names in catalog.items():
    if not names or names != sorted(set(names)) or any(
        not re.fullmatch(r"[a-z][a-z0-9_-]*", name) for name in names
    ):
        sys.exit(f"Invalid or duplicate commands for {owner}")
conflicts = set(catalog["cascade"]) & set(catalog["avalon"])
if conflicts:
    sys.exit(f"Built-in command conflicts: {', '.join(sorted(conflicts))}")
if "help" not in catalog["avalon"]:
    sys.exit("Avalon must own the unqualified help command")
PY

export PLAYER_COMMAND_CATALOG="$catalog"
(cd "$cascade" && go test -count=1 -run '^TestPlayerCommandCatalog$' ./internal/proxy)
(cd "$avalon" && go test -count=1 -run '^TestPlayerCommandCatalog$' ./internal/app)
