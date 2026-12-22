#!/usr/bin/env sh
# at3am notify hook for acme.sh (customscript / notify path).
# Maps visible client or CA failures onto --event failed.
# Always exits 0. Waits at most 30 seconds.
# SPDX-License-Identifier: GPL-3.0-only

set -eu

_SCRIPT_DIR=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
# shellcheck disable=SC1091
. "${_SCRIPT_DIR}/lib/common.sh"

# Notify hooks may not have cert paths. Serial-missing fallback applies in the connector.
at3am_run_connector "failed"
exit 0
