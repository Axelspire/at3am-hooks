---
title: at3am-hooks
type: architecture
audience: Engineers
owner: Dan
last_reviewed: 2026-12-21
---

# at3am-hooks

Public repo for Layer 2 shims. CI reads a generated copy of factory `docs/matrix.yaml` when present, otherwise factory at a pinned SHA. This PR adds AGENTS.md and a Tier 1 Pebble skeleton only.

## How it works

A client calls its shim. The shim maps client variables onto one connector command. Product shims are not implemented in this change.

## Limits

Contracts v1 and the acme.sh shim come next. Agents stay disabled.

## Update log

- **2026-12-21** — AT3HOOK-2: DCO checks the PR head commits, not GitHub's merge commit.
- **2026-12-21** — AT3HOOK-2: AGENTS.md, CODEOWNERS, public hygiene, and C1 Pebble skeleton.

## Related

- [AGENTS.md](../AGENTS.md)
- Factory matrix: `Axelspire/at3am-factory` `docs/matrix.yaml`
- [Build order](https://github.com/Axelspire/at3am-factory/blob/main/docs/build-order.md)
