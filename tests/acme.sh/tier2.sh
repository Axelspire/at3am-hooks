#!/usr/bin/env sh
# Tier 2 acme.sh harness: T1 T2 T3 T7 against Pebble; T24/T25 local identity
# checks against Pebble. Live 3AM cases stay blocked without secrets and route truth.
# POSIX sh so debian dash and alpine ash can run this file.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)"
VERSION="${AT3AM_ACME_SH_VERSION:-3.1.6}"
PLATFORM="${AT3AM_PLATFORM:-ubuntu-24.04/bash}"
SERVER="${AT3AM_ACME_SERVER:-pebble}"
RESULTS="${AT3AM_TIER2_RESULTS:-${ROOT}/tier2-results.json}"
WORKDIR="$(mktemp -d)"
HOOKLOG="${WORKDIR}/deploy-hook.log"
NOTIFYLOG="${WORKDIR}/notify-hook.log"
STATE="${WORKDIR}/connector-state"
ACME_HOME="${WORKDIR}/acme-home"
SRC="${WORKDIR}/acme-src"
CONNECTOR_BIN="${AT3AM_CONNECTOR:-}"

cleanup() {
  if [ -n "${AT3AM_PEBBLE_STARTED:-}" ] && [ -f "${AT3AM_PEBBLE_WORKDIR:-/tmp/at3am-pebble}/pebble.pid" ]; then
    kill "$(cat "${AT3AM_PEBBLE_WORKDIR:-/tmp/at3am-pebble}/pebble.pid")" 2>/dev/null || true
  fi
  rm -rf "${WORKDIR}"
}
trap cleanup EXIT

log() { printf '%s\n' "$*"; }
fail() { printf 'FAIL %s\n' "$*" >&2; exit 1; }

need() {
  command -v "$1" >/dev/null 2>&1 || fail "missing command $1"
}

need curl
need openssl
need python3
need tar

record_result() {
  id="$1"
  status="$2"
  detail="$3"
  printf '%s %s %s\n' "${id}" "${status}" "${detail}" >>"${WORKDIR}/results.txt"
  log "RESULT ${id} ${status} ${detail}"
}

# --- 3AM secret / route-truth gate. Never invent paths. ---
threema_ready() {
  [ -n "${AT3AM_TEST_ACME_URL:-}" ] && [ -n "${AT3AM_TEST_EAB_KID:-}" ] && [ -n "${AT3AM_TEST_EAB_HMAC:-}" ]
}

route_truth_cited() {
  [ -n "${AT3AM_REPORT_PATH:-}" ] && [ -n "${AT3AM_LAKE_INGEST_PATH:-}" ]
}

if [ "${SERVER}" = "at3am" ]; then
  if ! threema_ready; then
    record_result T1 blocked "AT3AM_TEST_* secrets missing"
    record_result T2 blocked "AT3AM_TEST_* secrets missing"
    record_result T3 blocked "AT3AM_TEST_* secrets missing"
    record_result T7 blocked "AT3AM_TEST_* secrets missing"
    record_result T24 blocked "AT3AM_TEST_* secrets missing"
    record_result T25 blocked "AT3AM_TEST_* secrets missing"
    cat "${WORKDIR}/results.txt"
    exit 0
  fi
  if ! route_truth_cited; then
    record_result T24 blocked "report path tbc; route truth not cited"
    record_result T25 blocked "lake ingest path tbc; route truth not cited"
  fi
fi

if [ "${SERVER}" = "le_staging" ]; then
  record_result T1 blocked "LE staging needs public DNS credentials"
  cat "${WORKDIR}/results.txt"
  exit 0
fi

export AT3AM_PEBBLE_WORKDIR="${WORKDIR}/pebble"
sh "${ROOT}/tests/acme.sh/start_pebble.sh"
AT3AM_PEBBLE_STARTED=1
curl -kfsS https://127.0.0.1:14000/dir >/dev/null

