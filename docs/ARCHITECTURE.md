---
title: at3am-hooks
type: architecture
audience: Engineers
owner: Dan
last_reviewed: 2026-12-21
---

# at3am-hooks

Public repo for Layer 2 shims. CI reads a generated copy of factory `docs/matrix.yaml` when present, otherwise factory at a pinned SHA. The AT3HOOK-4 pilot adds the acme.sh shim folder. Other client folders remain empty.

## How it works

A client calls its shim. The shim maps client variables onto one connector command and exits `0` within 30 seconds.

### acme.sh (pilot, unreleased)

| Path | Role |
|---|---|
| `acme.sh/at3am_deploy.sh` | Deploy / reload → `--event issued` or `renewed` |
| `acme.sh/at3am_notify.sh` | Notify → `--event failed` |
| `acme.sh/lib/common.sh` | Flag mapping, timeout, connector lookup |

The acme.sh tree is GPL-3.0-only. It does not document unreleased behaviour as a signed release. Connector binary comes from `at3am-connector`. Pack plugins are out of scope for this pilot.

Tier 1 tests start Pebble, confirm `/dir`, and run shim mapping tests against a fake connector. They do not require live 3AM credentials.

## Limits

Contracts mark report HTTP paths `tbc`. Agents stay disabled. Credential store for pack deploy targets stays open.

This VM cannot edit the Mac estate `3am-all/3AM_ARCHITECTURE.md`. The §7 line for this change is in the AT3HOOK-4 closeout for Mac apply.

## Update log

- **2026-12-21** — AT3HOOK-4: acme.sh shim pilot (deploy + notify), Tier 1 shim tests with Pebble directory check.
- **2026-12-21** — AT3HOOK-2: DCO checks the PR head commits, not GitHub's merge commit.
- **2026-12-21** — AT3HOOK-2: AGENTS.md, CODEOWNERS, public hygiene, and C1 Pebble skeleton.

## Related

- [AGENTS.md](../AGENTS.md)
- Factory matrix: `Axelspire/at3am-factory` `docs/matrix.yaml`
- [Build order](https://github.com/Axelspire/at3am-factory/blob/main/docs/build-order.md)
- Connector contracts: `Axelspire/at3am-connector` `spec/hook-contract-v1.md`
