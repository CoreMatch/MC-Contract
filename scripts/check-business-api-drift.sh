#!/usr/bin/env bash
#
# Business API drift check: verifies that the OpenAPI contracts and the
# service implementations agree on the registered business routes, at the
# METHOD + path level, in both directions.
#
# Checks performed:
#   - Armorial core            vs docs/api/openapi/hrpauth-business.yaml
#   - Gyllir              vs docs/api/openapi/armorial-rw-business.yaml
#     (private implementation checkout, detected locally or set via ARMORIAL_RW_REPO_DIR)
#   - HASkinLib               vs docs/api/openapi/haskinlib-business.yaml
#   - HRPAuth-Yggdrasil-API   vs docs/api/openapi/hrpauth-yggdrasil-business.yaml
#     (protocol routes documented in docs/dev/HRPAuth/yggdrasil-api.md are
#      excluded from the implementation->contract direction)
#   - MatchCoreArena-Server   vs docs/api/openapi/matchcorearena-business.yaml
#   - WinnerProxy             vs docs/api/openapi/winnerproxy-business.yaml
#     (the /winnerproxy-prefixed alias registrations are excluded; the
#      contract documents the canonical prefix-less form)
#   - Cascade proxy           vs docs/api/openapi/cascade-proxy.yaml
#   - HA-Cupbearer    vs docs/api/openapi/ha-cupbearer.yaml
#     (delivery surface plus the opt-in orchestration endpoints; the
#      orchestration semantics are normative in the Cupbearer's
#      knowledge/0007, the contract fixes the METHOD+path surface)
#   - HASkinProxy             vs docs/api/openapi/haskinproxy-business.yaml
#     (CSL protocol-translation surface)
#   - HA-WebUI-SDKHandler     vs docs/api/openapi/webui-sdkhandler.yaml
#     (main port + maintenance port; both engines register in main.go)
#   - Avalon cascade backend  vs docs/api/openapi/cascade-backend-v1.yaml
#     (Go 1.22 ServeMux patterns in internal/net/gateway/control.go; the
#      contract paths are relative to the /v1 server URL, so the /v1 prefix
#      is stripped before comparison)
#   - Grail node surface      vs docs/api/openapi/grail.yaml
#     (gin routes in Cupbearer's embedded distribution module,
#      internal/distribution/server/router.go, including the root-level
#      canonical artifact URL /{project}/{channel}/{version}/{platform}.
#      The standalone Grail node was merged into Cupbearer; the
#      Grail-legacy checkout is an archival snapshot and CoreMatch/Grail is
#      the publisher CLI, which serves no routes.)
#
# Both directions are checked: METHOD+path present in code but missing from
# the contract, and contract METHOD+path with no registered route.
#
# Implementation repositories are located via environment variables, falling
# back to sibling directories of this repository, then to ~/Desktop/HA
# (~/Cascade for the Cascade proxy). Armorial is discovered under its current
# name first, with HRPAuth retained as a legacy directory fallback:
#   ARMORIAL_REPO_DIR (legacy: HRPAUTH_REPO_DIR), HASKINLIB_REPO_DIR,
#   YGGDRASIL_REPO_DIR, MATCHCOREARENA_REPO_DIR, WINNERPROXY_REPO_DIR,
#   CASCADE_REPO_DIR, CUPBEARER_REPO_DIR, HASKINPROXY_REPO_DIR,
#   SDKHANDLER_REPO_DIR, AVALON_REPO_DIR
#   (grail.yaml has no repository of its own: its implementation is read
#    from the Cupbearer checkout's internal/distribution module.)
#
# Missing repositories or contract files are hard errors (no silent pass).

set -euo pipefail

ROOT="$(dirname "$(dirname "$(readlink -f "$0")")")"

fail() {
  echo "ERROR: $*" >&2
  exit 2
}

resolve_repo() {
  local env_value="$1" name="$2" env_name="$3"; shift 3
  if [[ -n "$env_value" ]]; then
    [[ -d "$env_value" ]] || fail "$name repository not found at \$$env_name='$env_value'"
    echo "$env_value"
    return
  fi
  local candidate
  for candidate in "$ROOT/../$name" "$HOME/Desktop/HA/$name" "$ROOT/../hrpauth/$name" "$ROOT/../matchcore/$name" "$ROOT/../rw/$name" "$ROOT/../maintanance/$name" "$@"; do
    if [[ -d "$candidate" ]]; then
      echo "$(readlink -f "$candidate")"
      return
    fi
  done
  fail "$name repository not found (set $env_name or place it next to MC-Contract)"
}

