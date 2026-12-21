#!/usr/bin/env sh
# at3am deploy / reload hook for acme.sh.
# Maps acme.sh deploy env onto at3am-connector event (hook-contract-v1).
# Always exits 0. Waits at most 30 seconds.
# SPDX-License-Identifier: GPL-3.0-only

set -eu

_SCRIPT_DIR=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
# shellcheck disable=SC1091
. "${_SCRIPT_DIR}/lib/common.sh"

# When installed as an acme.sh deploy hook, domain may arrive as $1.
if [ -z "${DOMAIN:-}" ] && [ "${#}" -ge 1 ]; then
  DOMAIN=$1
  export DOMAIN
fi

_event=$(at3am_deploy_event)
at3am_run_connector "${_event}"
exit 0