# Build or locate connector. T3/T24/T25 need the real binary.
build_connector() {
  if [ -n "${CONNECTOR_BIN}" ] && [ -x "${CONNECTOR_BIN}" ]; then
    return 0
  fi
  src="${AT3AM_CONNECTOR_SRC:-}"
  if [ -z "${src}" ] && [ -d "${ROOT}/../at3am-connector/src" ]; then
    src="${ROOT}/../at3am-connector"
  fi
  if [ -z "${src}" ] && [ -d "${ROOT}/connector/src" ]; then
    src="${ROOT}/connector"
  fi
  if [ -n "${src}" ] && [ -f "${src}/src/go.mod" ] && command -v go >/dev/null 2>&1; then
    mkdir -p "${WORKDIR}/bin"
    (cd "${src}/src" && go build -o "${WORKDIR}/bin/at3am-connector" ./cmd/at3am-connector)
    CONNECTOR_BIN="${WORKDIR}/bin/at3am-connector"
    return 0
  fi
  return 1
}

HAVE_CONNECTOR=0
if build_connector; then
  HAVE_CONNECTOR=1
fi

# Fetch acme.sh
mkdir -p "${SRC}"
clone_acme() {
  ref="$1"
  if command -v git >/dev/null 2>&1; then
    if [ "${ref}" = "dev" ]; then
      git clone --depth 1 https://github.com/acmesh-official/acme.sh.git "${SRC}"
    else
      git clone --depth 1 --branch "${ref}" https://github.com/acmesh-official/acme.sh.git "${SRC}" \
        || git clone --depth 1 --branch "v${ref}" https://github.com/acmesh-official/acme.sh.git "${SRC}"
    fi
  else
    if [ "${ref}" = "dev" ]; then
      url="https://github.com/acmesh-official/acme.sh/archive/refs/heads/dev.tar.gz"
    else
      url="https://github.com/acmesh-official/acme.sh/archive/refs/tags/${ref}.tar.gz"
    fi
    curl -fsSL -o "${WORKDIR}/acme.tgz" "${url}" || curl -fsSL -o "${WORKDIR}/acme.tgz" "https://github.com/acmesh-official/acme.sh/archive/refs/tags/v${ref}.tar.gz"
    tar -xzf "${WORKDIR}/acme.tgz" -C "${SRC}" --strip-components=1
  fi
}

clone_acme "${VERSION}"
test -f "${SRC}/acme.sh"
chmod +x "${SRC}/acme.sh"

# Install shim files where acme.sh looks for hooks.
mkdir -p "${ACME_HOME}/deploy" "${ACME_HOME}/at3am/lib"
cp "${ROOT}/acme.sh/at3am.sh" "${ACME_HOME}/deploy/at3am.sh"
cp "${ROOT}/acme.sh/lib/common.sh" "${ACME_HOME}/at3am/lib/common.sh"
cp "${ROOT}/acme.sh/at3am_notify.sh" "${ACME_HOME}/at3am/at3am_notify.sh"
cp "${ROOT}/acme.sh/at3am_deploy.sh" "${ACME_HOME}/at3am/at3am_deploy.sh"
chmod +x "${ACME_HOME}/at3am/at3am_notify.sh" "${ACME_HOME}/at3am/at3am_deploy.sh"

# Wrappers count hook fires without changing shim behaviour.
cat >"${WORKDIR}/deploy-wrap.sh" <<EOF
#!/usr/bin/env sh
printf 'deploy\n' >>"${HOOKLOG}"
export AT3AM_SHIM_HOME="${ACME_HOME}/at3am"
# Named hook is sourced by acme.sh; this wrapper is unused for --deploy-hook at3am.
exit 0
EOF

