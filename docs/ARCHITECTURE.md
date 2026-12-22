---
title: at3am-hooks
type: architecture
audience: Engineers
owner: Dan
last_reviewed: 2026-12-22
---

# at3am-hooks

Public repo for Layer 2 shims. CI reads a generated copy of factory `docs/matrix.yaml` when present, otherwise factory at a pinned SHA. acme.sh is the first client. Other client folders remain empty.

## How it works

A client calls its shim. The shim maps client variables onto one connector command and exits `0` within 30 seconds.

### acme.sh (unreleased)

| Path | Role |
|---|---|
| `acme.sh/at3am.sh` | Named deploy hook for `--deploy-hook at3am` |
| `acme.sh/at3am_deploy.sh` | Direct / reload-style deploy entry |
| `acme.sh/at3am_notify.sh` | Notify customscript; error status `1` → `--event failed` |
| `acme.sh/lib/common.sh` | Flag mapping, timeout, connector lookup |

The acme.sh tree is GPL-3.0-only. Connector binary comes from `at3am-connector`. Pack plugins are out of scope.

C1 Tier 1 starts Pebble, checks `/dir`, runs shim mapping tests, and issues with latest acme.sh `3.1.6`. C2 nightly runs Tier 2 for matrix versions `3.1.6`, `3.1.4` (tag confirmed 2026-07-17), and `dev` on ubuntu-24.04/bash, debian-13/dash, alpine/busybox-ash, and rocky-10/bash.

Pebble cases T1–T3, T7, T24 and T25 run in `tests/acme.sh/tier2.sh`. Live 3AM cases stay blocked until `AT3AM_TEST_*` secrets exist and Dan cites report/lake route truth. T4–T6 wait on `tbc` matrix cells.

## Limits

Contracts mark report HTTP paths `tbc`. Agents stay disabled. Credential store for pack deploy targets stays open. Public C2 cannot always read private connector; T3/T24/T25 then mark blocked if the binary is missing.

This VM cannot edit the Mac estate `3am-all/3AM_ARCHITECTURE.md`. The §7 line for this change is in the AT3HOOK-4 Phase 3 closeout for Mac apply.

## Update log

- **2026-12-22** — AT3HOOK-4: acme.sh Tier 2 harness, named deploy hook, C2 nightly, live 3AM cases blocked without secrets and route truth.
- **2026-12-21** — AT3HOOK-4: acme.sh shim pilot (deploy + notify), Tier 1 shim tests with Pebble directory check.
- **2026-12-21** — AT3HOOK-2: DCO checks the PR head commits, not GitHub's merge commit.
- **2026-12-21** — AT3HOOK-2: AGENTS.md, CODEOWNERS, public hygiene, and C1 Pebble skeleton.

## Related

- [AGENTS.md](../AGENTS.md)
- Factory matrix: `Axelspire/at3am-factory` `docs/matrix.yaml`
- [Build order](https://github.com/Axelspire/at3am-factory/blob/main/docs/build-order.md)
- Connector contracts: `Axelspire/at3am-connector` `spec/hook-contract-v1.md`
