# Audio credits

Every audio file under `assets/audio/` and `assets/music/` is listed here: file, source, licence, author. A PR that adds audio adds its line. (Audio spec: `docs/superpowers/specs/2026-11-29-audio-direction-design.md`.)

| File | Source | Licence | Author |
|---|---|---|---|
| `assets/audio/shared/sfx_camera_zap.ogg` | Kenney Interface/Sci-Fi Sounds: `laserSmall_002.ogg` | CC0 1.0 | Kenney (kenney.nl) |
| `assets/audio/shared/sfx_emp_blast.ogg` | Kenney Interface/Sci-Fi Sounds: `lowFrequency_explosion_000.ogg` | CC0 1.0 | Kenney (kenney.nl) |
| `assets/audio/shared/sfx_laser_trip.ogg` | Kenney Interface/Sci-Fi Sounds: `laserRetro_001.ogg` | CC0 1.0 | Kenney (kenney.nl) |
| `assets/audio/shared/sfx_keycard_beep.ogg` | Kenney Interface/Sci-Fi Sounds: `confirmation_002.ogg` | CC0 1.0 | Kenney (kenney.nl) |
| `assets/audio/shared/sfx_keycard_clone.ogg` | Kenney Interface/Sci-Fi Sounds: `computerNoise_001.ogg` | CC0 1.0 | Kenney (kenney.nl) |
| `assets/audio/shared/sfx_cameras_off.ogg` | Kenney Interface/Sci-Fi Sounds: `switch_003.ogg` | CC0 1.0 | Kenney (kenney.nl) |
| `assets/audio/shared/sfx_cameras_on.ogg` | Kenney Interface/Sci-Fi Sounds: `switch_005.ogg` | CC0 1.0 | Kenney (kenney.nl) |
| `assets/audio/shared/sfx_camera_jam.ogg` | Kenney Interface/Sci-Fi Sounds: `glitch_002.ogg` | CC0 1.0 | Kenney (kenney.nl) |
| `assets/audio/shared/sfx_tool_pickup.ogg` | Kenney Interface/Sci-Fi Sounds: `select_003.ogg` | CC0 1.0 | Kenney (kenney.nl) |
| `assets/audio/shared/sfx_tool_drop.ogg` | Kenney Interface/Sci-Fi Sounds: `drop_002.ogg` | CC0 1.0 | Kenney (kenney.nl) |
| `assets/audio/shared/sfx_tool_handover.ogg` | Kenney Interface/Sci-Fi Sounds: `pluck_001.ogg` | CC0 1.0 | Kenney (kenney.nl) |
| `assets/audio/shared/sfx_lock_pick.ogg` | Kenney Interface/Sci-Fi Sounds: `tick_002.ogg` | CC0 1.0 | Kenney (kenney.nl) |
| `assets/audio/shared/sfx_handcuffs.ogg` | Kenney Interface/Sci-Fi Sounds: `impactMetal_000.ogg` | CC0 1.0 | Kenney (kenney.nl) |
| `assets/audio/shared/sfx_cuffs_off.ogg` | Kenney Interface/Sci-Fi Sounds: `impactMetal_002.ogg` | CC0 1.0 | Kenney (kenney.nl) |
| `assets/audio/shared/sfx_drill_done.ogg` | Kenney Interface/Sci-Fi Sounds: `bong_001.ogg` | CC0 1.0 | Kenney (kenney.nl) |
| `assets/audio/shared/sfx_door_break.ogg` | Kenney Interface/Sci-Fi Sounds: `impactMetal_003.ogg` | CC0 1.0 | Kenney (kenney.nl) |
| `assets/audio/shared/sfx_door_force.ogg` | Kenney Interface/Sci-Fi Sounds: `impactMetal_004.ogg` | CC0 1.0 | Kenney (kenney.nl) |
| `assets/audio/shared/sfx_gate_force.ogg` | Kenney Interface/Sci-Fi Sounds: `impactMetal_001.ogg` | CC0 1.0 | Kenney (kenney.nl) |

Sounds not listed here are still generated placeholder tones (`scripts/audio/sfx.gd`). The Kenney files were peak-normalised to −3 dBFS and re-encoded (Vorbis q5).

## Naming

- Heist event sounds: `assets/audio/shared/sfx_<sound>.ogg` (or `.wav`), where `<sound>` is the id in `Sfx.EVENTS`. Dropping a file with that name in replaces the placeholder; no code change needed.
- Check loudness with `tools/check_audio.sh` before committing.