cat >"${ACME_HOME}/deploy/at3am.sh" <<EOF
# Named acme.sh deploy hook wrapper for tests.
# SPDX-License-Identifier: GPL-3.0-only
at3am_deploy() {
  printf 'deploy\n' >>"${HOOKLOG}"
  AT3AM_SHIM_HOME="${ACME_HOME}/at3am"
  export AT3AM_SHIM_HOME
  . "${ROOT}/acme.sh/at3am.sh"
  at3am_deploy "\$@"
}
EOF

cat >"${WORKDIR}/notify-wrap.sh" <<EOF
#!/usr/bin/env sh
printf 'notify status=%s\n' "\${3:-none}" >>"${NOTIFYLOG}"
export AT3AM_SHIM_HOME="${ACME_HOME}/at3am"
exec "${ACME_HOME}/at3am/at3am_notify.sh" "\$@"
EOF
chmod +x "${WORKDIR}/notify-wrap.sh" "${ACME_HOME}/at3am/at3am_notify.sh"

if [ "${HAVE_CONNECTOR}" -eq 1 ]; then
  cat >"${WORKDIR}/connector-wrap" <<EOF
#!/usr/bin/env sh
printf '%s\n' "\$*" >>"${WORKDIR}/connector-args.log"
exec "${CONNECTOR_BIN}" "\$@"
EOF
  chmod +x "${WORKDIR}/connector-wrap"
  export AT3AM_CONNECTOR="${WORKDIR}/connector-wrap"
else
  cat >"${WORKDIR}/connector-wrap" <<EOF
#!/usr/bin/env sh
printf '%s\n' "\$*" >>"${WORKDIR}/connector-args.log"
exit 0
EOF
  chmod +x "${WORKDIR}/connector-wrap"
  export AT3AM_CONNECTOR="${WORKDIR}/connector-wrap"
fi

export AT3AM_CONNECTOR_STATE_DIR="${STATE}"
export AT3AM_CI_AUTO_APPROVE=1
export AT3AM_SHIM_HOME="${ACME_HOME}/at3am"
export AT3AM_CLIENT_VERSION="${VERSION}"
export HTTPS_INSECURE=1
export LE_WORKING_DIR="${ACME_HOME}"
mkdir -p "${STATE}"
: >"${HOOKLOG}"
: >"${NOTIFYLOG}"
: >"${WORKDIR}/connector-args.log"

ACME="${SRC}/acme.sh"
DOMAIN="t2-${VERSION}.example.test"
# dash/ash: VERSION may contain dots; sanitise domain
DOMAIN="$(printf '%s' "${DOMAIN}" | tr -c 'A-Za-z0-9.-' '-')"

run_acme() {
  "${ACME}" --home "${ACME_HOME}" --config-home "${ACME_HOME}" --cert-home "${ACME_HOME}" "$@"
}

# Register + issue (T1). Pebble does not require EAB. 3AM EAB is used only when SERVER=at3am.
set +e
if [ "${SERVER}" = "at3am" ]; then
  run_acme --register-account --server "${AT3AM_TEST_ACME_URL}" \
    --eab-kid "${AT3AM_TEST_EAB_KID}" --eab-hmac-key "${AT3AM_TEST_EAB_HMAC}" \
    --accountemail "tier2@example.test"
  run_acme --issue --standalone --httpport 5002 --server "${AT3AM_TEST_ACME_URL}" -d "${DOMAIN}" --force
else
  run_acme --register-account --server "https://127.0.0.1:14000/dir" --accountemail "tier2@example.test"
  run_acme --issue --standalone --httpport 5002 --server "https://127.0.0.1:14000/dir" -d "${DOMAIN}" --force
fi
issue_rc=$?
set -e
if [ "${issue_rc}" -ne 0 ]; then
  fail "T1 issue failed rc=${issue_rc}"
fi
# Locate issued cert
CERTFILE="$(find "${ACME_HOME}" -name "${DOMAIN}.cer" | head -n 1)"
test -n "${CERTFILE}" && test -f "${CERTFILE}"
record_result T1 pass "issued ${DOMAIN} with acme.sh ${VERSION} on ${PLATFORM} via ${SERVER}"