resolve_armorial_repo() {
  local candidate repo_name

  if [[ -n "${ARMORIAL_REPO_DIR:-}" ]]; then
    [[ -d "$ARMORIAL_REPO_DIR" ]] || fail "Armorial repository not found at \$ARMORIAL_REPO_DIR='$ARMORIAL_REPO_DIR'"
    readlink -f "$ARMORIAL_REPO_DIR"
    return
  fi
  if [[ -n "${HRPAUTH_REPO_DIR:-}" ]]; then
    [[ -d "$HRPAUTH_REPO_DIR" ]] || fail "Armorial repository not found at legacy \$HRPAUTH_REPO_DIR='$HRPAUTH_REPO_DIR'"
    readlink -f "$HRPAUTH_REPO_DIR"
    return
  fi

  for repo_name in Armorial-Core Armorial HRPAuth; do
    for candidate in "$ROOT/../$repo_name" "$HOME/Desktop/HA/$repo_name" "$ROOT/../hrpauth/$repo_name" "$ROOT/../matchcore/$repo_name" "$ROOT/../rw/$repo_name" "$ROOT/../maintanance/$repo_name"; do
      if [[ -d "$candidate" ]]; then
        readlink -f "$candidate"
        return
      fi
    done
  done
  fail "Armorial repository not found (set ARMORIAL_REPO_DIR or legacy HRPAUTH_REPO_DIR; HRPAuth directory fallback is also supported)"
}

ARMORIAL_DIR="$(resolve_armorial_repo)"
HASKINLIB_DIR="$(resolve_repo "${HASKINLIB_REPO_DIR:-}" HASkinLib HASKINLIB_REPO_DIR)"
YGGDRASIL_DIR="$(resolve_repo "${YGGDRASIL_REPO_DIR:-}" HRPAuth-Yggdrasil-API YGGDRASIL_REPO_DIR)"
MATCHCOREARENA_DIR="$(resolve_repo "${MATCHCOREARENA_REPO_DIR:-}" MatchCoreArena-Server MATCHCOREARENA_REPO_DIR)"
WINNERPROXY_DIR="$(resolve_repo "${WINNERPROXY_REPO_DIR:-}" WinnerProxy WINNERPROXY_REPO_DIR)"
CASCADE_DIR="$(resolve_repo "${CASCADE_REPO_DIR:-}" Cascade CASCADE_REPO_DIR "$HOME/Cascade")"
CUPBEARER_DIR="$(resolve_repo "${CUPBEARER_REPO_DIR:-}" Cupbearer CUPBEARER_REPO_DIR "$ROOT/../maintanance/HA-Cupbearer")"
HASKINPROXY_DIR="$(resolve_repo "${HASKINPROXY_REPO_DIR:-}" HASkinProxy HASKINPROXY_REPO_DIR)"
SDKHANDLER_DIR="$(resolve_repo "${SDKHANDLER_REPO_DIR:-}" HA-WebUI-SDKHandler SDKHANDLER_REPO_DIR)"
AVALON_DIR="$(resolve_repo "${AVALON_REPO_DIR:-}" Avalon AVALON_REPO_DIR)"
ARMORIAL_RW_DIR=""
if [[ -n "${ARMORIAL_RW_REPO_DIR:-}" || -d "$ROOT/../Armorial-Gyllir" || -d "$ROOT/../rw/Armorial-Gyllir" ]]; then
  ARMORIAL_RW_DIR="$(resolve_repo "${ARMORIAL_RW_REPO_DIR:-}" Armorial-Gyllir ARMORIAL_RW_REPO_DIR)"
elif [[ -d "$ROOT/../Armorial-RW" || -d "$ROOT/../rw/Armorial-RW" ]]; then
  ARMORIAL_RW_DIR="$(resolve_repo "${ARMORIAL_RW_REPO_DIR:-}" Armorial-RW ARMORIAL_RW_REPO_DIR)"
fi
GRAIL_SRC_DIR="$CUPBEARER_DIR/internal/distribution"

