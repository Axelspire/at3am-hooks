# at3am-hooks

Public shims, harness, and user docs for Layer 2. First client is acme.sh.

This repository is not affiliated with or endorsed by the certbot, acme.sh, lego, win-acme, simple-acme, or cert-manager projects.

## Pilot

The `acme.sh/` folder is an **unreleased** GPL-3.0 shim that calls `at3am-connector event`. It is not a signed release. See `acme.sh/README.md` and `AGENTS.md`.

Tier 1: `bash tests/tier1_placeholder.sh`. Tier 2: `sh tests/tier2_acme_sh.sh` against Pebble. Live 3AM soaks stay blocked until test secrets and route truth exist.
