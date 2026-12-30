# AGENTS.md — at3am-hooks

## What this repo is

Public shims for certbot, acme.sh, lego, win-acme and cert-manager, plus the Windows shim that also covers simple-acme, a cert-manager controller, the test harness, and user docs. Hooks code is Apache-2.0. The acme.sh shim is GPL-3.0 in its own folder.

## Layout

| Path | Owns |
|---|---|
| `acme.sh/` | acme.sh shim (GPL-3.0). First client. |
| `certbot/` | certbot shim |
| `lego/` | lego shim (v4 and v5 hook variables) |
| `windows/` | win-acme and simple-acme |
| `cert-manager/` | cert-manager controller |
| `harness/` | shared test harness |
| `docs/` | user docs after a signed release |
| `scratch/agent-readme-touch.md` | Phase 1 test-role scratch file |

The acme.sh pilot shim lives under `acme.sh/`. Other product folders stay empty until their turn in `docs/build-order.md`.

## How to test

```bash
bash tests/tier1_placeholder.sh
sh tests/tier2_acme_sh.sh
```

Tier 1 CI starts Pebble and runs mapping tests plus a live `3.1.6` issue. Tier 2 is `tests/tier2_acme_sh.sh` (C2). No cloud credentials. No OIDC. Live 3AM cases stay blocked without `AT3AM_TEST_*` and cited route truth.

## Write scopes

| Role | May change |
|---|---|
| `hook-fixer-acme-sh` | `acme.sh/` and acme.sh tests only |
| `hook-fixer-certbot` | `certbot/` and certbot tests only |
| `hook-fixer-lego` | `lego/` and lego tests only |
| `hook-fixer-win-acme` | `windows/` and windows tests only |
| `hook-fixer-cert-manager` | `cert-manager/` and cert-manager tests only |
| `readme-touch` | `scratch/agent-readme-touch.md` only |
| `docs` | user docs after a signed release |

Shared harness changes are a separate issue for Dan's queue.

## Protected paths

Agents never change `.github/**`, `CODEOWNERS`, or ruleset files.

## Conventions

Keep shims thin. Client env vars do not cross the connector boundary. Shims wait at most 30 seconds, then exit 0. Structured logs, no secrets.

## Definition of done

Regression test added, Tier 1 green, `result.json` written. Contracts v1 must be approved before product code.