HRPAUTH_YAML="$ROOT/docs/api/openapi/hrpauth-business.yaml"
HASKINLIB_YAML="$ROOT/docs/api/openapi/haskinlib-business.yaml"
YGGDRASIL_YAML="$ROOT/docs/api/openapi/hrpauth-yggdrasil-business.yaml"
MATCHCOREARENA_YAML="$ROOT/docs/api/openapi/matchcorearena-business.yaml"
WINNERPROXY_YAML="$ROOT/docs/api/openapi/winnerproxy-business.yaml"
CASCADE_PROXY_YAML="$ROOT/docs/api/openapi/cascade-proxy.yaml"
CUPBEARER_YAML="$ROOT/docs/api/openapi/ha-cupbearer.yaml"
HASKINPROXY_YAML="$ROOT/docs/api/openapi/haskinproxy-business.yaml"
SDKHANDLER_YAML="$ROOT/docs/api/openapi/webui-sdkhandler.yaml"
CASCADE_BACKEND_YAML="$ROOT/docs/api/openapi/cascade-backend-v1.yaml"
GRAIL_YAML="$ROOT/docs/api/openapi/grail.yaml"

for f in "$HRPAUTH_YAML" "$HASKINLIB_YAML" "$YGGDRASIL_YAML" "$MATCHCOREARENA_YAML" "$WINNERPROXY_YAML" "$CASCADE_PROXY_YAML" "$CUPBEARER_YAML" "$HASKINPROXY_YAML" "$SDKHANDLER_YAML" "$CASCADE_BACKEND_YAML" "$GRAIL_YAML"; do
  [[ -f "$f" ]] || fail "contract file missing: $f"
done

command -v gawk >/dev/null 2>&1 || fail "gawk is required (route extraction uses match() capture arrays)"

# ---------------------------------------------------------------------------
# --self-test: proves this checker actually FAILS on drift, by re-running it
# against a fixture copy of the contract tree where ONE mutation is injected
# (a contract-only ghost route). The clean fixture must pass, the mutated
# fixture must fail. Never a silent green.
# ---------------------------------------------------------------------------
if [[ "${1:-}" == "--self-test" ]]; then
  FIX="$(mktemp -d)"
  trap 'rm -rf "$FIX"' EXIT
  mkdir -p "$FIX/scripts" "$FIX/docs/api/openapi"
  cp "$ROOT/docs/api/openapi/"*.yaml "$FIX/docs/api/openapi/"
  cp "$0" "$FIX/scripts/"
  SCRIPT_NAME="$(basename "$0")"

  # Repo locations: reuse the paths already resolved at the top of this run
  # (layout-agnostic — flat CI checkouts and the nested local workspace both
  # resolve there), so the fixture script points at the same real repos.
  REPO_ENV=(
    ARMORIAL_REPO_DIR="$ARMORIAL_DIR"
    HASKINLIB_REPO_DIR="$HASKINLIB_DIR"
    YGGDRASIL_REPO_DIR="$YGGDRASIL_DIR"
    MATCHCOREARENA_REPO_DIR="$MATCHCOREARENA_DIR"
    WINNERPROXY_REPO_DIR="$WINNERPROXY_DIR"
    CASCADE_REPO_DIR="$CASCADE_DIR"
    CUPBEARER_REPO_DIR="$CUPBEARER_DIR"
    HASKINPROXY_REPO_DIR="$HASKINPROXY_DIR"
    SDKHANDLER_REPO_DIR="$SDKHANDLER_DIR"
    AVALON_REPO_DIR="$AVALON_DIR"
  )

  if [[ -n "$ARMORIAL_RW_DIR" ]]; then
    REPO_ENV+=(ARMORIAL_RW_REPO_DIR="$ARMORIAL_RW_DIR")
  fi

  echo "self-test[1/4]: clean fixture must pass"
  if ! env "${REPO_ENV[@]}" bash "$FIX/scripts/$SCRIPT_NAME" >"$FIX/clean.log" 2>&1; then
    cat "$FIX/clean.log" >&2
    echo "SELF-TEST FAILED: clean fixture reported drift" >&2
    exit 1
  fi

  echo "self-test[2/4]: contract-only ghost route must fail"
  sed -i $'s#^components:#  /selftest-ghost:\\n    get:\\n      summary: self-test ghost route (never implemented)\\ncomponents:#' \
    "$FIX/docs/api/openapi/haskinproxy-business.yaml"
  grep -q "selftest-ghost" "$FIX/docs/api/openapi/haskinproxy-business.yaml" || {
    echo "SELF-TEST FAILED: could not inject the mutation" >&2
    exit 1
  }
  if env "${REPO_ENV[@]}" bash "$FIX/scripts/$SCRIPT_NAME" >"$FIX/mutated.log" 2>&1; then
    cat "$FIX/mutated.log" >&2
    echo "SELF-TEST FAILED: mutated contract did NOT trigger drift" >&2
    exit 1
  fi
  grep -q "selftest-ghost" "$FIX/mutated.log" || {
    cat "$FIX/mutated.log" >&2
    echo "SELF-TEST FAILED: drift report does not name the ghost route" >&2
    exit 1
  }

  echo "self-test[3/4]: an x-planned route must not count as drift"
  # Restore clean contracts, then add the same ghost route marked
  # `x-planned: true`. A contract may register a route before its backend
  # ships; the exemption must silence exactly that route and nothing else.
  cp "$ROOT/docs/api/openapi/"*.yaml "$FIX/docs/api/openapi/"
  sed -i $'s#^components:#  /selftest-planned:\\n    get:\\n      x-planned: true\\n      summary: self-test planned route (implementation pending)\\ncomponents:#' \
    "$FIX/docs/api/openapi/haskinproxy-business.yaml"
  grep -q "selftest-planned" "$FIX/docs/api/openapi/haskinproxy-business.yaml" || {
    echo "SELF-TEST FAILED: could not inject the planned route" >&2
    exit 1
  }
  if ! env "${REPO_ENV[@]}" bash "$FIX/scripts/$SCRIPT_NAME" >"$FIX/planned.log" 2>&1; then
    cat "$FIX/planned.log" >&2
    echo "SELF-TEST FAILED: the x-planned marker did not exempt the route" >&2
    exit 1
  fi

  echo "self-test[4/4]: dropping the implemented /api/plugins from the contract must fail"
  # Restore clean contracts, then rename the /api/plugins path so the
  # contract no longer declares it. The route is implemented (Cascade
  # 4943d6f), so the impl-vs-contract direction must turn red — a served
  # route cannot be silently deleted from the contract.
  cp "$ROOT/docs/api/openapi/"*.yaml "$FIX/docs/api/openapi/"
  sed -i 's#^  /api/plugins:#  /api/plugins-removed:#' "$FIX/docs/api/openapi/cascade-proxy.yaml"
  grep -q "api/plugins-removed" "$FIX/docs/api/openapi/cascade-proxy.yaml" || {
    echo "SELF-TEST FAILED: could not inject the /api/plugins mutation" >&2
    exit 1
  }
  if env "${REPO_ENV[@]}" bash "$FIX/scripts/$SCRIPT_NAME" >"$FIX/mutated2.log" 2>&1; then
    cat "$FIX/mutated2.log" >&2
    echo "SELF-TEST FAILED: removing /api/plugins did NOT trigger drift" >&2
    exit 1
  fi
  grep -q "/api/plugins" "$FIX/mutated2.log" || {
    cat "$FIX/mutated2.log" >&2
    echo "SELF-TEST FAILED: drift report does not name /api/plugins" >&2
    exit 1
  }

  echo "self-test passed: clean green; ghost route and dropped /api/plugins both red; x-planned exempted."
  exit 0
