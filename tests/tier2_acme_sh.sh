#!/usr/bin/env sh
# Entry point for acme.sh Tier 2. One version/platform/server per process.
set -eu
ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
exec sh "${ROOT}/tests/acme.sh/tier2.sh"