# Point connector at the acme.sh account key and account URL.
ACCOUNT_KEY="$(find "${ACME_HOME}" -name account.key | head -n 1)"
test -n "${ACCOUNT_KEY}" && test -f "${ACCOUNT_KEY}"
CA_DIR="$(dirname "${ACCOUNT_KEY}")"
export AT3AM_ACME_SH_HOME="${ACME_HOME}"
export AT3AM_ACME_SH_CA_DIR="${CA_DIR}"
ACCOUNT_URL="$(grep ACCOUNT_URL "${CA_DIR}/ca.conf" 2>/dev/null | head -n 1 | cut -d= -f2- | tr -d "'\" ")"
if [ -z "${ACCOUNT_URL}" ]; then
  ACCOUNT_URL="$(grep -R "ACCOUNT_URL" "${ACME_HOME}" 2>/dev/null | head -n 1 | sed 's/.*ACCOUNT_URL=//' | tr -d "'\" ")"
fi
if [ -n "${ACCOUNT_URL}" ]; then
  printf '%s\n' "${ACCOUNT_URL}" >"${CA_DIR}/account.url"
  export AT3AM_ACME_ACCOUNT_URL="${ACCOUNT_URL}"
fi

# customscript notify
export CUSTOMSCRIPT_PATH="${WORKDIR}/notify-wrap.sh"
run_acme --set-notify --notify-hook customscript --notify-level 1 --notify-mode 0

# First deploy (T3). acme.sh --issue does not run --deploy-hook; --deploy does.
: >"${HOOKLOG}"
run_acme --deploy -d "${DOMAIN}" --deploy-hook at3am
hook_count="$(grep -c deploy "${HOOKLOG}" || true)"
test "${hook_count}" -ge 1 || fail "T3 deploy hook did not fire"
if [ "${HAVE_CONNECTOR}" -eq 1 ]; then
  python3 "${ROOT}/tests/acme.sh/inspect_queue.py" --state "${STATE}" --min-count 1 --require-jws
  record_result T3 pass "deploy hook called connector; signed report queued locally"
else
  grep -q -- '--client acme.sh' "${WORKDIR}/connector-args.log" || fail "T3 shim did not call connector"
  record_result T3 blocked "real connector binary unavailable on this runner"
fi

# T2 renew; deploy hook fires once
: >"${HOOKLOG}"
if [ "${SERVER}" = "at3am" ]; then
  run_acme --renew -d "${DOMAIN}" --force --server "${AT3AM_TEST_ACME_URL}"
else
  run_acme --renew -d "${DOMAIN}" --force --server "https://127.0.0.1:14000/dir"
fi
hook_count="$(grep -c deploy "${HOOKLOG}" || true)"
test "${hook_count}" -eq 1 || fail "T2 expected one deploy hook fire, got ${hook_count}"
record_result T2 pass "renew fired deploy hook once"

# T7 failure path: renew against a bad directory URL so notify error fires quickly.
: >"${NOTIFYLOG}"
: >"${WORKDIR}/connector-args.log"
set +e
run_acme --renew -d "${DOMAIN}" --force --server "https://127.0.0.1:14000/no-such-directory"
fail_rc=$?
set -e
test "${fail_rc}" -ne 0 || fail "T7 expected renew failure"
grep -q 'notify status=1' "${NOTIFYLOG}" || fail "T7 notify hook did not see error status"
if [ "${HAVE_CONNECTOR}" -eq 1 ]; then
  if ! python3 "${ROOT}/tests/acme.sh/inspect_queue.py" --state "${STATE}" --event-type failed --min-count 1; then
    echo "T7 connector args:" >&2
    cat "${WORKDIR}/connector-args.log" >&2 || true
    echo "T7 queue dir:" >&2
    ls -la "${STATE}/report-queue" >&2 || true
    fail "T7 connector did not record failed event"
  fi