fi

normalize_route() {
  # :param -> {param}; gin catch-all *param -> {param} (OpenAPI spelling).
  sed -E 's/:([A-Za-z_][A-Za-z0-9_]*)/{\1}/g; s/\*([A-Za-z_][A-Za-z0-9_]*)/{\1}/g'
}

extract_gin_routes() {
  # $1 = route file; emits "METHOD /path" lines. Captures GET/POST/PUT/DELETE
  # registrations and resolves router group prefixes, including nested groups
  # (e.g. group := engine.Group("/api/competition") followed by
  # rooms := group.Group("/rooms") resolves to /api/competition/rooms).
  # Group variables that are function parameters or engines (not assigned via
  # :=) resolve to an empty prefix, which is the canonical form for
  # alias-registered routes.
  gawk '
    match($0, /([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*:=[[:space:]]*([A-Za-z_][A-Za-z0-9_]*)\.Group\("([^"]*)"\)/, g) {
      parent = (g[2] in groups) ? groups[g[2]] : ""
      groups[g[1]] = parent g[3]
    }
    match($0, /([A-Za-z_][A-Za-z0-9_]*)\.(GET|POST|PUT|DELETE)\("([^"]*)"/, m) {
      prefix = (m[1] in groups) ? groups[m[1]] : ""
      path = prefix m[3]
      if (path == "") path = "/"
      print m[2] " " path
    }
  ' "$1" | normalize_route | sort -u
}

extract_mux_routes() {
  # $1 = Go file with Go 1.22+ ServeMux registrations; emits "METHOD /path"
  # lines. Matches mux.HandleFunc("METHOD /prefix/path", ...) and strips the
  # /v1 prefix so the result is comparable with cascade-backend-v1.yaml
  # paths (which are relative to the /v1 server URL).
  gawk '
    match($0, /HandleFunc\("(GET|POST|PUT|DELETE|PATCH) \/v1([^"]*)"/, m) {
      path = m[2]
      if (path == "") path = "/"
      print m[1] " " path
    }
  ' "$1" | sort -u
}

