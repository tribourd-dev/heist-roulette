# Privacy

What Heist Roulette sends, and how to turn it off. (Spec: `docs/superpowers/specs/2026-11-29-crash-reporting-design.md`.)

## Crash reports (on by default)

When the game crashes or hits a script error, it sends a report to [Sentry](https://sentry.io) so we can fix it:

- the error message and where in the game's code it happened;
- the game version, operating system, graphics card, and whether it's a Steam Deck;
- the last few hundred lines of the game's own log.

Before anything is sent, the game removes: user and machine names, IP addresses (Sentry is set not to store them), your home folder in file paths (replaced with `~`), and every player name in the session.

You're told about this the first time you start the game, and nothing is sent until you've answered that notice.

## Anonymous heist stats (off unless you tick it)

If you opt in, the host sends one small record per finished heist: the target, difficulty, number of players, whether there was a saboteur, who won (crew or saboteur), how long it took, what tripped the alarm, whether the police stormed in, which job it was and whether it was done, cash and how many crew objectives were done. No names, no Steam IDs, no date from your computer. We use it to balance the saboteur.

## What is never sent

Voice chat, text you type, your save file, screenshots, your Steam ID or friends list.

## Turning it off

Settings → Privacy: "Send crash reports" and "Send anonymous heist stats". Changes take effect immediately.

## Keeping

Sentry keeps events for its standard retention period (currently 30–90 days depending on plan), then deletes them.

## For contributors

- Only `scripts/autoload/telemetry.gd` talks to the crash service (a test enforces it).
- Dev builds and CI never send: there's no DSN outside exported release builds. `--telemetry` forces it on for testing against a test project.
