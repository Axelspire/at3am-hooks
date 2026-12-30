#!/usr/bin/env bash
# Tier 1: shim maps env → connector flags; always exits 0; respects timeout.
# Uses a fake connector. Pebble reachability is checked by the parent script.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SHIM_DEPLOY="${ROOT}/acme.sh/at3am_deploy.sh"
SHIM_NOTIFY="${ROOT}/acme.sh/at3am_notify.sh"
WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT

FAKE="${WORKDIR}/fake-connector"
LOG="${WORKDIR}/connector-args.log"
cat >"${FAKE}" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"${AT3AM_TEST_ARGLOG}"
# Slow path for timeout test when asked.
if [[ " ${*} " == *" --names slow.test "* ]]; then
  sleep 60
fi
exit 0
EOF
chmod +x "${FAKE}"

export AT3AM_CONNECTOR="${FAKE}"
export AT3AM_TEST_ARGLOG="${LOG}"
export AT3AM_CLIENT_VERSION="3.1.6"
export AT3AM_HOOK_EVENT="issued"
export DOMAIN="example.test"
export CERT_PATH="${WORKDIR}/leaf.pem"
export CERT_KEY_PATH="${WORKDIR}/leaf.key"
export CA_CERT_PATH="${WORKDIR}/chain.pem"
export CERT_FULLCHAIN_PATH="${WORKDIR}/fullchain.pem"
printf 'cert\n' >"${CERT_PATH}"
printf 'key\n' >"${CERT_KEY_PATH}"
printf 'chain\n' >"${CA_CERT_PATH}"
printf 'full\n' >"${CERT_FULLCHAIN_PATH}"

chmod +x "${SHIM_DEPLOY}" "${SHIM_NOTIFY}"

echo "== deploy hook maps flags =="
set +e
"${SHIM_DEPLOY}"
code=$?
set -e
test "${code}" -eq 0
grep -q -- '--client acme.sh' "${LOG}"
grep -q -- '--client-version 3.1.6' "${LOG}"
grep -q -- '--contract-version 1' "${LOG}"
grep -q -- '--event issued' "${LOG}"
grep -q -- "--cert ${CERT_FULLCHAIN_PATH}" "${LOG}"
grep -q -- "--key ${CERT_KEY_PATH}" "${LOG}"
grep -q -- "--chain ${CA_CERT_PATH}" "${LOG}"
grep -q -- '--names example.test' "${LOG}"

echo "== notify hook sends failed =="
: >"${LOG}"
set +e
"${SHIM_NOTIFY}"
code=$?
set -e
test "${code}" -eq 0
grep -q -- '--event failed' "${LOG}"

echo "== missing connector still exits 0 =="
export AT3AM_CONNECTOR="${WORKDIR}/missing-binary"
set +e
"${SHIM_DEPLOY}"
code=$?
set -e
test "${code}" -eq 0

echo "== timeout still exits 0 =="
export AT3AM_CONNECTOR="${FAKE}"
export AT3AM_HOOK_TIMEOUT_SEC=1
export AT3AM_NAMES="slow.test"
export AT3AM_HOOK_EVENT="renewed"
: >"${LOG}"
set +e
"${SHIM_DEPLOY}"
code=$?
set -e
test "${code}" -eq 0

echo "== named deploy hook always returns 0 =="
export AT3AM_SHIM_HOME="${ROOT}/acme.sh"
export AT3AM_CONNECTOR="${FAKE}"
export AT3AM_HOOK_EVENT="issued"
: >"${LOG}"
# shellcheck disable=SC1091
. "${ROOT}/acme.sh/at3am.sh"
set +e
at3am_deploy "example.test" "${CERT_KEY_PATH}" "${CERT_PATH}" "${CA_CERT_PATH}" "${CERT_FULLCHAIN_PATH}"
code=$?
set -e
test "${code}" -eq 0
grep -q -- '--event issued' "${LOG}"

echo "== notify success status does not send failed =="
export AT3AM_CONNECTOR="${FAKE}"
: >"${LOG}"
set +e
"${SHIM_NOTIFY}" "Renew ok" "Good" "0"
code=$?
set -e
test "${code}" -eq 0
if [ -s "${LOG}" ]; then
  echo "notify success unexpectedly called connector" >&2
  exit 1
fi

echo "acme.sh shim tier1 ok"