extract_openapi_routes() {
  # Emits "METHOD /path" lines from an OpenAPI file: top-level path keys under
  # `paths:` (two-space indent) and operation keys (four-space indent) up to
  # the `components:` section.
  #
  # A route that the contract registers ahead of its implementation carries an
  # `x-planned: true` marker — on the operation itself, or on its path item to
  # cover every operation under that path. Planned routes stay out of the
  # implementation comparison until a matching handler exists; the marker does
  # not mean the behaviour is optional. OpenAPI permits arbitrary `x-`
  # extensions, so the validity guard is unaffected by the annotation.
  gawk '
    function flush_pending() {
      if (pending != "" && !pending_planned) print pending
      pending = ""
      pending_planned = 0
    }
    /^components:/ { flush_pending(); in_paths = 0 }
    /^paths:/ { in_paths = 1; next }
    !in_paths { next }
    /^      x-planned:[[:space:]]*true/ { if (pending != "") pending_planned = 1; next }
    /^    x-planned:[[:space:]]*true/ { path_planned = 1; next }
    /^  \/[^ ]*:[[:space:]]*$/ {
      flush_pending()
      path = substr($1, 1, length($1) - 1)
      sub(/^  /, "", path)
      path_planned = 0
      next
    }
    /^    (get|post|put|delete|patch):[[:space:]]*$/ {
      flush_pending()
      method = toupper($1)
      sub(/:$/, "", method)
      if (path != "" && !path_planned) pending = method " " path
    }
    END { flush_pending() }
  ' "$1" | sort -u
}

DRIFT_FOUND=0

check_set() {
  local name="$1" expected_file="$2" actual_file="$3" direction="$4" exclude_file="${5:-}"

  local filtered_expected="$expected_file"
  local filtered_actual="$actual_file"
  local tmp_filtered=""
  if [[ -n "$exclude_file" ]]; then
    tmp_filtered="$(mktemp)"
    if [[ "$direction" == "impl-vs-contract" ]]; then
      # Exclude documented protocol/alias routes from the implementation side.
      grep -vxF -f "$exclude_file" "$expected_file" > "$tmp_filtered" || true
      filtered_expected="$tmp_filtered"
    else
      # Exclude tombstone/planned entries from the contract side.
      grep -vxF -f "$exclude_file" "$actual_file" > "$tmp_filtered" || true
      filtered_actual="$tmp_filtered"
    fi
  fi

  local missing
  if [[ "$direction" == "impl-vs-contract" ]]; then
    missing="$(comm -23 "$filtered_expected" "$filtered_actual" || true)"
    if [[ -n "$missing" ]]; then
      echo "[$name] routes present in code but missing from contract:"
      echo "$missing" | sed 's/^/  - /'
      DRIFT_FOUND=1
    fi
  else
    missing="$(comm -13 "$filtered_expected" "$filtered_actual" || true)"
    if [[ -n "$missing" ]]; then
      echo "[$name] contract routes with no registered implementation:"
      echo "$missing" | sed 's/^/  - /'
      DRIFT_FOUND=1
    fi
  fi

  if [[ -n "$tmp_filtered" ]]; then
    rm -f "$tmp_filtered"
  fi
}

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

# --- Armorial core ---
extract_gin_routes "$ARMORIAL_DIR/main.go" > "$tmpdir/hrpauth-routes.txt"
extract_openapi_routes "$HRPAUTH_YAML" > "$tmpdir/hrpauth-openapi.txt"

# Tombstone entries kept in the contract as migration references (removed
# endpoints that no longer have a registered route). Planned-route exemptions
# must be removed in the same change that lands the implementation.
cat > "$tmpdir/hrpauth-tombstones.txt" <<'EOF'
POST /user/declare-email
EOF

check_set "Armorial" "$tmpdir/hrpauth-routes.txt" "$tmpdir/hrpauth-openapi.txt" impl-vs-contract
check_set "Armorial" "$tmpdir/hrpauth-routes.txt" "$tmpdir/hrpauth-openapi.txt" contract-vs-impl "$tmpdir/hrpauth-tombstones.txt"

