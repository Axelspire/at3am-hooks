#!/usr/bin/env bash
set -euo pipefail
# Placeholder until the acme.sh shim exists. Confirms Pebble answers /dir.
curl -kfsS https://127.0.0.1:14000/dir >/tmp/pebble-dir.json
python3 -c "import json; d=json.load(open('/tmp/pebble-dir.json')); assert 'newOrder' in d, d"
echo "pebble placeholder ok"
