# Crash reporting and analytics plan

> **Team note:** each task is one GitHub issue. Claim it, then follow `CLAUDE.md`: branch, GUT tests, `tools/check.sh` → `CHECK PASSED`, a PR with `Closes #N`, and self-merge when green and up to date. The rules and numbers live in the spec.

**Spec:** `docs/superpowers/specs/2026-11-29-crash-reporting-design.md`

**Goal:** crashes and script errors in Sentry (on by default, disclosed), anonymous heist stats only with consent.

## Tasks (in order)

| Issue | Task | Depends on |
|---|---|---|
| #154 | `Telemetry` autoload, scrubbing, consent settings, first-launch notice, privacy note (fake Sentry) | — |
| #155 | Real Sentry SDK in exported builds, DSN from CI, symbols | #154, #89, a Sentry account |

#91 closes when both are merged.

## Global constraints

- Only `telemetry.gd` names the Sentry singleton; CI passes without the SDK.
- No Steam IDs, names, IPs or home paths in any event.
- Nothing is sent from dev builds, headless runs, or before the first-launch notice is answered.