# --- HASkinLib ---
# Gyllir is private. Public CI checks its OpenAPI validity and can pass
# a checkout explicitly when a repository-scoped credential is available.
if [[ -n "$ARMORIAL_RW_DIR" ]]; then
  ARMORIAL_RW_YAML="$ROOT/docs/api/openapi/armorial-rw-business.yaml"
  gawk '
    match($0, /HandleFunc\("(GET|POST|PUT|DELETE|PATCH) (\/v1[^"]*)"/, m) {
      print m[1] " " m[2]
    }
  ' "$ARMORIAL_RW_DIR/internal/satellite/http.go" | sort -u > "$tmpdir/armorial-rw-routes.txt"
  extract_openapi_routes "$ARMORIAL_RW_YAML" > "$tmpdir/armorial-rw-openapi.txt"
  check_set "Gyllir" "$tmpdir/armorial-rw-routes.txt" "$tmpdir/armorial-rw-openapi.txt" impl-vs-contract
  check_set "Gyllir" "$tmpdir/armorial-rw-routes.txt" "$tmpdir/armorial-rw-openapi.txt" contract-vs-impl
fi

extract_gin_routes "$HASKINLIB_DIR/main.go" > "$tmpdir/haskinlib-routes.txt"
extract_openapi_routes "$HASKINLIB_YAML" > "$tmpdir/haskinlib-openapi.txt"

check_set "HASkinLib" "$tmpdir/haskinlib-routes.txt" "$tmpdir/haskinlib-openapi.txt" impl-vs-contract
check_set "HASkinLib" "$tmpdir/haskinlib-routes.txt" "$tmpdir/haskinlib-openapi.txt" contract-vs-impl

# --- HRPAuth-Yggdrasil-API ---
# Protocol routes are specified in docs/dev/HRPAuth/yggdrasil-api.md, not in
# the business yaml; they are excluded from the impl->contract direction.
cat > "$tmpdir/yggdrasil-protocol-paths.txt" <<'EOF'
GET /
POST /authserver/authenticate
POST /authserver/refresh
POST /authserver/validate
POST /authserver/invalidate
POST /authserver/signout
POST /sessionserver/session/minecraft/join
GET /sessionserver/session/minecraft/hasJoined
GET /sessionserver/session/minecraft/hasjoined
GET /sessionserver/session/minecraft/profile/{uuid}
POST /api/profiles/minecraft
POST /minecraftservices/player/certificates
GET /minecraftservices/publickeys
GET /textures/{hash}
GET /skins/MinecraftSkins/{username}
EOF

extract_gin_routes "$YGGDRASIL_DIR/main.go" > "$tmpdir/yggdrasil-routes.txt"
extract_openapi_routes "$YGGDRASIL_YAML" > "$tmpdir/yggdrasil-openapi.txt"

check_set "HRPAuth-Yggdrasil-API" "$tmpdir/yggdrasil-routes.txt" "$tmpdir/yggdrasil-openapi.txt" impl-vs-contract "$tmpdir/yggdrasil-protocol-paths.txt"
check_set "HRPAuth-Yggdrasil-API" "$tmpdir/yggdrasil-routes.txt" "$tmpdir/yggdrasil-openapi.txt" contract-vs-impl

# --- MatchCoreArena-Server ---
extract_gin_routes "$MATCHCOREARENA_DIR/api/router.go" > "$tmpdir/mca-routes.txt"
extract_openapi_routes "$MATCHCOREARENA_YAML" > "$tmpdir/mca-openapi.txt"

check_set "MatchCoreArena-Server" "$tmpdir/mca-routes.txt" "$tmpdir/mca-openapi.txt" impl-vs-contract
check_set "MatchCoreArena-Server" "$tmpdir/mca-routes.txt" "$tmpdir/mca-openapi.txt" contract-vs-impl

# --- WinnerProxy ---
# Every Yggdrasil route is also registered under the /winnerproxy prefix via
# a group argument (not a named group variable), so only the canonical
# prefix-less form and the /winnerproxy meta alias appear in the extraction;
# the alias itself is excluded here and documented in the contract.
cat > "$tmpdir/winnerproxy-aliases.txt" <<'EOF'
GET /winnerproxy
EOF

extract_gin_routes "$WINNERPROXY_DIR/internal/router/router.go" > "$tmpdir/winnerproxy-routes.txt"
extract_openapi_routes "$WINNERPROXY_YAML" > "$tmpdir/winnerproxy-openapi.txt"

check_set "WinnerProxy" "$tmpdir/winnerproxy-routes.txt" "$tmpdir/winnerproxy-openapi.txt" impl-vs-contract "$tmpdir/winnerproxy-aliases.txt"
check_set "WinnerProxy" "$tmpdir/winnerproxy-routes.txt" "$tmpdir/winnerproxy-openapi.txt" contract-vs-impl

