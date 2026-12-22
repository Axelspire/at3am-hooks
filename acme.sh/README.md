# acme.sh shim (unreleased pilot)

GPL-3.0-only. Thin wrapper that maps acme.sh deploy and notify hooks onto `at3am-connector event` per hook-contract-v1.

This folder is **not** a signed release. Do not treat behaviour here as released product docs.

## Scripts

| File | Role |
|---|---|
| `at3am.sh` | Named deploy hook (`--deploy-hook at3am`) |
| `at3am_deploy.sh` | Direct / reload-style deploy entry |
| `at3am_notify.sh` | Notify hook for failures (`--event failed`) |
| `lib/common.sh` | Shared mapping, 30 s timeout, always exit 0 |

## Environment

| Variable | Meaning |
|---|---|
| `AT3AM_CONNECTOR` | Path to the connector binary (else `PATH`) |
| `AT3AM_CLIENT_VERSION` | Override client version string |
| `AT3AM_HOOK_EVENT` | Force `issued` or `renewed` for deploy |
| `AT3AM_NAMES` | Comma-separated names when DOMAIN is unset |
| `AT3AM_HOOK_TIMEOUT_SEC` | Max wait (default 30) |
| `AT3AM_SHIM_HOME` | Directory that holds `lib/common.sh` when the named hook is sourced |

Client-specific env (`CERT_PATH`, `CERT_KEY_PATH`, `CA_CERT_PATH`, `CERT_FULLCHAIN_PATH`, `DOMAIN`) stays inside the shim.

## Install sketch (not released)

Wire the scripts as acme.sh deploy and notify hooks after a signed release ships. Until then, use only under Tier 1 / lab tests with a local connector binary.
