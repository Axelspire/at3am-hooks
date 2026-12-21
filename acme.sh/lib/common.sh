# Shared helpers for the acme.sh → at3am-connector shim.
# GPL-3.0-only. Keep thin: map client env onto hook-contract-v1 flags only.

AT3AM_HOOK_TIMEOUT_SEC="${AT3AM_HOOK_TIMEOUT_SEC:-30}"
AT3AM_CONTRACT_VERSION="${AT3AM_CONTRACT_VERSION:-1}"

at3am_log() {
  # Structured-ish single line. Never log key material.
  _msg=$1
  printf '%s\n' "{\"ts\":\"$(date -u +%Y-%m-%dT%H:%M:%SZ)\",\"service\":\"at3am-hooks-acme.sh\",\"msg\":\"${_msg}\"}" >&2
}

at3am_connector_bin() {
  if [ -n "${AT3AM_CONNECTOR:-}" ] && [ -x "${AT3AM_CONNECTOR}" ]; then
    printf '%s\n' "${AT3AM_CONNECTOR}"
    return 0
  fi
  if command -v at3am-connector >/dev/null 2>&1; then
    command -v at3am-connector
    return 0
  fi
  return 1
}

at3am_client_version() {
  if [ -n "${AT3AM_CLIENT_VERSION:-}" ]; then
    printf '%s\n' "${AT3AM_CLIENT_VERSION}"
    return 0
  fi
  if [ -n "${ACME_VERSION:-}" ]; then
    printf '%s\n' "${ACME_VERSION}"
    return 0
  fi
  # Best effort from acme.sh itself; never fail the hook on probe errors.
  _home="${LE_WORKING_DIR:-${HOME}/.acme.sh}"
  if [ -x "${_home}/acme.sh" ]; then
    _v="$("${_home}/acme.sh" --version 2>/dev/null | head -n1 | tr -d '\r' || true)"
    if [ -n "${_v}" ]; then
      printf '%s\n' "${_v}"
      return 0
    fi
  fi
  printf '%s\n' "unknown"
}

at3am_resolve_names() {
  if [ -n "${AT3AM_NAMES:-}" ]; then
    printf '%s\n' "${AT3AM_NAMES}"
    return 0
  fi
  if [ -n "${DOMAIN:-}" ]; then
    printf '%s\n' "${DOMAIN}"
    return 0
  fi
  if [ -n "${Le_Domain:-}" ]; then
    printf '%s\n' "${Le_Domain}"
    return 0
  fi
  if [ -n "${_cdomain:-}" ]; then
    printf '%s\n' "${_cdomain}"
    return 0
  fi
  printf '%s\n' ""
}

at3am_resolve_cert_paths() {
  # Prefer fullchain when present; --cert is the leaf/fullchain path for serial parse.
  AT3AM_CERT_PATH="${CERT_FULLCHAIN_PATH:-${CERT_PATH:-${AT3AM_CERT_PATH:-}}}"
  AT3AM_KEY_PATH="${CERT_KEY_PATH:-${AT3AM_KEY_PATH:-}}"
  AT3AM_CHAIN_PATH="${CA_CERT_PATH:-${AT3AM_CHAIN_PATH:-}}"
}

at3am_deploy_event() {
  if [ -n "${AT3AM_HOOK_EVENT:-}" ]; then
    printf '%s\n' "${AT3AM_HOOK_EVENT}"
    return 0
  fi
  # acme.sh does not always distinguish issue vs renew for deploy hooks.
  # Prefer renewed when a renewal marker is present; otherwise issued.
  if [ "${IS_RENEW:-}" = "1" ] || [ "${Le_Renewal:-}" = "1" ]; then
    printf '%s\n' "renewed"
    return 0
  fi
  printf '%s\n' "issued"
}

# Run connector with a hard timeout. Always return 0 to the ACME client.
at3am_run_connector() {
  _event="$1"
  shift
  _bin="$(at3am_connector_bin)" || {
    at3am_log "connector missing; skipping"
    return 0
  }

  at3am_resolve_cert_paths
  _names="$(at3am_resolve_names)"
  _ver="$(at3am_client_version)"

  set -- event \
    --client "acme.sh" \
    --client-version "${_ver}" \
    --contract-version "${AT3AM_CONTRACT_VERSION}" \
    --event "${_event}"

  if [ -n "${AT3AM_CERT_PATH}" ]; then
    set -- "$@" --cert "${AT3AM_CERT_PATH}"
  fi
  if [ -n "${AT3AM_KEY_PATH}" ]; then
    set -- "$@" --key "${AT3AM_KEY_PATH}"
  fi
  if [ -n "${AT3AM_CHAIN_PATH}" ]; then
    set -- "$@" --chain "${AT3AM_CHAIN_PATH}"
  fi
  if [ -n "${_names}" ]; then
    set -- "$@" --names "${_names}"
  fi

  at3am_log "invoking connector event=${_event}"

  # timeout(1) when available; otherwise background + wait.
  if command -v timeout >/dev/null 2>&1; then
    timeout "${AT3AM_HOOK_TIMEOUT_SEC}" "${_bin}" "$@" >/dev/null 2>&1 || true
  else
    "${_bin}" "$@" >/dev/null 2>&1 &
    _pid=$!
    _i=0
    while [ "${_i}" -lt "${AT3AM_HOOK_TIMEOUT_SEC}" ]; do
      if ! kill -0 "${_pid}" 2>/dev/null; then
        wait "${_pid}" 2>/dev/null || true
        return 0
      fi
      _i=$((_i + 1))
      sleep 1
    done
    kill "${_pid}" 2>/dev/null || true
    wait "${_pid}" 2>/dev/null || true
  fi
  return 0
}