# --- Cascade proxy ---
# The backend control plane (cascade-backend-v1.yaml) is implemented in the
# Avalon Go server and is checked separately below ("Avalon cascade backend").
extract_gin_routes "$CASCADE_DIR/internal/api/proxy_http.go" > "$tmpdir/cascade-routes.txt"
# The competition control surface registers in its own file (2026-12-16);
# merge both extractions through sort -u before comparing (same pattern as
# the Cupbearer site router).
extract_gin_routes "$CASCADE_DIR/internal/api/competition_http.go" > "$tmpdir/cascade-competition-routes.txt"
extract_gin_routes "$CASCADE_DIR/internal/api/transfer_http.go" > "$tmpdir/cascade-transfer-routes.txt"
sort -u "$tmpdir/cascade-routes.txt" "$tmpdir/cascade-competition-routes.txt" "$tmpdir/cascade-transfer-routes.txt" -o "$tmpdir/cascade-routes.txt"
extract_openapi_routes "$CASCADE_PROXY_YAML" > "$tmpdir/cascade-openapi.txt"

# 2026-11-12：GET /api/plugins 曾在此以 planned 清单豁免（契约先行窗口期，
# Cascade knowledge/0008 要求先登记契约）；实现已随 Cascade 4943d6f 落在
# main（PluginStatus json tag 同批补齐），豁免连根移除——豁免清单本质是
# 断链校验的后门，代码落地后必须删除，双向全量比对。
check_set "Cascade-proxy" "$tmpdir/cascade-routes.txt" "$tmpdir/cascade-openapi.txt" impl-vs-contract
check_set "Cascade-proxy" "$tmpdir/cascade-routes.txt" "$tmpdir/cascade-openapi.txt" contract-vs-impl

# --- HA-Cupbearer ---
# Route source is internal/server/router.go; the deploy group registers with
# its full /api/v1/deploy prefix (single-level Group, drift-extractable).
extract_gin_routes "$CUPBEARER_DIR/internal/server/router.go" > "$tmpdir/cupbearer-routes.txt"
# The public catalogue site lives in its own package and registers its paths
# inside a group whose prefix is configuration (website.base_path, default
# /_mirror), so the contract registers those six document routes root-relative
# and they must be extracted here as well. Each extraction is already sorted,
# but check_set diffs with comm, so the two lists have to be merged through
# sort -u again; appending would leave the combined file unsorted and make
# both directions report the same routes.
extract_gin_routes "$CUPBEARER_DIR/internal/distribution/website/router.go" > "$tmpdir/cupbearer-site-routes.txt"
sort -u "$tmpdir/cupbearer-routes.txt" "$tmpdir/cupbearer-site-routes.txt" -o "$tmpdir/cupbearer-routes.txt"
extract_openapi_routes "$CUPBEARER_YAML" > "$tmpdir/cupbearer-openapi.txt"

# 2026-11-12：bootstrap 端点曾在此以 planned 清单豁免（契约先行窗口期）；
# 实现已随 HA-Cupbearer 0df8152 落在 main，豁免连根移除——
# 豁免清单本质是断链校验的后门，代码落地后必须删除，双向全量比对。
# 2026-12-07：maintenance-view → webui 改名（契约 1.12.0）曾在此临时豁免；
# 实现已随 Cupbearer 726ba7d 落在 main，豁免连根移除，双向全量比对。
check_set "HA-Cupbearer" "$tmpdir/cupbearer-routes.txt" "$tmpdir/cupbearer-openapi.txt" impl-vs-contract
# 2026-12-14：delivery 部署端点（契约 1.18.0）曾在此以 planned 清单豁免
# （契约先行窗口期）；实现已随 HA-Cupbearer dfd0aa7（分支
# feat/delivery-deploy-20261214）落地，豁免连根删除，双向全量比对。
check_set "HA-Cupbearer" "$tmpdir/cupbearer-routes.txt" "$tmpdir/cupbearer-openapi.txt" contract-vs-impl

# --- HASkinProxy ---
# Route source is internal/router/router.go (CSL surface).
[[ -f "$HASKINPROXY_DIR/internal/router/router.go" ]] || fail "HASkinProxy route file missing: $HASKINPROXY_DIR/internal/router/router.go"
extract_gin_routes "$HASKINPROXY_DIR/internal/router/router.go" > "$tmpdir/haskinproxy-routes.txt"
extract_openapi_routes "$HASKINPROXY_YAML" > "$tmpdir/haskinproxy-openapi.txt"

