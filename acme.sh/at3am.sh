# Named acme.sh deploy hook: --deploy-hook at3am
# Sourced by acme.sh. Do not set -eu here; that would change the client shell.
# SPDX-License-Identifier: GPL-3.0-only

at3am_deploy() {
  _cdomain="$1"
  _ckey="$2"
  _ccert="$3"
  _cca="$4"
  _cfullchain="$5"

  (
    DOMAIN="${_cdomain}"
    CERT_KEY_PATH="${_ckey}"
    CERT_PATH="${_ccert}"
    CA_CERT_PATH="${_cca}"
    CERT_FULLCHAIN_PATH="${_cfullchain}"
    export DOMAIN CERT_KEY_PATH CERT_PATH CA_CERT_PATH CERT_FULLCHAIN_PATH
    if [ -n "${Le_Domain:-}" ]; then
      DOMAIN="${Le_Domain}"
      export DOMAIN
    fi
    _shim_home="${AT3AM_SHIM_HOME:-}"
    if [ -z "${_shim_home}" ]; then
      if [ -n "${LE_WORKING_DIR:-}" ] && [ -f "${LE_WORKING_DIR}/at3am/lib/common.sh" ]; then
        _shim_home="${LE_WORKING_DIR}/at3am"
      fi
    fi
    if [ -z "${_shim_home}" ] || [ ! -f "${_shim_home}/lib/common.sh" ]; then
      printf '%s\n' '{"service":"at3am-hooks-acme.sh","msg":"shim home missing; skipping"}' >&2
      exit 0
    fi
    # shellcheck disable=SC1091
    . "${_shim_home}/lib/common.sh"
    _event=$(at3am_deploy_event)
    at3am_run_connector "${_event}"
  )
  return 0
}
