# Crash reporting and opt-in analytics — design

> Date: 2026-11-29 · Status: approved by the owner (2026-11-29) · Issue: #91 · Milestone: M10 Steam page + demo

## Intent

Once the demo is out, we need to know when the game breaks on players' machines and whether the saboteur is balanced, without being creepy. Crashes and script errors go to **Sentry**; anonymous **heist outcome stats** go out only if the player says yes.

## Decisions (made by the owner in conversation)

- **Crash service: Sentry**, via its official Godot SDK.
- **Analytics: heist outcomes only**: per heist, the target, difficulty, crew size, outcome, winner (crew/saboteur), duration and alarm reason. Anonymous; no Steam IDs.
- **Consent: crash reports on by default** (disclosed on first launch and switchable); **heist stats opt-in** (off until ticked).

## Goals

- Native crashes and GDScript errors arrive in Sentry with the game version, OS, GPU and a short log tail.
- Heist stats arrive as anonymous rows matching `heist_log.gd`'s CSV (#57).
- The player is told on first launch, and both switches live in Settings.
- Nothing is sent from dev builds, CI or headless runs unless explicitly enabled.

## Non-goals

- Player tracking, funnels, session lengths, ads or marketing attribution.
- Server-side gameplay logic or accounts.
- Uploading full save files or screenshots.

## Anti-goals (failure even if it "works")

- **Personal data in reports**: no Steam IDs, persona names, IP addresses (Sentry's "store IP" off and server-side scrubbing on), file paths with the OS user name (scrubbed to `~`), or voice data.
- **Stats sent without consent**, or sent before the player has seen the notice.
- **A crash reporter that crashes or stalls the game**: sending is asynchronous; failures are dropped silently; nothing blocks the main thread or a heist.
- **Breaking CI or contributors without the SDK**: the project must parse and pass `tools/check.sh` with the Sentry SDK absent, the same way the Steam code handles a missing GodotSteam (no script names the `SentrySDK` singleton directly outside one service).

## Approaches considered

| | Approach | Trade-off | Decision |
|---|---|---|---|
| **A** | **Sentry Godot SDK** (GDExtension) | Native crash dumps + GDScript errors, free tier is enough for a demo, can self-host later | **Chosen** |
| B | Backtrace | Good native crash dumps; smaller free tier and more setup | Rejected |
| C | Our own endpoint | Full control; we build and run a server | Rejected |
| D | Steam crash reports only | Free, but only native crashes, awkward to read, no GDScript errors | Rejected |

For **heist stats**, Sentry isn't a good analytics store. Options:

| | Approach | Trade-off | Decision |
|---|---|---|---|
| **S1** | Send each heist row as a Sentry **event** with a `heist_stats` tag; export weekly | One service, no new backend; Sentry's quotas cap volume | **Chosen for the demo** |
| S2 | A tiny serverless endpoint (e.g. a Cloudflare Worker writing rows to storage) | Proper analytics store; something to run | Later, if S1's quota or querying hurts |

## Design

### `Telemetry` autoload

One autoload, `scripts/autoload/telemetry.gd`, is the only code that talks to the Sentry SDK (through `Engine.has_singleton` / `Engine.get_singleton`, like `SteamService`). It:

- Initialises Sentry at start-up **only if** crash reports are on, the build is an exported release (`OS.has_feature("template")` and not `debug`), the DSN is set, and it's not headless. A dev flag `--telemetry` forces it on for testing against a test project.
- Sets context: game version, `Network.PROTOCOL_VERSION`, OS, GPU name, Steam Deck yes/no, transport (enet/steam), current target and heist state. No user ids.
- Scrubs every event before sending (a `before_send` hook): removes user/IP fields, replaces the home directory in paths and messages with `~`, drops any field containing a persona name from `Network.display_name()`.
- Attaches the last 200 log lines (already printed by the game) as a breadcrumb trail.
- Sends one **heist stats** event per finished heist, only if stats consent is on, built from the same dictionary `heist_log.gd` writes (target, players, saboteur yes/no, winner, duration_s, alarm_source, cash, objectives done/total) plus difficulty. `saboteur` is a yes/no, never who.
- Records tutorial step reached / skipped (#95) the same way, under the same consent.

### Settings and consent

- Two new settings (Settings autoload, #93): `crash_reports` (default **true**) and `heist_stats` (default **false**). Shown in a new **Privacy** section of the settings menu with one-line explanations and a link to the privacy note.
- **First launch notice** (before any heist): a small dialog: "Heist Roulette sends crash reports to help us fix bugs (no personal data). You can also send anonymous heist stats to help balance the game." with a ticked "Send crash reports" box and an unticked "Send anonymous heist stats" box, and **OK**. Nothing is sent before this dialog has been answered (`profile.privacy_seen = true`).
- Turning crash reports off takes effect immediately (the SDK is closed); turning stats on/off affects the next heist.

### Privacy note

- `docs/privacy.md` (also linked from the Steam page, #87) says exactly what's collected, where (Sentry, region EU if available), how long (Sentry's default 30/90-day retention), and how to turn it off.

### Configuration

- The Sentry **DSN** is not a secret in the usual sense (it only allows sending events), but it's kept out of the repo anyway: CI injects it into exported builds from a repository secret (`SENTRY_DSN`), so forks and dev builds never send to our project.
- Releases are tagged with the git version so Sentry can group errors by build; debug symbols for native crashes are uploaded in the export job (#89).

## Open questions

1. **Crash reports on by default** in the EU: Sentry with IP storage off and scrubbing is generally treated as legitimate interest for crash diagnostics, but the owner should confirm this (a legal check before 1.0, not blocking the demo).
2. Sentry's free tier quota: if heist stats events push us over, switch stats to S2.
3. The Sentry Godot SDK's Godot 4.7.2 support and Steam Deck (Linux) build: verify when we pick it up, and pin the version like GodotSteam.

## Testing

- Unit tests with a **fake Sentry** (like `FakeSteam`): no init without consent or in dev builds; scrubbing removes user, IP, home paths and persona names; stats sent only with consent and contain no ids; turning crash reports off closes the SDK.
- A guard test that no script outside `telemetry.gd` names the Sentry singleton.
- A manual check against a Sentry test project: a forced crash (`--telemetry --crash-test`) shows up with the right context and no personal data.
