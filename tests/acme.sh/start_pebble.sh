#!/usr/bin/env sh
# Start Pebble for acme.sh Tier 2. Prefer an already-running directory on :14000.
# Uses a release binary when Docker is absent. Public Pebble test certs only.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)"
WORKDIR="${AT3AM_PEBBLE_WORKDIR:-${TMPDIR:-/tmp}/at3am-pebble}"
PEBBLE_VERSION="${AT3AM_PEBBLE_VERSION:-2.10.3}"
PIDFILE="${WORKDIR}/pebble.pid"

mkdir -p "${WORKDIR}"

dir_up() {
  curl -kfsS https://127.0.0.1:14000/dir >/dev/null 2>&1
}

if dir_up; then
  echo "pebble already reachable on :14000"
  exit 0
fi

arch="$(uname -m)"
case "${arch}" in
  x86_64|amd64) pebble_arch=amd64 ;;
  aarch64|arm64) pebble_arch=arm64 ;;
  *) echo "unsupported arch ${arch}" >&2; exit 1 ;;
esac

fetch() {
  url="$1"
  dest="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL -o "${dest}" "${url}"
  else
    wget -q -O "${dest}" "${url}"
  fi
}

BIN="${WORKDIR}/pebble"
if [ ! -x "${BIN}" ]; then
  if command -v pebble >/dev/null 2>&1; then
    BIN="$(command -v pebble)"
  else
    fetch "https://github.com/letsencrypt/pebble/releases/download/v${PEBBLE_VERSION}/pebble-linux-${pebble_arch}.tar.gz" "${WORKDIR}/pebble.tgz"
    tar -xzf "${WORKDIR}/pebble.tgz" -C "${WORKDIR}"
    found="$(find "${WORKDIR}" -type f -name pebble | head -n 1)"
    cp "${found}" "${BIN}"
    chmod +x "${BIN}"
  fi
fi

CERT_DIR="${WORKDIR}/certs"
mkdir -p "${CERT_DIR}"
if [ ! -f "${CERT_DIR}/cert.pem" ]; then
  fetch "https://raw.githubusercontent.com/letsencrypt/pebble/v${PEBBLE_VERSION}/test/certs/localhost/cert.pem" "${CERT_DIR}/cert.pem"
  fetch "https://raw.githubusercontent.com/letsencrypt/pebble/v${PEBBLE_VERSION}/test/certs/localhost/key.pem" "${CERT_DIR}/key.pem"
  fetch "https://raw.githubusercontent.com/letsencrypt/pebble/v${PEBBLE_VERSION}/test/certs/pebble.minica.pem" "${CERT_DIR}/pebble.minica.pem"
fi

cat >"${WORKDIR}/pebble-config.json" <<EOF
{
  "pebble": {
    "listenAddress": "0.0.0.0:14000",
    "managementListenAddress": "0.0.0.0:15000",
    "certificate": "${CERT_DIR}/cert.pem",
    "privateKey": "${CERT_DIR}/key.pem",
    "httpPort": 5002,
    "tlsPort": 5001,
    "ocspResponderURL": "",
    "externalAccountBindingRequired": false,
    "domainBlocklist": ["blocked-domain.example"]
  }
}
EOF

export PEBBLE_VA_NOSLEEP=1
export PEBBLE_VA_ALWAYS_VALID=1
export PEBBLE_WFE_NONCEREJECT=0

"${BIN}" -config "${WORKDIR}/pebble-config.json" -strict=false >"${WORKDIR}/pebble.log" 2>&1 &
echo $! >"${PIDFILE}"

i=0
while [ "${i}" -lt 40 ]; do
  if dir_up; then
    echo "pebble binary ready"
    exit 0
  fi
  i=$((i + 1))
  sleep 0.25
done

echo "pebble failed to start" >&2
cat "${WORKDIR}/pebble.log" >&2 || true
exit 1
