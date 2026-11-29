# Audio direction plan

> **Team note:** each task is one GitHub issue. Claim it, then follow `CLAUDE.md`: branch, GUT tests, `tools/check.sh` → `CHECK PASSED`, a PR with `Closes #N`, and self-merge when green and up to date. The rules and numbers live in the spec.

**Spec:** `docs/superpowers/specs/2026-11-29-audio-direction-design.md`

**Goal:** every interaction heard, guard and camera tells, adaptive funky heist jazz, and voice chat always on top.

## Tasks (in order)

| Issue | Task | Depends on |
|---|---|---|
| #150 | Audio foundations: buses, voice ducking, event → sound map (placeholders), loudness check, docs/audio-credits.md | — |
| #71 | SFX for every interaction (the spec's SFX list, CC0/royalty-free first pass) | #150 |
| #72 | Adaptive music: licensed royalty-free stem pack at 112 BPM, `AudioStreamSynchronized` layers + `AudioStreamInteractive` transitions | #150 |
| #120 | Voice barks: licensed TTS, data table shared with captions and localisation | #150 |

## Global constraints

- No sound differs by role; the alarm reason doesn't change the alarm sound.
- Music −6 dB and Ambience −4 dB under audible voice; nothing ducks Voice.
- Loudness: mix −16 LUFS, music −20, barks −18, UI −24; true peak ≤ −1 dBTP.
- Every file's source and licence in `docs/audio-credits.md`.