fi
record_result T7 pass "CA/client failure reached notify hook"

# T24 local: signed with account key; unapproved queues; replay at Pebble ACME fails
if [ "${HAVE_CONNECTOR}" -eq 1 ]; then
  python3 "${ROOT}/tests/acme.sh/inspect_queue.py" --state "${STATE}" --min-count 1 --require-jws
  JWS="$(python3 "${ROOT}/tests/acme.sh/inspect_queue.py" --state "${STATE}" --print-jws --min-count 1 --require-jws)"
  replay_code="$(curl -k -s -o "${WORKDIR}/replay.out" -w '%{http_code}' \
    -H 'Content-Type: application/jose+json' \
    --data "${JWS}" \
    https://127.0.0.1:14000/sign-me-up || true)"
  # Any non-success is enough. Do not invent a required 3AM status code.
  case "${replay_code}" in
    200|201) fail "T24 replay of report JWS at Pebble ACME succeeded (${replay_code})" ;;
  esac

  UNAPP="${WORKDIR}/unapproved-state"
  mkdir -p "${UNAPP}"
  unset AT3AM_CI_AUTO_APPROVE
  AT3AM_CI_AUTO_APPROVE=0 AT3AM_CONNECTOR_STATE_DIR="${UNAPP}" "${CONNECTOR_BIN}" event \
    --client acme.sh --client-version "${VERSION}" --contract-version 1 \
    --event issued --cert "${CERTFILE}" --names "${DOMAIN}" >/dev/null
  python3 "${ROOT}/tests/acme.sh/inspect_queue.py" --state "${UNAPP}" --min-count 1 --require-status queued_unapproved
  export AT3AM_CI_AUTO_APPROVE=1
  record_result T24 pass "local JWS queue, unapproved queue, Pebble ACME replay rejected; 3AM T24 blocked without route truth"
else
  record_result T24 blocked "connector binary unavailable"
fi

# T25: local event files exist for triage-shaped payloads. Live lake ingest stays tbc.
if [ "${HAVE_CONNECTOR}" -eq 1 ]; then
  python3 "${ROOT}/tests/acme.sh/inspect_queue.py" --state "${STATE}" --min-count 1
  record_result T25 pass "local event payloads readable; test-lake ingest blocked (path tbc / no AT3AM_TEST_* )"
else
  record_result T25 blocked "connector binary unavailable"
fi

if [ "${SERVER}" = "pebble" ]; then
  record_result T24-3AM blocked "AT3AM_TEST_* or cited report route truth missing"
  record_result T25-3AM blocked "AT3AM_TEST_* or cited lake route truth missing"
fi

# T4-T6 against 3AM stay out of this harness while matrix cells are tbc.
record_result T4 skipped "Pebble ARI not required for Phase 3 acceptance; 3AM ARI tbc"
record_result T5 skipped "3AM profiles tbc"
record_result T6 skipped "3AM prevalidated_authz tbc"

python3 - <<PY
import json, pathlib
rows = []
for line in pathlib.Path("${WORKDIR}/results.txt").read_text().splitlines():
    parts = line.split(" ", 2)
    if len(parts) == 3:
        rows.append({"id": parts[0], "status": parts[1], "detail": parts[2]})
pathlib.Path("${RESULTS}").write_text(json.dumps({
    "client": "acme.sh",
    "version": "${VERSION}",
    "platform": "${PLATFORM}",
    "server": "${SERVER}",
    "results": rows,
}, indent=2) + "\n")
print("wrote ${RESULTS}")
# Fail the process if any required pebble check failed. Blocked 3AM rows do not fail.
bad = [r for r in rows if r["status"] == "fail"]
raise SystemExit(1 if bad else 0)
PY

log "acme.sh tier2 pebble harness finished"
