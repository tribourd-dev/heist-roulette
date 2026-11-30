# Aim down sights and hold-up lines — design

> Date: 2026-11-29 · Status: approved (the owner delegated the details: "however you see it working best in our game"). Anything marked **[call]** can be overruled in review. · Builds on the weapons spec (`2026-11-29-weapons-design.md`) and the held view (#262).

Owner's request: "gun models that you can actually aim down sights with, and when you hold up people there are predetermined lines you can choose from that will dictate what they do, it can apply to a crowd as well."

## Intent

A hold-up is the most heist-movie moment there is, and today it's a 0.6 s hold of F that says "Hands up!" for you. This makes it a **scene the player directs**: you raise the gun, pick what to shout, and the room answers in character. Each line is a small, readable decision (fast or long, loud or quiet, one person or the room), and the crowd's temperaments (calm, nervous, bold, nosy) finally matter when the guns come out.

## Part 1 — guns you hold and aim

- **Models:** Kenney *Blaster Kit 2.1* (CC0): `blaster-a` as the pistol, `blaster-o` (twin prongs) as the taser, texture embedded into the GLB, imported as `assets/models/shared/tool_pistol.glb` / `tool_taser.glb` (≤800 tris, the `tool_` budget). Chunky toy-like blasters suit the caper tone and the rule that nobody gets hurt **[call]**. They keep their own colours (Kenney's colour map), not the shared palette.
- **In first person** (HeldView): the weapon sits in the lower right like any tool. **No second camera or render layer [call]**: HeldView already stays inside the player's capsule (closer than its 0.4 m radius) so it can't poke through walls; aiming keeps it inside (0.2 m out). A SubViewport camera would cost a second scene render for nothing.
- **Aim down sights:** hold **RMB** / **LT** with a weapon in hand (`aim`, rebindable):
  - the gun moves to the centre, its sight on the crosshair (0.12 s ease);
  - FOV × **0.7** (eased); look sensitivity scales with it, so the aim doesn't feel twitchy;
  - walking speed × **0.55**, no sprint;
  - **sway**: the gun lags a little behind mouse/stick turns and bobs with steps (less while aiming); with the camera-motion setting at 0, no sway;
  - **kick** on a warning shot or a tase: the gun jumps up and back and recovers (0.25 s); the view kicks 1.5° up (scaled by camera motion).
  - Gameplay: aiming tightens target picking (7° → **3.5°**) and adds **+2 m** of reach (pistol 10 m, taser 9 m). It's how you single someone out of a crowd.
- **LMB / RT fires** (`fire`): with a weapon in hand it works like F (hold up / warning shot / tase). Empty hands: nothing (F stays the takedown).
- **Others see it** (third person): the weapon is in your right hand, pointed where you face; raised to eye level along your view pitch while you aim (`aiming` synced from the owner, like crouching). A shot flashes at the muzzle for everyone.

## Part 2 — hold-up lines

While **aiming the pistol**, a short list of lines appears beside the crosshair. **Wheel / D-pad left-right** picks, **F / LMB / LB / RT says it**, **1–6** say one directly. Saying a line is instant (no hold); the host decides what happens and everyone sees it as a speech bubble over you and a caption, then the target's answer.

The list depends on who's under your sights (single lines) and who's in front of you (crowd lines: people within **10 m**, in line of sight, within 60° of where you aim). Lines that can't do anything aren't listed.

### Single lines (someone under the sights)

| Line | Who | What it does |
|---|---|---|
| **"Hands up!"** | a free civilian/staff, or a guard who isn't chasing | Surrenders (hands up, out of play, can be tied). Calm/nosy/staff **20 s**, nervous **30 s**, bold **10 s** ("Fine. Ten seconds."), guard **20 s** then alarm (as today). Same as hip-fire F. |
| **"Phone. Slide it over."** | a civilian not yet searched, free or surrendered (not tied: search those by hand), within **5 m** | Gives up their phone (as a frisk: no mobile call later). A free calm/nervous/nosy one also surrenders 10 s. A **bold** one who isn't already surrendered/tied refuses ("It's a work phone!"). |
| **"Walk with me."** | a surrendered civilian/staff | Follows you at gunpoint (hands up), at most one per crew member, while you keep the pistol in hand and stay within **6 m**; their surrender timer is paused meanwhile. Replaced in the list by **"Stay here."** (stops them; the timer goes on where it paused, no top-up). |
| **"Count to a hundred."** | someone surrendered (civilian, staff or guard) | Stays put longer: calm/nosy/staff **45 s**, nervous **35 s** (loses count; still longer than their 30 s hands-up), bold **20 s** (counts fast), guard **30 s**. **Once per person per heist** ("Not falling for that twice."). |
| **"You — open the vault."** / **"…the safe."** | the keyholder (teller / manager) | She comes with you as if you'd grabbed her (from up to the pistol's range). Her panic button still goes off on the first grab, as today. |

### Crowd lines (people in front of you)

| Line | Effect | Cost |
|---|---|---|
| **"Everybody on the floor!"** | Civilians still free crouch on the floor: calm **25 s**, nervous **25 s**, nosy **20 s**; **bold run to report** unless a warning shot went off within the last **15 s** (then they comply, 15 s). Guards need a "Hands up!" of their own (review: a whole cone of guards at once was too strong). People already down aren't topped up again. | **Loud**: noise of radius **14 m** (guards out of sight come to look). 6 s cooldown. |
| **"Nobody move, nobody gets hurt."** | Every civilian freezes, hands up, **12 s**, bold ones too (reassured). Guards ignore it. | Quiet (5 m noise). Short. 6 s cooldown. |
| **"Phones on the floor. Now."** | Every civilian within **5 m** who's surrendered or on the floor gives up their phone (tied ones are searched by hand); free calm/nervous/nosy ones do too and surrender 8 s; bold free ones hide it ("What phone?"). | 6 s cooldown. |
| **Warning shot** | As today. | Alarm in stealth. |

A crowd line counts as **one** hold-up for objectives ("Hold up 3 people" needs three hold-ups, not one shout). The **warning shot** in the list is only said by F once you've moved the highlight onto it yourself (or by its number key), and F ignores a list that changed in the last 0.2 s, so a target stepping out of the sights never turns "Hands up!" into an alarm.

Everyone answers in character (a bubble each, at most **3** answers per crowd line so the room doesn't turn into a wall of text). Lines are said by the player's own voice text in yellow; answers use the NPC bubbles (NpcTalk).

### Rules and safety

- **Host-authoritative:** `HoldupLines.request_line(line, target)` (any_peer) is checked on the host: heist active, `can_act`, `move_ok` (#255), pistol in hand and aiming (the synced flag), a single target within 25° of the speaker's aim, target alive/free as the line needs, in range and line of sight, the line listed for that target (the same pure `lines_for()` the client used), and a per-speaker cooldown (1 s; crowd 6 s). Refused → nothing happens (no answer).
- No new hidden information: lines and answers are public; who said what is visible in the world.
- Tone: a comedic caper. No real-world procedure: the lines are movie clichés with jokes for answers.
- Translatable: line texts and answers live in a data table (`holdup_lines.gd`, in `extract.py` DATA_FILES); bubbles use `I18n.pack`/`I18n.show`.

## Non-goals

- Hands/arms on the gun (#69; nothing in the pipeline can rig them), reloading, ammo, recoil patterns, guard weapons.
- Voice-acted lines (captions only; recorded barks are an asset request).
- A radial wheel: a list next to the crosshair is quicker to read and to pick from a keyboard or a D-pad **[call]**.

## Acceptance criteria

1. With a pistol or taser in hand, the model is drawn in view; holding RMB/LT moves it to the sight line within 0.15 s, FOV drops to ×0.7, walking is ×0.55 and sprint is off; letting go restores all three.
2. A warning shot or tase kicks the gun and the view; the gun is back at rest within 0.3 s.
3. Another player sees the weapon in your hand, raised while you aim.
4. Aiming the pistol at a civilian shows the single lines valid for them plus the crowd lines; "Hands up!" makes a calm civilian surrender for 20 s and a bold one for 10 s, with an answer bubble.
5. "Everybody on the floor!" with three civilians in front (calm, nervous, bold) floors the first two and sends the bold one running; after a warning shot, the bold one complies.
6. "Walk with me." makes a surrendered civilian follow within 6 m; "Stay here." stops them; dropping the pistol or walking off stops them.
7. "Count to a hundred." works once per person.
8. Every line request is refused on the host without a pistol, out of range, without line of sight, for a line not listed for the target, or within the cooldown (unit tests).
9. `--dev-stealth-run`, `--dev-tools-run` and the quick scenarios stay green; a new `holdup_lines` scenario plays it with real input and saves windowed screenshots.

## Testing

`test_holdup_lines.gd` (pure `lines_for`, reactions by temperament/role, host validation, cooldowns, walk/stay, count once, crowd selection by range/LOS/cone); `test_aim.gd` (ADS pose/FOV/speed maths, sway and kick decay); the `holdup_lines` scenario (aim with RMB, pick with the wheel, say with F; windowed screenshots of the aimed pistol, the list and the answers).
