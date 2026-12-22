#!/usr/bin/env sh
# Tier 1 live issue for the latest acme.sh version against an already-running Pebble.
# Mapping tests stay in shim_tier1.sh. Full T1-T3/T7/T24/T25 belong to C2.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)"
VERSION="${AT3AM_ACME_SH_VERSION:-3.1.6}"
WORKDIR="$(mktemp -d)"
SRC="${WORKDIR}/acme-src"
ACME_HOME="${WORKDIR}/acme-home"

cleanup() { rm -rf "${WORKDIR}"; }
trap cleanup EXIT

curl -kfsS https://127.0.0.1:14000/dir >/dev/null

mkdir -p "${SRC}"
if command -v git >/dev/null 2>&1; then
  git clone --depth 1 --branch "${VERSION}" https://github.com/acmesh-official/acme.sh.git "${SRC}" \
    || git clone --depth 1 --branch "v${VERSION}" https://github.com/acmesh-official/acme.sh.git "${SRC}"
else
  curl -fsSL -o "${WORKDIR}/acme.tgz" "https://github.com/acmesh-official/acme.sh/archive/refs/tags/${VERSION}.tar.gz" \
    || curl -fsSL -o "${WORKDIR}/acme.tgz" "https://github.com/acmesh-official/acme.sh/archive/refs/tags/v${VERSION}.tar.gz"
  tar -xzf "${WORKDIR}/acme.tgz" -C "${SRC}" --strip-components=1
fi
test -f "${SRC}/acme.sh"
chmod +x "${SRC}/acme.sh"

export HTTPS_INSECURE=1
DOMAIN="t1-${VERSION}.example.test"
"${SRC}/acme.sh" --home "${ACME_HOME}" --config-home "${ACME_HOME}" --cert-home "${ACME_HOME}" \
  --register-account --server "https://127.0.0.1:14000/dir" --accountemail "tier1@example.test"
"${SRC}/acme.sh" --home "${ACME_HOME}" --config-home "${ACME_HOME}" --cert-home "${ACME_HOME}" \
  --issue --standalone --httpport 5002 --server "https://127.0.0.1:14000/dir" -d "${DOMAIN}" --force

CERTFILE="$(find "${ACME_HOME}" -name "${DOMAIN}.cer" | head -n 1)"
test -n "${CERTFILE}" && test -f "${CERTFILE}"
echo "T1 pass issued ${DOMAIN} with acme.sh ${VERSION} against Pebble"