check_set "HASkinProxy" "$tmpdir/haskinproxy-routes.txt" "$tmpdir/haskinproxy-openapi.txt" impl-vs-contract
check_set "HASkinProxy" "$tmpdir/haskinproxy-routes.txt" "$tmpdir/haskinproxy-openapi.txt" contract-vs-impl

# --- HA-WebUI-SDKHandler ---
# Both listeners (main port and maintenance port) register their routes in
# main.go; the path spaces are disjoint, so one extraction covers both.
[[ -f "$SDKHANDLER_DIR/main.go" ]] || fail "HA-WebUI-SDKHandler route file missing: $SDKHANDLER_DIR/main.go"
extract_gin_routes "$SDKHANDLER_DIR/main.go" > "$tmpdir/sdkhandler-routes.txt"
extract_openapi_routes "$SDKHANDLER_YAML" > "$tmpdir/sdkhandler-openapi.txt"

check_set "HA-WebUI-SDKHandler" "$tmpdir/sdkhandler-routes.txt" "$tmpdir/sdkhandler-openapi.txt" impl-vs-contract
check_set "HA-WebUI-SDKHandler" "$tmpdir/sdkhandler-routes.txt" "$tmpdir/sdkhandler-openapi.txt" contract-vs-impl

# --- Avalon cascade backend control plane ---
# Go 1.22 ServeMux patterns in internal/net/gateway/control.go; the /v1
# prefix is stripped by the extractor (contract paths are /v1-relative).
[[ -f "$AVALON_DIR/internal/net/gateway/control.go" ]] || fail "Avalon control-plane route file missing: $AVALON_DIR/internal/net/gateway/control.go"
extract_mux_routes "$AVALON_DIR/internal/net/gateway/control.go" > "$tmpdir/avalon-backend-routes.txt"
[[ -s "$tmpdir/avalon-backend-routes.txt" ]] || fail "Avalon control-plane extraction yielded 0 routes — refusing to compare against nothing"
extract_openapi_routes "$CASCADE_BACKEND_YAML" > "$tmpdir/avalon-backend-openapi.txt"

# Internal seam exclusion (impl->contract direction only):
# POST /hosted-rooms/{id}/match/start is the manager->child match-identity
# handoff inside Avalon's hosted-room runtime (knowledge/0013). It is served
# by the child gateway on the same mux but is not part of the proxy-facing
# backend contract surface; callers other than the parent manager must not
# use it, so it stays unregistered in cascade-backend-v1.yaml by design.
cat > "$tmpdir/avalon-backend-internal-seams.txt" <<'EOF'
POST /hosted-rooms/{id}/match/start
EOF

check_set "Avalon-cascade-backend" "$tmpdir/avalon-backend-routes.txt" "$tmpdir/avalon-backend-openapi.txt" impl-vs-contract "$tmpdir/avalon-backend-internal-seams.txt"
check_set "Avalon-cascade-backend" "$tmpdir/avalon-backend-routes.txt" "$tmpdir/avalon-backend-openapi.txt" contract-vs-impl

# --- Grail node surface (embedded in Cupbearer) ---
# Route source is the distribution module's server/router.go (gin). The
# canonical artifact URL is a root-level wildcard
# (/{project}/{channel}/{version}/{platform}); metadata, publish,
# maintenance and sync surfaces live under /v1. HEAD registrations (canonical
# URL, blobs) are invisible to the extractor by design (it captures
# GET/POST/PUT/DELETE only).
[[ -f "$GRAIL_SRC_DIR/server/router.go" ]] || fail "Grail route file missing: $GRAIL_SRC_DIR/server/router.go"
extract_gin_routes "$GRAIL_SRC_DIR/server/router.go" > "$tmpdir/grail-routes.txt"
[[ -s "$tmpdir/grail-routes.txt" ]] || fail "Grail extraction yielded 0 routes — refusing to compare against nothing"
extract_openapi_routes "$GRAIL_YAML" > "$tmpdir/grail-openapi.txt"

check_set "Grail" "$tmpdir/grail-routes.txt" "$tmpdir/grail-openapi.txt" impl-vs-contract
# 2026-12-14：delivery 交付记录端点（契约 0.3.0）曾在此以 planned 清单豁免
# （契约先行窗口期）；实现已随 HA-Cupbearer ef9b713 落地，豁免连根移除——
# 豁免清单本质是断链校验的后门，代码落地后必须删除，双向全量比对。
check_set "Grail" "$tmpdir/grail-routes.txt" "$tmpdir/grail-openapi.txt" contract-vs-impl

if [[ "$DRIFT_FOUND" -eq 1 ]]; then
  echo "Business API drift detected."
  exit 1
fi

echo "Business API drift check passed."
