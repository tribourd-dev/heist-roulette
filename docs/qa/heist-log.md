# Heist log (balancing telemetry)

The **host** appends one line per finished heist to `heist_log.csv` in Godot's user folder. Nothing is uploaded.
- **Windows:** `%APPDATA%\Godot\app_userdata\Heist Roulette\heist_log.csv`
- **macOS / Linux:** see Godot's `user://` docs.

With `--log`, the host also prints `[heist_log] wrote: <row>`.

| Column | Meaning |
|---|---|
| `date` | Local date/time the heist ended |
| `level` | Target id (`bank`, `jewelry`) |
| `players` | Players in the game at the end |
| `saboteur` | `yes` if there was a saboteur (3+ players), else `no` |
| `winner` | `crew`, `saboteur`, or `none` (no saboteur: plain escaped/failed) |
| `duration_s` | Seconds from "Start heist" to the end |
| `alarm_source` | What tripped the alarm first: `guard`, `camera`, `teller`, `manager` (Jewelry Store keyholder), `civilian` (a witness reported), `case` (a display case was smashed), `door`, `other`, or `none` (never tripped) |
| `cash` | Cash secured |
| `objectives_done` / `objectives_total` | Crew objectives completed / dealt |

## Questions this answers after a playtest

Paste the CSV into a spreadsheet.

- **Saboteur win rate**: `winner` among rows with `saboteur = yes`. The target is roughly 35–50%. Much higher means the saboteur is too strong (or the police timer too short). Much lower means sabotage is too hard.
- **How alarms start**: `alarm_source`. If almost every alarm is a camera, the cameras may be too harsh; if it's always `none`, the heist may be too easy.
- **Pace**: `duration_s`. The design pillar is 8–15 minute heists.
- **Objectives**: `objectives_done / objectives_total`. Objectives that are always or never completed need retuning in `objectives.gd`.
