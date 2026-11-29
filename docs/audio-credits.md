# Audio credits

Every audio file under `assets/audio/` and `assets/music/` is listed here: file, source, licence, author. A PR that adds audio adds its line. (Audio spec: `docs/superpowers/specs/2026-11-29-audio-direction-design.md`.)

| File | Source | Licence | Author |
|---|---|---|---|
| _none yet: sound effects are generated placeholder tones (`scripts/audio/sfx.gd`)_ | | | |

## Naming

- Heist event sounds: `assets/audio/shared/sfx_<sound>.ogg` (or `.wav`), where `<sound>` is the id in `Sfx.EVENTS`. Dropping a file with that name in replaces the placeholder; no code change needed.
- Check loudness with `tools/check_audio.sh` before committing.
