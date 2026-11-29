# Audio direction — design

> Date: 2026-11-29 · Status: approved by the owner (2026-11-29) · Issue: #66 · Milestone: M7 Vertical slice

## Intent

Sound in Heist Roulette has three jobs: **tell players what's happening** (a guard noticed you, the drill is done, the alarm is up), **carry the caper mood** (funky, a little silly, rising into chaos), and **never drown out the players**, because the game runs on proximity voice chat and bluffing. This spec sets the style, the full list of sounds, how the music adapts, and the mix rules.

## Decisions (made by the owner in conversation)

- **Music: funky heist jazz** for the first pass: upright or electric bass, brushed drums and keys while casing, building to full big-band horns at the alarm. Other styles (retro synth, orchestral spy, minimal ambience) can come later, e.g. as a per-target flavour.
- **SFX: grounded, slightly punchy.** Real-sounding drills, locks and cuffs, a bit exaggerated so they read in a busy co-op mix. The comedy comes from situations, not cartoon sounds.
- **NPC voices: short English barks** for the first pass ("Hey!", "Hands up!", "Someone call the cops!"), always captioned. Gibberish voices are a possible later option (also an answer for localisation).
- Tone overall: **comedic caper**, matching the art direction (#65).
- **Music source: a licensed royalty-free stem pack**, edited into 112 BPM loops per phase.
- **Barks: commercially licensed TTS** for the first pass (cheap to redo and to localise).

## Goals

- Every interaction and state change has a sound (list below), and every **important** one also has a caption (#94).
- Guards and cameras have clear audio **tells** before they act, so players can react.
- Music follows the heist (staging → casing → alarm → escape → reveal) without hard cuts.
- Voice chat is always intelligible: music and loud effects duck under nearby speech.
- One loudness standard so assets from different people sit together.

## Non-goals

- Licensed music.
- Full NPC dialogue or story voice-over.
- Dynamic music per player (music is the same for the whole crew; it follows the synced heist state).
- Surround mixes beyond Godot's built-in 3D panning.

## Anti-goals (failure even if it "works")

- **A sound that leaks a secret.** No sound differs by role. The saboteur's actions sound exactly like anyone else's; sounds are positional and heard by whoever is near, like everything else. Saboteur-only UI stings play only for the saboteur (as UI, not in the world).
- **Music or effects that mask voice chat.** If players have to shout over the game, the mix is wrong.
- **Alarm fatigue.** The alarm bell must not loop at full volume for the whole alarm phase; it settles under the music after its first seconds.
- **Unlicensed sounds.** Every file's source and licence is recorded (see Sourcing).

## Approaches considered (music)

| | Approach | Trade-off | Decision |
|---|---|---|---|
| **A** | **Vertical layers + transitions**: each phase is a loop of synced stems; intensity adds layers, phase changes use quantised transitions | Smooth, cheap to drive from state; needs stems composed together at one tempo | **Chosen** |
| B | Horizontal only: a different track per phase with crossfades | Simpler to compose, but crossfades between unrelated tracks sound abrupt | Rejected |
| C | Fully generative | Infinite variety, a lot of tech, and it rarely swings like real jazz | Rejected |

Godot 4.7 has what A needs: `AudioStreamSynchronized` (stems played in sync, each with its own volume) and `AudioStreamInteractive` (clips with quantised transitions).

## Music

- **Tempo and key**: all heist music at **112 BPM**, in one key family, so stems and transitions line up. Loops are 8 or 16 bars.
- **Phases and layers**:

| Phase | Clip | Layers (added by intensity) |
|---|---|---|
| Menu / staging | "Lounge" | Keys + bass; laid back |
| CASING | "Casing" | 1 bass + brushes → 2 + keys → 3 + muted guitar / vibes as risk rises |
| ALARM | "Alarm" | 1 full drums + bass → 2 + horn stabs → 3 + full horn section when the police timer is under 30 s |
| ESCAPED | "Getaway" stinger → outro | A triumphant big-band hit |
| FAILED | "Busted" stinger | A comic deflating horn |
| Reveal | "Reveal" sting | A drum roll into a crew-win or saboteur-win hit (a different hit for each, both comedic) |

- **Casing intensity** (0–3) is computed locally from synced state: a guard investigating near you, a camera that's seeing someone, a teammate being dragged, loot in transit.
- **Transitions**: CASING → ALARM on the next beat (with a short "uh-oh" pickup fill), never mid-bar silence. ALARM → ESCAPED/FAILED on the next bar.
- Music plays on the **Music** bus, so the settings slider controls it (#93).

## SFX list

Every sound is 3D and positional unless marked **UI**. Sounds tied to a synced event play on every peer from that event (the host's `heist_event`s and synced state), so everyone near it hears the same thing.

### Players

- Footsteps per floor material (marble, carpet, tile, concrete, metal), walk and sprint; a softer set while crouched later if crouching is added.
- Jump and land.
- Grab (a scuffle), being dragged (shoe squeak loop), let go (a stumble).
- Tie (zip tie zip), untie (snip), struggle (rope creak loop with grunts kept non-verbal).
- Cuffed by a guard (handcuff click + "you're nicked" bark from the guard).
- Pick up, drop, throw and catch a bag; bag lands (thud by weight: cash, gold, jewels).
- Hand a bag to a teammate (`bag_taken`).
- Secure a bag in the van (a satisfying slam into the van + a small UI cash register **UI** for the crew).

### Tools (pick up, use loop, success, fail)

- Lockpicks (`door_picked`), bolt cutters (`gate_cut`), forced gate (`gate_forced`), glass cutter (`case_cut`), smashed case (`case_smashed`, with glass shatter that guards can hear).
- Drill (start, loop with rising pitch as it nears done, finish ding) for the vault (`vault_cracked`) and safe (`safe_drilled`).
- Laptop (typing loop, success chirp; cameras off `cameras_enabled` / power down and back on).
- Keycard cloner (`keycard_cloned`), keycard door open (`keycard_door_opened`) and forced (`keycard_door_forced`).
- EMP (charge whine + zap, `emp_hit_camera`), signal jammer on a camera (`camera_jammed`), smoke (hiss), spreader (hydraulic creak).
- Broken door (`door_broken`).
- Tool picked up / dropped (`tool_picked`, `tool_dropped`).

### Level

- Vault door grinding open (`vault_cracked`, `vault_opened_by_teller`), safe opening (`safe_opened_by_keyholder`), keyholder opening (`keyholder_opened`).
- Lasers: a faint hum near the grid, a trip alarm chirp (`lasers_tripped`).
- Doors open and close; shutters dropping at the alarm (big metallic clang, matches the art spec's lockdown).
- Van: idle engine, doors, departing (`ESCAPED`).
- Room tones per target: bank lobby murmur, air conditioning, a ticking wall clock; jewelry store's quieter, glassier tone.

### Guards, cameras, civilians, police (the tells)

- **Guard suspicion**: a short rising "Hm?" bark + a quiet two-note sting when a guard starts investigating; a stronger "Hey!" + sting when they spot someone; then the alarm if they reach it.
- **Camera**: a soft servo while sweeping; a **beep that speeds up** while it's seeing someone (a clear "you have N seconds" tell); a click when disabled or jammed.
- **Civilians**: gasps and "Help!" when grabbed (`civilian_grabbed`), a phone dial and "Police? There's a robbery!" when they report (`civilian_reported`).
- **Tellers / managers**: "Okay, okay!" when grabbed (`teller_grabbed`) and when forced to open the vault/safe.
- **Hostages**: tied (`hostage_tied`), freed (`hostage_untied`, `freed`).
- **Police**: distant sirens growing closer as the police timer falls (volume and count of sirens follow `time_left`), megaphone barks near the end ("Come out with your hands up!").

### Alarm

- `alarm_raised`: an old-school bank **bell** (loud for ~3 s, then ducks −12 dB under the alarm music), plus the shutters.
- The alarm reason doesn't change the sound (it would leak who caused it).

### UI (2D, not positional)

- Menu clicks and hovers, settings changes, rebind confirm.
- Role card roulette ticking and the land (same sound for every role, so the sound never reveals a role).
- Objective done (a private soft chime only for that player), saboteur task done (only for the saboteur).
- Results screen stamps, XP and cash counters, unlock purchased.

## Voice barks (first pass)

- 3–6 short lines per situation, per NPC type (guard, teller/manager, civilian, police), 2 voices per type to start.
- Barks play as 3D sound from the NPC's head and are **captioned** (#94) with the speaker: "Guard: Hey!".
- Barks never say anything a player couldn't see or hear for themselves (no "the saboteur did it!").
- Lines live in a data table (`id`, `npc_type`, `situation`, `text`, `file`) so captions and localisation (#96) read the same source.
- Source: a commercially licensed TTS voice (owner's decision); lines are regenerated when text changes. The TTS licence goes in `docs/audio-credits.md`.

## Mix

### Buses

```
Master
├── Music          (settings: music)
├── SFX            (settings: sfx)
│   ├── World      (3D effects, footsteps, NPC barks)
│   ├── Ambience   (room tones, distant sirens)
│   └── UI
└── Voice          (settings: voice; players' proximity voice, #62)
```

The four top-level buses already exist (Settings, #93); World, Ambience and UI are added under SFX.

### Ducking (voice chat first)

- While **any player's voice is audible** to you, the **Music** bus ducks **−6 dB** and **Ambience −4 dB** (sidechain compressor keyed from the Voice bus, attack 50 ms, release 400 ms).
- The alarm bell, drill loop and other loud loops duck **−3 dB** under voice.
- Nothing ducks the Voice bus.

### Loudness targets

| What | Target |
|---|---|
| Whole game mix (measured over a typical heist) | −16 LUFS integrated, true peak ≤ −1 dBTP |
| Music stems, each phase at full intensity | −20 LUFS integrated |
| Dialogue barks | −18 LUFS, normalised per file |
| SFX one-shots | normalised by category; peaks ≤ −3 dBFS before 3D attenuation |
| UI | quiet: −24 LUFS |

### 3D attenuation

- Inverse-square-ish with a max distance per category: footsteps 15 m, tools 25 m, smashed glass and the alarm bell 50 m, barks 20 m (similar to voice: hear what's near you).
- Walls muffle world sounds the same way they muffle voice (#62): low-pass + volume drop, so audio and voice behave alike.

## Sourcing and files

- **First pass**: CC0 and royalty-free libraries (e.g. Kenney audio packs, the free GDC sound bundles), plus a licensed royalty-free jazz stem pack. Every file is listed in `docs/audio-credits.md` with source, licence and author.
- Formats: `.ogg` (Vorbis) for music and long loops, `.wav` for short one-shots; 48 kHz; mono for 3D sounds, stereo for music and UI.
- Folders and names follow ROADMAP §4 (`assets/audio/sfx/<area>/`, `assets/audio/music/<phase>/`), checked by `tools/check_assets.sh`.

## Open questions

1. Which stem pack: pick one whose licence allows game use and stem editing; record it in `docs/audio-credits.md`.
2. **Casing intensity** inputs: confirm the list above feels right in playtests; it must never hint at who is the saboteur.

## Testing

- Unit tests: the music phase/intensity function (pure: heist snapshot → phase and layer count), the event → sound map (every `heist_event` kind has a sound, guarded by a test that fails when a new event kind has none), and the bus layout.
- A loudness check script for new audio files (ffmpeg `loudnorm` measurement) in `tools/`, warning when a file is off its category target.
- Playtest checklist: voice stays clear during the alarm with all four players talking.
