# Privacy

What Heist Roulette sends, and how to turn it off. (Spec: `docs/superpowers/specs/2026-11-29-crash-reporting-design.md`.)

## Crash reports (on by default)

When the game crashes or hits a script error, it sends a report to [Sentry](https://sentry.io) so we can fix it:

- the error message and where in the game's code it happened;
- the game version, operating system, graphics card, and whether it's a Steam Deck;
- the last few hundred lines of the game's own log.

Before anything is sent, the game removes: user and machine names, IP addresses (Sentry is set not to store them), your home folder in file paths (replaced with `~`), and every player name in the session.

There's no first-launch question: turn it off any time in Settings → Privacy.

## Anonymous heist stats (on by default)

Unless you turn it off in Settings → Privacy, the host sends one small record per finished heist: the target, difficulty, number of players, whether there was a saboteur, who won (crew or saboteur), how long it took, what tripped the alarm, whether the police stormed in, which job it was and whether it was done, cash and how many crew objectives were done. No names, no Steam IDs, no date from your computer. We use it to balance the saboteur.

## Talking to NPCs (offline AI)

Talking to NPCs by text or voice (#383) never uses an online service. When you hold the talk key, your microphone is recorded only while the key is held, saved to a temporary file on your own PC (`user://talk/ptt.wav`, overwritten each time) and turned into text by whisper.cpp running on your PC. Only the resulting text, or the text you typed, goes to the host over the game connection, like a chat message; the audio never leaves your PC. The host's PC decides how the NPC answers with a local language model (llama.cpp on 127.0.0.1, nothing listens on the network), and each player's PC synthesises the NPC's voice locally (best-tts). Nothing about these conversations is stored or sent anywhere else.

## What is never sent

Voice chat, text you type or say to NPCs, your microphone audio, your save file, screenshots, your Steam ID or friends list.

## Turning it off

Settings → Privacy: "Send crash reports" and "Send anonymous heist stats". Changes take effect immediately.

## Keeping

Sentry keeps events for its standard retention period (currently 30–90 days depending on plan), then deletes them.

## For contributors

- Only `scripts/autoload/telemetry.gd` talks to the crash service (a test enforces it).
- Dev builds and CI never send: there's no DSN outside exported release builds. `--telemetry` forces it on for testing against a test project.
