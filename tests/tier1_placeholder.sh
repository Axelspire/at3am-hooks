#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
STUB_PID=""

cleanup() {
  if [ -n "${STUB_PID}" ]; then
    kill "${STUB_PID}" 2>/dev/null || true
    wait "${STUB_PID}" 2>/dev/null || true
  fi
}
trap cleanup EXIT

ensure_directory() {
  if curl -kfsS https://127.0.0.1:14000/dir >/tmp/pebble-dir.json 2>/dev/null; then
    echo "pebble directory reachable"
    return 0
  fi
  # CI starts real Pebble. Agent/dev VMs without Docker use a local directory stub.
  echo "Pebble not reachable; starting local directory stub on :14000"
  python3 "${ROOT}/tests/pebble_stub.py" &
  STUB_PID=$!
  for _ in $(seq 1 30); do
    if curl -kfsS https://127.0.0.1:14000/dir >/tmp/pebble-dir.json 2>/dev/null; then
      echo "directory stub ready"
      return 0
    fi
    sleep 0.2
  done
  echo "directory endpoint not available" >&2
  return 1
}

ensure_directory
python3 -c "import json; d=json.load(open('/tmp/pebble-dir.json')); assert 'newOrder' in d, d"
echo "pebble/dir ok"

bash "${ROOT}/tests/acme.sh/shim_tier1.sh"
echo "hooks tier1 ok"
