# A lemon tool each run (#336): design

**Why.** The goofy bank direction: small, readable bad luck the crew can see coming and choose to gamble on. One tool on the van's rack is a lemon each heist, and a sticker shows which one.

## Rules

- **The pick:**
  - Host, at heist start, seeded by the layout seed. There's no lemon on seed 0, so dev runs and scenarios stay as they are.
  - It picks one of `LEMONS = [lockpicks, laptop, bolt_cutters, drill]` that this van carries.
  - It's synced as `LemonTools.lemon` (a tool id, or "").
- **The sticker:**
  - Every peer draws a small yellow square on the lemon tool, on the rack and wherever it lies.
  - Looking at it, the pickup prompt says "(lemon)". The issue's "small sticker" is enough to choose by.
- **Lockpicks: snap on the third miss.**
  - Each missed pin (the picker's own client, as the pins are) is reported to the host.
  - On the third miss in a heist, the picks snap: dropped, hidden, and out of play.
  - A spare set (not a lemon) is back on the van rack `SPARE_TIME` = 30 s later.
- **Laptop: blue-screens until someone smacks it.**
  - The first time anyone starts the security panel's hack with it, it blue-screens. The panel's offer says "Blue screen! Smack it (LMB)" and the hack can't finish.
  - The holder presses LMB to smack it: one smack fixes it, a small clatter (noise 4 m). It's fine for the rest of the heist.
- **Bolt cutters: squeak loudly.**
  - Every time someone starts a cut with them, guards within `SQUEAK_RADIUS` = 9 m hear it. A plain cut is quiet.
- **Drill: sticks at full heat.**
  - Once the lemon drill's heat reaches full, it can't cool for `STICK_TIME` = 5 s.
  - Drilling on keeps it in the red, so it jumps off sooner (DrillHeat's existing jump-off).

## No soft lock (the acceptance)

Every barrier keeps its answer. This holds by construction, so no per-level audit is needed:

- The snapped picks always come back as a spare.
- The laptop is always fixable.
- The cutters only make noise.
- The drill only takes longer.

## Shape

- `scripts/gameplay/lemon_tools.gd` (`LemonTools`, a child of the Heist):
  - pure rules: `pick`, `snaps`, and `sticky` for the drill;
  - host state: misses, the blue screen, the spare timer;
  - the sticker.
- Small hooks:
  - `heist.gd`: create, reset and pick; the panel's offer; `request_hold_start` for the squeak.
  - `player.gd`: report a missed pin; LMB smacks a blue-screened laptop.
  - `drill_heat.gd`: no cooling while stuck.
  - The tool prompt.
- Heist events: `lemon_snapped`, `laptop_bluescreen`, `laptop_smacked`, `lemon_squeak`. Each gets a sound entry and blooper-reel lines.
- Host-authoritative; the misses are judged where they're made, as the pins are.

## Tests

- GUT:
  - the seeded pick: none on seed 0, deterministic, only tools the van carries;
  - the snap on the third miss and the spare coming back;
  - the blue screen and the smack;
  - the squeak's noise;
  - the drill's stick.
- A scenario with real input: a forced lemon (a `--lemon=ID` dev flag) for the lockpicks and the laptop.
