# Accessibility

What Heist Roulette offers today (#93, #94), checked against the [Xbox Accessibility Guidelines](https://learn.microsoft.com/gaming/accessibility/guidelines) (XAG) that apply to a first-person co-op PC game. Update this table when a feature changes.

## Options (Settings → Accessibility, Controls, Audio)

| Option | Where | What it does |
|---|---|---|
| Interface size 75–150 % | Accessibility | Scales every menu and the HUD (`ui_scale`, the window's content scale) |
| Colour-blind colours | Accessibility | Red/green signals become Okabe-Ito sky blue / vermillion / yellow (`Palette`) |
| Press once instead of holding | Accessibility | E and T actions start with one press and stop with the next (or when done / looking away) |
| Easier timing | Accessibility | Every timing gauge (lock pins, the laptop's handshakes, a tie's knot): the gold zone 1.75× wider, the needle at 60 % speed (#279). The tool puzzles (#627) have their own easier rules, e.g. the security tapes' shelf shows 5 tapes instead of 8 (#634), the jammer's knobs take a wider match and 7 s before the whine (#636) |
| Sound captions | Accessibility (on by default) | `[Alarm blaring]`, `[Vault door grinds open]`, `[Handcuffs click]`, sirens, cameras, escape and bust |
| Key rebinding | Controls | Every gameplay action, keyboard or mouse; gamepad bindings stay |
| Full controller support | Controls | Every action on a gamepad / Steam Deck, stick sensitivity |
| Mouse / stick sensitivity, invert Y, field of view 60–110° | Controls | |
| Camera motion 0–100% (head bob, landing dip, sprint field of view); 0% turns all of it off, for motion sickness | Controls | Phase 5 |
| Separate volumes | Audio | Master, effects, music, voice chat |
| Push-to-talk or open mic | Voice | |

## XAG checklist

| XAG | Topic | Status | Notes |
|---|---|---|---|
| 101 | Text display | ✅ Partly | HUD text has heavy outlines; interface size up to 150 %. A minimum text size audit comes with the UI art pass (#73). |
| 102 | Contrast | ✅ | Outlined text and dark panels behind menus; the art spec reserves saturated colours for gameplay. |
| 103 | Additional channels for visual and audio cues | ✅ | Colour is never the only signal: the role card and secret corner say LOYAL/CHAOS, alarm banner is text, guards show `?`/`!`, tied players are labelled. Audio events are captioned. |
| 104 | Subtitles and captions | ✅ Partly | Sound captions for the big moments. NPC bark subtitles come with barks (#120). |
| 105 | Audio accessibility | ✅ | Separate volume sliders, mono-friendly 3D audio; voice ducking planned (#150). |
| 106 | Screen narration | ❌ | Not planned for 1.0. |
| 107 | Input | ✅ | Full rebinding, full controller support, hold-to-toggle, no rapid button mashing required (struggling is a hold). |
| 108 | Difficulty options | ✅ | Easy / Normal / Hard tiers (#85). |
| 109 | Game settings | ✅ | All options from the main menu and pause menu, before playing; saved per profile. |
| 110 | Communication experiences | ✅ Partly | Push-to-talk / open mic; voice volume. Text chat is a non-goal (proximity voice is the game); captions cover game audio. |
| 112 | UI navigation | ⚠️ | Menus work with mouse; full gamepad focus navigation in menus is a follow-up. |
| 114 | Haptics | — | No haptics yet. |
| 115 | Error messages | ✅ | Join failures and host-left messages in plain words (#59). |
| 116 | Time limits | ⚠️ | The police timer is core to the game; Easy gives more time. No pause in online play (by design). |
| 117 | Visual distractions and motion | ⚠️ | No camera shake or flashing today; the alarm beacons (#149) must stay under 3 flashes per second. |
| 118 | Photosensitivity | ✅ | Nothing flashes more than 3 times a second; keep it that way (art spec). |

## Rules for contributors

- **Colour is never the only signal.** Anything that means "danger" or "good" also has text, a shape, motion or a sound.
- Use `Palette.good/danger/loyal/chaos(Palette.enabled())` for signal colours instead of hard-coded reds and greens.
- A new important sound gets a caption in `Captions.cues()` (or, for NPC lines, the barks table).
- A new "hold" interaction goes through `player.gd`'s `_held()`, so hold-to-toggle works for it.
- No flashing faster than 3 times a second.
