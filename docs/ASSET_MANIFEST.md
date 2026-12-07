# Asset manifest

> What art and audio the game needs, where the placeholder lives today, and what a delivered asset must meet. Since 2026-12-04 every **visual** asset is built in Blender with the blender-skills pack, zero exceptions (CLAUDE.md rule 4, `docs/BLENDER_SETUP.md`); audio is still made outside this repo. Earlier entries below came from the ComfyUI pipeline.
>
> - **Master list:** issue #117 (every model, animation, VFX, sound, music and UI asset for 1.0, ticked as it lands).
> - **Style and budgets:** `docs/art/style-guide.md`, `docs/art/reference.md`, the art and audio direction specs in `docs/superpowers/specs/`.
> - **Enforcement:** `tools/check_assets.sh` (folders, names, LFS) and `tests/unit/test_asset_budgets.gd` (triangle budgets by prefix).

## Earned cosmetics: the eight award items (#443)

Placeholders built in code by `tools/blender/build_toon_kit.py` (option meshes inside `char_toon_kit.glb`, flat colours, no textures). Final art replaces the generator behind the same option ids, rigid on the same socket bone, readable at 10 m. Hats are built round the head centre for the 0.3 m base head and must keep their rim height (`rim` in the kit's `SPEC`) so the hat-over-eyes rule still holds.

| Id (award) | Placeholder today | Bone | Final art wanted |
|---|---|---|---|
| `headwear__top_hat` (Escape Artist) | Dark rounded cylinder on a brim, a ribbon in the player's headwear colour | `socket_headwear` | A slightly battered stage magician's hat; the ribbon stays tintable |
| `headwear__convict_cap` (Jailbird) | Four stacked black and white discs | `socket_headwear` | A soft striped prison pillbox cap |
| `headwear__traffic_cone` (Loudest) | Orange cone, square foot, one white band | `socket_headwear` | A scuffed road cone with a reflective band |
| `headwear__butter_hat` (Butterfingers) | Yellow block half in a white wrapper, a pat on top | `socket_headwear` | A stick of butter, wrapper peeled back, a little melted |
| `headwear__sweatband` (The Muscle) | A band in the headwear colour with two knot tails | `socket_headwear` | A towelling sweatband, tintable, knot at the back; hair shows over it |
| `headwear__ghost_hood` (Ghost) | White dome and back shell with two dark eyes | `socket_headwear` | A bedsheet ghost pushed back as a hood: scalloped hem, eye holes |
| `acc__mule_ears` (Pack Mule) | Two long brown ellipsoids with darker insides | `socket_head_top` | Floppy mule ears on a hairband |
| `acc__halo` (Suspiciously Helpful) | A gold ring floating over the head | `socket_head_top` | A slightly wonky tin halo on a wire |

## Import requirements (every 3D asset)

| Requirement | Value |
|---|---|
| Format | glTF 2.0 (`.glb`); textures embedded or beside it in the same folder |
| Scale | 1 unit = 1 m. A crew member is 1.8 m tall (the capsule in `player.tscn`) |
| Orientation | Godot convention: +Y up, the model faces **−Z** (forward) |
| Pivot | At floor level, centred on the footprint (characters: between the feet; props: bottom centre) |
| Materials | The shared palette texture `assets/textures/shared/palette.png` and the 3 shared materials in `assets/materials/shared/`. No per-asset PBR sets |
| Triangle guide (not a cap since 2026-12-02; the test only reports) | By name prefix: `char_` ≤3,000 · `mask_` ≤600 · `tool_` ≤800 · `loot_` ≤400 · `prop_` ≤300 · `kit_` ≤1,500 · `big_` ≤5,000 |
| LOD | Auto-generated on import (`meshes/generate_lods`); `char_` and `big_` must look right at LOD1 |
| Collision | Never use the render mesh. Gameplay collision stays the code-built boxes and capsules unless the asset ships a `-col` simple hull |
| Paths | `assets/<type>/<shared\|level id>/<snake_case>.<ext>`, tracked by Git LFS |
| Animation | One shared humanoid skeleton for all characters; clip names as in #117 §1 |

## Placeholders in the code today (programmer art to replace, same ids)

| Asset need | Placeholder lives in | Acceptance criteria |
|---|---|---|
| Heisting for Dummies (vault routes, #469; spec section 6) | `manual_item.gd`: a yellow box 0.22 x 0.05 x 0.28 m with a black band and a `Label3D` "HEISTING FOR DUMMIES"; `manual_view.gd` (#571): an open book drawn in code (flat paper, a yellow cover edge, a drawn spine shade), polaroids from in-game snapshots (`manual_photos.gd`), the system's serif and handwriting fonts (Georgia / Segoe Print on Windows, DejaVu on Linux). No sounds yet (`manual_read`, `manual_shut`, `manual_confiscated` and the page turn are silent) | **Model:** `item_manual` (a chunky yellow-and-black paperback, ~0.22 x 0.05 x 0.28 m, original cover art: a cartoon pigeon in a domino mask; no real book series' logo, colours, layout or tagline), shut and open (held in both hands, first person). **UI:** a paper texture for the two pages (slightly yellowed, a soft gutter shadow), a strip of masking tape and a polaroid frame (white, a little worn), a doodle or two for the margins (the pigeon). **Fonts** (licensed, OFL or similar, see `docs/DEPENDENCIES.md`): a book serif and a scruffy ballpoint handwriting face covering the shipped languages' Latin scripts; CJK falls back to Noto Sans SC. **Audio:** `page_turn` (each flip, open, shut), a guard's "Hm, what's this?" bark when he picks it up |
| The van's route board (vault routes, #466) | `route_board.gd`: three ivory boxes hanging across the cargo with `Label3D` text; "THIS ONE" and the vote pips are text | `prop_route_cards` (three hanging cards or a flip chart, each 1.2 x 0.8 m, with a style icon slot: a handshake, a cat burglar's mask, a circus tent) and a rubber stamp decal |
| The prep board's pips (vault routes, #464) | `prep_board.gd`: six 18 px coloured squares with a digit or a tick | six small layer icons (staff line, day gate, clock, man-trap, vault door, cage) in grey, gold and green |
| Tools with personality (the bank): the bucking drill, the safe's dial, the floor plug's fuse and bang | `drill_heat.gd`: the "sparks" burst repeated while the drill is in the red, a camera shake (`camera_feel.gd` `shake`), the heat meter on the HUD's timing gauge with a red zone; the jump-off is a plain ballistic throw of the drill item. `safe_ear.gd`: no picture at all (the prompt and the gauge). `charge_plug.gd`: a dark box cord with an emissive box spark and an `OmniLight3D`, the plug simply vanishes on the bang with the "dust" burst; a new small "smoke_puff" burst for the fizzle. Sounds reuse existing clips: `prop_knock` (drill jump-off), `lock_pick` (a tumbler caught), `keycard_beep` (a click lost to noise), `safe_open` (cracked), `smoke_hiss` (fizzle), `thermal_fuse` (relit, and the loop while it burns), `door_break` (the bang) | **Audio (the jokes are mostly sound):** `drill_buck` (a loop or layer over `loop_drill` rising in pitch with the heat, 0.75 → 1.0), `drill_skitter` (a 1.5 s clatter of a power tool bouncing across a hard floor and spinning down), `safe_dial_turn` (a soft ratchet loop while the dial turns), `safe_tumbler` (a crisp single click, plus a quieter "about to drop" tick as the gauge appears), `safe_click_lost` (a muffled thunk under a cartoon "tsk"), `safe_crack` (a heavy clunk and a door creak), `fuse_fizzle` (a sad descending pfft), `fuse_relight` (a match strike), `plug_bang` (a short comedic boom with rubble, heard two rooms away, not a realistic explosion). **Animation / VFX:** the drill shaking in the hands in the red and a heat glow on its bit (still missing, see VFX below); the drill skittering and spinning on the floor after it lands (today it lies where it falls); a first-person "ear to the dial" pose and a hand on the dial; a real fuse cord and spark sprite; rubble chunks and a scorched hole for the blown plug; a stagger or knock-back for anyone caught by the bang (today only what they carry flies off). **Model:** a clamp-on charge on the plug's face (`tool_thermal_charge` exists for the hand) |
| Bank night: armoured delivery (`nights/night_delivery.gd`) | Boxes: a green courier van (3.0 × 2.1 × 1.8 m, `CourierVan`) with box wheels, a cab window, two door panels and a "COURIER" `Label3D`; a grey box cart (`CashCart`); the bonus bags are the normal cash bag | `prop_courier_van` (an armoured cash-in-transit van, rear doors open, ≤ 3.0 × 2.1 × 1.8 m so the lane stays passable) and `prop_cash_cart` (a wheeled cage trolley, 1.3 × 0.6 × 0.8 m); the bags could get a courier livery (`bag_courier`) |
| Bank night: power cut (`nights/night_power_cut.gd`) | No art: lights dimmed in code. Sounds reuse `surprise_sting` (lights out) and `keycard_beep` (power back) | `sfx_power_down` (a breaker thunk and a dying hum, ~1.5 s) and `sfx_power_up` (fluorescents pinging back on, ~1.5 s); an emergency-exit sign prop that stays lit (`prop_exit_sign`) would give the dark a landmark |
| Bank night: birthday party (`nights/night_party.gd`, `nights/party_cake.gd`) | A white box table (`PartyTable`), a "HAPPY BIRTHDAY" `Label3D`, six sphere balloons on box strings, a cake of three cylinders with a glowing candle; the pop reuses `prop_knock` | `prop_party_table` (cloth, paper plates; 1.4 × 0.8 × 0.9 m), `prop_balloon` (a foil or latex balloon on a ribbon, ~0.3 m radius, four colours; a popped scrap is optional), `prop_birthday_cake` (carryable, ~0.6 m wide, reads as a cake at 10 m), a paper banner (`prop_birthday_banner`); `sfx_balloon_pop` (a sharp bang, clearly not a gunshot) and a short party-murmur loop for the mezzanine |
| Bank night: fire drill (`nights/night_fire_drill.gd`) | No art. The bell reuses `phone_ring` | `sfx_fire_bell` (a mechanical bell loop, distinct from the alarm's `alarm_bell`, played for the drill's 40 s) and a wall bell prop (`prop_fire_bell`) in the hall; a civilian "filing out" walk (hands in pockets, unhurried) |
| Saboteur levers: the van's hood and its stall (saboteur win plan) | `saboteur_levers.gd`: an invisible box on the van's front and a red "STALLED" `Label3D`; sounds reuse `drill_jam` (stall), `drill_restart` (kicked back to life) and `phone_dial` (a tip, at the pay phone) | A hood/engine panel readable as "something to tamper with" from 2–6 m; a sputter-and-die engine sound and a cough-back-to-life sound, positional at the van's front; a short handset-replaced clack for the end of a tip |
| Pay phone repair (#512): tape on a spliced or rewired cord; a splice twist and a rewire clunk | `pay_phone.gd`: a small yellow box on the cord (`_tape`); the `phone_repaired` event is silent (`Sfx.EVENTS`) | Tape wrapped round the cord, readable as "someone fixed this" at 2–3 m; splice twist ~0.5 s, quiet; rewire clunk ~0.4 s, a little louder (it is a 3 m noise), positional at the phone |
| The sting's florist van, "Petal Pushers" (#515); the call's coin drop and dial | `sting.gd`: `Sting.florist_van()`, a pale lilac box and cab, a dark periscope cylinder on the roof, a pink "PETAL PUSHERS" `Label3D` each side (no collider); the call reuses `phone_dial` (`phone_call`, 6 m) | An unmarked florist's van the size of the getaway van, a little too clean, with a periscope poking out of the roof (comedic, readable at 15 m: "that van is watching us"); flowers painted on the side. A coin drop + dial, ~1.5 s, quiet, positional at the phone |
| Voice: speaking icon over a talker's head | `voice.gd` (a green "((•))" `Label3D`, billboarded) | A small speaker/waves icon, readable at 3–20 m, distinct from nameplates; also the HUD "Talking" mark |
| Crew body, masks, colour band, outfits | **Licensed stand-in since 2026-11-30 (#68):** remote players are the rigged CC0 mannequin (`crew_body.gd` over `NpcBody`): the outfit colour on the body, the player's own colour on the joints (the band's job, now visible from every side), the locker mask on the head bone (generated full-head mask models since #282, below). Outfits keep their colour, shine and glow; the Gold trim outfit's trim isn't shown (the joints carry the player colour instead). Your own first-person view keeps its shadow-only capsule; headless keeps capsules | Reads at 20 m; mask silhouettes distinct; the band visible from behind; own body shadow-only in first person. **Met with the stand-in** (`tools/crew_contact_sheet.gd`, two-instance screenshots); final art: styled crew models on the same humanoid profile |
| Guards, civilians, staff | **Cartoon since 2026-12-01 (#333):** `toon_npc.gd` builds every NPC from primitives on the crew's kit (role looks in `ToonNpc.ROLES`, civilian height and hat/hair from the name) and poses it in code; the mannequin stand-ins below are no longer used. Earlier: **Licensed stand-ins since 2026-11-29:** rigged CC0 mannequins (below) via `scripts/npc/npc_body.gd`, tinted per role, a cap for guards and police; the capsules remain as the headless fallback | States readable without labels: patrol, suspicious, chasing, out cold, tied, hands up, cowering, calling. **Met with the cartoon bodies** for every state (`ToonBody.POSE_NAMES`, `tools/toon_npc_sheet.gd`); a final art pass replaces the mannequins with styled characters on the same humanoid profile |
| First-person hands and held tools | **Hands since 2026-11-30 (#69):** `held_view.gd` draws what you carry and `fp_hands.gd` puts gloved fists on it (`models/shared/fp_glove.glb`, generated in the local pipeline, 590 tris, mirrored for the left hand): one hand on small tools, two on big tools, both on a bag's top, a support hand on an aimed gun. Using (holding E) jiggles them; a drop lowers and a throw flicks them out of view; pick-up raises them. No arms: a rigged first-person arm needs a modeller. On small flat items (lockpicks, EMP) the hand is mostly below the screen edge | #69: an idle, use, pick-up, drop and throw pose per tool and the loot bag |
| Temperament idles (#276) | `civilian.gd` `ACTIVITIES` + `BEHAVIOUR_TELLS` with the mannequin's nearest clips: calm `Consume` (coffee), nervous `Idle_No` and `Idle_FoldArms` plus the body model turning for a glance (`look_yaw`), bold `Idle_Rail` plus a 25 % faster walk, nosy `Interact` plus the body model turning to watch unmasked crew. Staff have no temperament and show the calm poses | One looping idle per temperament that reads at 8 m without the prompt: calm relaxed weight shift (phone-free), nervous fidgeting hands and over-the-shoulder head turns, bold wide stance with hands on hips and a swagger walk, nosy craning/peering with a head look-at. Head look-at needs a neck bone target on the NPC rig (no new clip) |
| Cartoon crew and punching (#332) | `toon_body.gd` / `toon_crew.gd` (code-built primitives: capsule body, belt in the player colour, ball head with the mask, floating mitts and feet; every pose and the squash-and-stretch in code), `fp_hands.gd` mitts, `ko_stars.gd`, Vfx "bonk"/"whiff". Sounds stand in: `takedown_thud` for a bonk, `bag_throw` for a whiff | A styled cartoon character set on the same parts (body, head, mitts, feet) that keeps every pose readable at 20 m; cartoon bonk, whoosh and boing sounds (short, -16 LUFS like the rest); a dizzy-stars loop sound. Replace the stand-ins without changing `ToonBody`'s state API |
| Toon character kit (the default look since #423) | `char_toon_kit.glb` and `prop_clipboard.glb`, built by `tools/blender/build_toon_kit.py` from code-made shapes (no textures); `ToonKit` applies a saved appearance, `ToonKitSkin` draws every crew member and NPC with it (`ToonBody` still poses them), first-person mitts use its mitt mesh, and a locker mask takes the head's place. `--bean-bodies` brings back the primitives | More cosmetics per slot; textures or a styled art pass on the same skeleton and names; locker masks modelled closed at the back (some are open; their inside is drawn double-sided for now); role outfits for NPCs (staff and civilians wear random kit hats) |
| Crouch poses (new, P1) | `player.gd _update_stance` squashes the capsule | Crouch idle and walk for crew; others can tell a crouched player at a glance |
| Bank, jewelry, casino, depot environments | `scripts/levels/*_level.gd` boxes, plus a flat greybox ceiling over each building (Phase 8: `level.gd _add_ceiling`, no shadow, no collision) | Kits per the style guide; ceilings with light fittings and interior lights that keep the guards' "?" and civilians' "!" readable; same footprints as the code layout (gameplay geometry stays) |
| Architecture kit pieces (`scripts/levels/arch.gd`, first used on the bank's facade, hall and street) | Procedural meshes in flat colours: columns (12-sided shafts with box plinths and capitals), arched windows (opaque glossy "glass"), cornices and bands, pediments and gable/hip/mansard/sawtooth roofs, a glazed lantern dome, trees (low-poly blobs), lamp posts (emissive heads, no light), benches, planters, kerbs, checker marble, wall paint panels | Trim sheets or tiling materials for stone, marble, plaster, brick, roof copper and asphalt (the kit's materials can take textures, but then the batcher skips them: add triplanar textures to the shared materials instead, or extend `batch_static` to carry UVs); a modular classical kit on the same dimensions (column 0.3 m radius × 3.5 m, window bays 1.5 × 2.25 m with a 0.75 m half-round head, cornice 0.5 m, pilaster 0.6 m); a street-tree model (≤1,500 tris, trunk 0.2 m at the base, canopy from 2.8 m); a cast-iron lamp post (4.2 m) with a real light only where it matters. Collision stays as the kit builds it |
| Bank storeys (#259 rev. 2): basement, executive floor, roof | `bank_level.gd` boxes: stairs are steel ramps, railings steel bars, the deposit-box walls flat steel panels, the boiler a red box, the monitor wall three unshaded blue panels, the founder's portrait a flat panel, the bulkhead a box hut, the utility shed a walled box with a slab roof; the basement's work lights are bare `SpotLight3D`s aimed down | `kit_stairs` (stepped flights with handrails on the same ramp footprint: 1.4–1.6 m wide, ≤38°; collision stays the ramp), `kit_railing` (balustrade, see-through, 1 m), a safe-deposit wall (rows of small doors, ≤2,000 tris per 4 m), a boiler with pipes, server racks, a monitor desk, a filing cabinet, a sofa and bench, a rooftop air handler, a stairwell bulkhead with a door, a utility shed; ceiling lamps for the basement; all on the existing boxes (gameplay geometry stays) |
| Jewelry storeys (#259 rev. 2): back extension, upstairs, basement, roof, the tailor's next door | `jewelry_level.gd` boxes: stairs are steel ramps, railings steel bars, the hatches flat steel lids (`hatch.gd` lifts the box), the cutting wheel a steel box with a flat disc, the strongroom trays reuse `kit_display_base`, the tailor's suit rail a grey box, mannequins and the dress form plain knockable boxes, the bed a box, the roof sign a dark board with a gold Label3D, the boiler a red box; the tailor's shop front reuses `Storefront` | `kit_stairs` and `kit_railing` (as for the bank), a floor/roof hatch (steel lid with a padlock and hinge, ~1.4 × 2.9 m and 3.7 × 1.4 m; the open pose stands the lid up on its -z edge), a gem-cutting wheel and bench tools, a velvet strongroom tray and a vault-style strongroom door (2 m), a strongroom grille, a clothes rail with suits, a mannequin and a dress form (knockable props), a bed and wardrobe for the flat, a rooftop sign frame, a fire escape (two steel flights and landings, 1.6 m); all on the existing boxes (gameplay geometry stays) |
| Casino storeys (#259 rev. 2): hotel, kitchen, balcony and salon, surveillance, terrace, basement reserve and garage, parking structure, roof | `casino_level.gd` boxes: stairs and ramps are steel ramps, railings steel bars, the chandelier two gold boxes, the dome a flat glass box, the helipad flat boxes and an "H" label, cars, ranges, sofas, beds and the cash truck plain boxes, the surveillance screens a dark panel, the lift doors steel panels; the hotel's and casino's entrances reuse `Storefront`, the roof sign a dark board with a gold Label3D | `kit_stairs`, `kit_railing` and a wide car ramp (2.6 m), a grand staircase (2.4 m) with banisters, a chandelier, a glass atrium dome, a helipad marking, a hotel reception desk, lobby sofas and lift doors, a kitchen range and pass, a high-roller table (reusing `kit_card_table` in a darker felt is fine), a wall of surveillance screens, a hotel bed and nightstand, parked cars (3 colours), a valet stand and key board, an armoured cash truck, chip racks for the reserve, a reserve door, rooftop AC units and a cooling tower; the **architecture kit pass** is done in code (`casino_architecture.gd`: round columns, the curved bulb-lit marquee, the bar's curved hood and back bar, a round roulette table and wheel, the glazed vault and lantern, the tower's cap, facade trim and windows, palms): an art pass can swap textures and models behind those node names (`Marquee`, `BarDress`, `Roulette`, `Chandelier`, `VaultGlass`/`VaultRibs`, `AceCard`, `Palm`) |
| Tape recorder, pay phone, planning signs, security panel | **Generated models since 2026-11-30 (#271)** for the tape recorder, pay phone and security panel (plus the jewelry safe and the bank vault door), dressed over the obstacle boxes by `obstacle_dress.gd`; the planning signs are still boxes | Each recognisable from 5 m; interaction point obvious. **Met for the modelled ones** (batch 3 below); the interaction point is still the whole box (K20) |
| Loot bags, tools on the rack | **Generated models since 2026-11-29** (#262, #265; below) for all ten non-weapon tools and every loot kind; the pistol and taser are CC0 downloads (#267, below) | Value tiers distinct by shape/colour, not only by label. **Mostly met:** jewelry is a small purple bag, depot loot a wooden crate, casino count-room loot an open cash box; vault, drawer, safe, cage and petty cash share the green bag |
| SFX for every heist event | `scripts/audio/sfx.gd` `EVENTS`: Kenney CC0 files, and **since 2026-11-30 the 25 ids that were placeholder blips are generated, and so is `lock_pick`** with the local Stable Audio 3 workflow (assault_siren, camera_beep, civilian_gasp, drill_breakthrough, frisk, gunshot, hand_truck_park, hand_truck_roll, hands_up, job_done, mask_on, phone_cut, phone_dial, phone_ring, rollup_rattle, smoke_hiss, surprise_sting, takedown_thud, tape_eject, taser_zap, teller_gasp, thermal_burnout, thermal_fuse, van_depart, vent_unscrew; prompts and seeds in `docs/audio-credits.md`) | One file per sound id (`sfx_<id>.ogg`); loudness per `tools/check_audio.sh`. **Met:** no event plays a placeholder blip any more. Still wanted: the gasps (`civilian_gasp`, `teller_gasp`) and the quiet `mask_on`/`phone_cut`/`lock_pick` need a listen in a playtest; a scream for `civilian_screamed` (it reuses the gasp); quiet events (silent takedown, quiet line cut) play the same file softer and closer rather than a distinct variant |
| Looping SFX and ambience (#71) | **Generated since 2026-11-30**, played by `scripts/audio/loops.gd` from synced state: the drill and the laptop while someone uses them (`player.gd` syncs `using_tool`), a burning thermal charge, live laser grids, active cameras (servo), the van's engine once the alarm is up, police sirens rising as the timer falls (and at the assault), a room tone per target (all nine) | Seamless loops, `loop=true`, mono for 3D. **Met** for these. Still wanted: a glass-cutter or bolt-cutter loop, footsteps on metal, marble and wood, crowd murmur that follows the civilians, rain or night exteriors for outdoor approaches; the room tone plays everywhere on a target, inside or out (no per-room zones yet) |
| Desert Chemical Supply (#259): the thermal charge, Blue Ember drums, the hand truck, roll-up doors, the hazmat cage, racks, tanks, signage | `tools.gd` (`thermal_charge` reuses the smoke canister model, `item_models.gd`), `loot_bag.gd` (a blue `CylinderMesh` for kind `drum`), `hand_truck.gd` (boxes), `roll_up_door.gd` (a slatted box that slides up; an `OmniLight3D` + emissive box for the glow), `chemical_level.gd` boxes and `Label3D` signs | `tool_thermal_charge`: a fictional clamp-on canister with a fuse cap, no real device, reads at 5 m; `loot_drum`: a 0.6 × 0.85 m steel drum, cobalt-blue band and a cartoon "EMBER" flame logo, rests on the floor at the loot seat; `prop_hand_truck`: an orange two-wheeled trolley, pivot at the wheels; `kit_rollup_door` (4 × 3.5 m, slats, a padlock at the bottom centre where the glow sits); the hazmat cage mesh panels (see-through art, but they stay solid for sight in the greybox); the approved `oil_drum_proc` and `warehouse_shelf_proc` (untracked, below) are candidates for the yard drums and the racks; SFX ids `thermal_fuse` (a hissing fizz when lit; since 2026-11-30 also `loop_thermal_fuse` while it burns, `loops.gd`), `thermal_burnout` (a dull clunk as the lock drops), `rollup_rattle`, `hand_truck_roll`, `hand_truck_park` |
| Footsteps (new, P1) | none | Walk/sprint sets per surface; crouch near-silent; louder sprint matches the 9 m gameplay radius |
| Music stems | `scripts/audio/music.gd`: **generated since 2026-11-30** (Stable Audio 3, `docs/audio-credits.md`): a lounge loop, casing and alarm as three frequency-band layers of one 16-bar 112 BPM loop, and the getaway, busted and assault stingers | #72 adaptive layers. **Met** for lounge, casing, alarm and the stingers. Still wanted: the reveal stings (crew win / saboteur win; no hook in code yet), the CASING → ALARM "uh-oh" pickup fill, real composed stems if the band layers prove too subtle in playtests |
| VFX (#117 §7) | **Done in code since 2026-11-30 (#119, #289), all but the drill heat glow:** `scripts/vfx/vfx.gd` CPU particle bursts from primitives, one per heist event: drill sparks (vault, safe, keycard door, truck), glass shards and glint (cases, skylights), chain snap, splinters (doors, gates), lock-pick glint, camera static, the hacked panel's screen glow, dust (wall drilled, vent opened, truck doors spread, a thrown bag landing), smoke cloud, EMP burst, the "+$" loot pop. See them all: `tools/vfx_contact_sheet.gd`. Not done: a heat glow while the drill runs (only a burst when it finishes) | Each effect readable at 3–10 m and gone in about a second (shards 1.2 s; smoke: its duration). **Checked on the contact sheet at about 3 m, not yet at 10 m or under lockdown lighting**; an art pass may swap the meshes and materials behind the same effect names (sprite flipbooks) |
| UI art | **Theme since 2026-11-30 (#73):** `scripts/ui/ui_theme.gd` (merged into Godot's default theme at start-up, so every screen and CanvasLayer gets it): chunky rounded navy panels and buttons, a gold edge on focus and hover (gamepad), outlined text, gold sliders and bars; the role card as a rounded gold-edged panel; a "BUSTED!" stamp on failed results (`busted_stamp.gd`). No image assets: icons and a logo would come from the image pipeline later | #73 HUD, role card, reveal, menus |

## Licensed third-party assets (not generated)

| Asset | Source | Licence | In the repo | Notes |
|---|---|---|---|---|
| `models/shared/char_npc_m.glb` | Quaternius, *Universal Animation Library* (Standard), `AnimationLibrary_Godot_Standard.glb`, from opengameart.org (2026-11-29) | CC0 1.0 | Decimated | Male mannequin, 13.7k → 2,748 tris, + 46 clips |
| `models/shared/char_npc_f.glb` | Quaternius, *Universal Animation Library 2* (Standard), `Mannequin_F.glb` | CC0 1.0 | Vertices merged, decimated | Female mannequin, 14.6k → 2,776 tris, no clips |
| `models/shared/npc_anims_extra.glb` | Quaternius, *Universal Animation Library 2* (Standard), `UAL2_Standard.glb` | CC0 1.0 | Mesh removed | 43 more clips (phone, folded arms, lean, coffee…) on the armature only |

- **Retargeting:** both rigs are mapped to Godot's `SkeletonProfileHumanoid` at import (`scenes/npc/bone_map_ual1.tres`, `bone_map_ual2.tres`, written by `tools/make_npc_bone_maps.gd` and set in the `.glb.import` files). So every clip plays on both bodies, and a future character only needs the same profile.
- **Within the `char_` budget** (≤3,000 tris, `test_asset_budgets.gd`): processed in Blender by `tools/process_npc_models.py` (merge duplicate vertices, decimate; the animation file keeps only its armature). The downloads were 16 MB; the three files are now 5.6 MB.
- **Picking clips:** `tools/npc_contact_sheet.gd` renders any clips side by side.

## Generated in the local pipeline (batch 1, 2026-11-29, #262)

Made with the local ComfyUI pipeline (`F:\Claude\asset-pipeline`, outside this repo; no paid or cloud services): Z-Image-Turbo concept image (Apache-2.0) → Pixal3D mesh (MIT; DINOv3 conditioning, "Built with DINOv3") → Blender cleanup and decimation → **palette snap** (`blender/palette_snap.py`): each face takes one swatch of `palette.png`, flat normals, no embedded texture; the game puts `mat_palette` on every mesh (`scripts/gameplay/item_models.gd`). **Before a release that ships these:** the DINOv3 licence asks for a "Built with DINOv3" attribution (credits or store page, still to decide; `docs/DEPENDENCIES.md`). Specs and runs (prompts, seeds, model hashes, QC, previews) stay in the pipeline's `specs/` and `runs/<name>/b1` (lockpicks `b2`).

| Asset | Tris | Size (m, W × H × D) | Art direction in the snap | Used by |
|---|---|---|---|---|
| `models/shared/tool_drill.glb` | 790 | 0.50 × 0.37 × 0.14 | body recoloured orange | `tool_item.gd`, `held_view.gd` |
| `models/shared/tool_laptop.glb` | 790 | 0.30 × 0.23 × 0.30 | re-levelled (came out tilted 55°), brighter blue shell and green screen | same |
| `models/shared/tool_lockpicks.glb` | 590 | 0.21 × 0.12 × 0.21 | second prompt (the first tin was unreadable); laid flat, floating snap removed, brown wallet so it doesn't read as the red bolt cutters | same |
| `models/shared/tool_bolt_cutters.glb` | 790 | 0.75 × 0.26 × 0.09 | as generated | same |
| `models/shared/tool_glass_cutter.glb` | 790 | 0.24 × 0.24 × 0.30 | stood upright, cup recoloured cyan | same |
| `models/shared/tool_jammer.glb` | 790 | 0.15 × 0.26 × 0.08 | screen brightened | same |
| `models/shared/loot_bag.glb` | 390 | 0.60 × 0.47 × 0.36 | as generated (the banknotes in the prompt were lost) | `loot_bag.gd` (vault, drawer, safe, cage and petty cash), `held_view.gd` |
| `models/shared/loot_bag_light.glb` | 390 | 0.36 × 0.28 × 0.22 | the same mesh at 0.6 scale, purple: light (jewelry) loot | same |

Inspected per asset: concept image, the pipeline's beauty renders, the snapped Workbench previews, triangle count (`test_asset_budgets.gd`), size, and in game (`held_items` scenario screenshots: rack and each tool in view). Known limits: single-image reconstruction guesses the backs; the drill is a cordless drill rather than a heist "thermal drill"; facing in the world isn't art-directed (items lie as generated).

### Batch 2 (2026-11-29, #265)

Same process. Specs, runs and the exact snap commands: the pipeline's `specs/heist_batch1_snap.sh` (batch 2 at the bottom).

| Asset | Tris | Size (m, W × H × D) | Art direction in the snap | Used by |
|---|---|---|---|---|
| `models/shared/tool_keycard_cloner.glb` | 790 | 0.12 × 0.20 × 0.10 | brighter green, white card, dark screen kept apart. **Known limit:** the card is part of the mesh, so the cloner always looks loaded; only the text says whether a card was cloned | `tool_item.gd`, `held_view.gd` |
| `models/shared/tool_spreader.glb` | 790 | 0.70 × 0.61 × 0.42 | brighter yellow; reads as a heavy jaw tool rather than a real rescue spreader | same |
| `models/shared/tool_emp.glb` | 790 | 0.18 × 0.09 × 0.18 | blue like the EMP's colour; the glowing ring was lost (no emissive on the palette) | same |
| `models/shared/tool_smoke.glb` | 790 | 0.10 × 0.16 × 0.10 | second prompt (the first was a plain grey "soda can"); the orange band couldn't survive as a band on long low-poly triangles, so the body is solid orange with a black lid, pull ring and handle (looks a bit like a mug) | same |
| `models/shared/loot_crate.glb` | 390 | 0.49 × 0.39 × 0.49 | as generated (QC pass) | `loot_bag.gd` (kind `crate`, depot trucks) |
| `models/shared/loot_cash_box.glb` | 390 | 0.45 × 0.41 × 0.43 | as generated: an open box of banknotes | `loot_bag.gd` (kind `count`: on the casino count-room floor in front of the carts) |

Every model is seated by its bottom (`ItemModels.seat`): tools rest on the rack and floor, loot on the floor; before, models were centred on the item, so the tall spreader sank into the rack and the flat EMP floated. Seen in game: the `held_items` scenario (rack and all ten tools in view, 36 checks), a casino shot at the count carts, a depot shot inside the loaded truck.

### Masks (2026-11-30, #282, part 2 of #68)

The 9 locker masks as generated **full-head** masks (rubber-mask style). Hollow face masks were tried first and failed: single-image 3D turns a thin shell into a broken cup. Each mask's look in `unlocks.gd` names its model (`"model": "mask_*"`); `mask_models.gd` puts it on any mask node (capsule, crew body; the old shapes stay as the fallback), with the look's finish (some shine for gold, mirror and crown; neon's glow in each swatch's own colour). The crew body centres them on the head; your own mask stays shadow-only.

| Asset | Tris | Notes |
|---|---|---|
| `mask_plain.glb` | 590 | black balaclava, the eye slit is a recess |
| `mask_clown.glb` | 590 | second prompt (the first had a stalk for a nose); red hair |
| `mask_skull.glb` | 590 | |
| `mask_fox.glb` | 590 | a small stray "nose" piece at the back |
| `mask_gold.glb` | 590 | second prompt (the first was a hollow face); recoloured gold |
| `mask_mirror.glb` | 590 | silver egg with a gold eye band |
| `mask_neon.glb` | 590 | black helmet, cyan visor |
| `mask_graduate.glb` | 590 | white face, black mortarboard with tassel |
| `mask_crown.glb` | 572 | gold king's head and crown; floating strand removed |

Rotations were set by hand from straight axis views (`palette_snap.py` now renders `ortho_*` previews): the pipeline's box alignment can't tell which way a round head faces. Seen: `tools/crew_contact_sheet.gd` (all 9 on the crew body) and a two-instance staging screenshot (clown and fox on remote players). Known: the mannequin's head shows through a little at the top of the skull and crown masks and at the back of the clown.

### Bank furniture (2026-11-30, #70 part A)

The bank's code-built furniture boxes and props now show generated models stretched to fill each box exactly (`level.gd _furnish`, `obstacle_dress.gd attach_model`): what you see is what you bump into, and collision, navmesh, cover and sightlines are unchanged. Knocked-over props tip their model. Furniture always lays its width along the box's long side (the cafe counter turns a quarter along its wall); desks and cafe tables put their desktop or tabletop at the box's top (`ObstacleDress.TOP_AT`), so loot on a desk sits on the desk, with the monitor, lamp or cups above the box. Stretching distorts some models (the crate is 25% taller than its art on a 1.2 m cube; the plant is squeezed): next time, generate furniture at its box's proportions (counter 6 × 1.2 × 0.8, desk 2.5–3 × 1 × 1–1.2 with the desktop at the top, crate a cube).

| Asset | Tris | Dresses (bank) |
|---|---|---|
| `kit_bank_counter.glb` | 1,479 | the teller counter; the cafe counter (turned along its wall) |
| `kit_bank_desk.glb` | 1,480 | the hall desks and both office desks (monitor, lamp, papers) |
| `kit_pillar.glb` | 1,480 | the hall's two marble pillars |
| `kit_lockers.glb` | 1,480 | the staff lockers |
| `kit_cafe_table.glb` | 1,480 | the cafe tables |
| `prop_bin.glb` | 290 | the hall and vault bins (second prompt; the first looked like a bag) |
| `prop_plant.glb` | 290 | the hall plants |
| `prop_office_chair.glb` | 290 | the office chair |
| `loot_crate.glb` (#265) | 390 | the vault-room, stockroom and dock crates |

Seen in game: the hall, the office, the lockers, the stockroom and the cafe (windowed, seed 0). A generated ceiling light came out unusable; part B uses code-built glowing panels instead.

### Bank ceilings and walls (2026-11-30, #70 part B)

- **Light fittings on every target:** flat glowing panels on a 4 m grid under every building's ceiling, roofed rooms included (`level.gd light_spots`), none across a wall or pillar (`clear_of_walls`), one MultiMesh per level. Visual only: no lights, shadows or collision. Lighting dims them with the room in lockdown, so the alarm's beacons still dominate.
- **Bank wall decor** (`level.gd _decor`, flat on the walls' room faces, visual only; the wall blocks movement): `prop_bank_emblem.glb` (a gold coin plaque behind the tellers), `prop_wall_clock.glb` beside it, `prop_painting.glb` ×4 (hall south and west walls, the office). 290 tris each, generated in the local pipeline (the painting came out as a block; flattened onto the wall only its front shows). A generated notice board was unusable and dropped.

### Jewelry, casino and depot furniture (2026-11-30, #118, #287)

The same furniture dressing as the bank (models fill the existing boxes; collision, navmesh, cover and sightlines unchanged), with the bank kit reused (counter for the jewelry counter, casino bar and cage counter; desk; lockers) and new pieces, generated in the local pipeline and palette-snapped (≤1,480 tris):

| Asset | Dresses |
|---|---|
| `kit_card_table.glb` | casino card tables (green felt, chips) |
| `kit_slot_machine.glb` | casino slot machines |
| `kit_cash_cart.glb` | the count room's cash carts |
| `kit_guard_booth.glb` | the depot's guard booth |
| `kit_boxes.glb` | the jewelry stockroom's boxes (a stack of cardboard boxes) |
| `kit_display_base.glb` | the jewelry display cases' bases (purple velvet) under the glass |
| `kit_shelves_stocked.glb` | the jewelry stockroom shelves, packed with boxes (the user-approved empty `warehouse_shelf_proc` was see-through while its box blocks sight: misleading for stealth) |

Seen in game: the casino floor, slots and count room, the jewelry showroom cases and stockroom, the depot desk (the booth not in a screenshot; the test covers it). On mirrored layouts (odd seeds) every dressed model is mirrored too, so loot on a desk keeps clear of its monitor on both seeds (the depot's petty cash moved to the desk's free side). The cash cart and card table put their top at the box top (`TOP_AT`); the jewelry counter faces the showroom (a per-call facing). Stretching distorts some pieces (the stocked shelf about 3×, the box stack and the counter on the jewelry and cage counters): next time, generate them at their box's proportions. The card table's pedestal leaves a see-through gap under its top while the box blocks sight to 0.9 m. The gate, case and safe states and the hostage marking: see the next section.

### Jewelry store states (2026-11-30, #118 part C)

Built in code from primitives (`scripts/gameplay/obstacle_looks.gd`), by how each obstacle was opened (the synced `Obstacle.how`), so an art pass can swap meshes behind the same node names:

| Obstacle | Shut | Opened |
|---|---|---|
| Display case | the glass box | **cut:** the glass stays, a disc cut from the lid (the ring and the disc beside it); **smashed:** the glass is gone, shards on the velvet |
| Safe | the generated safe (#271) | stands open, door swung wide into the office and the cash bags inside (it used to vanish), turned and mirrored like the dressed safe; **drilled:** a scorch ring round the lock |
| Chained gate (jewelry, depot, training) | the gate with its chain | swings open (#229) and: **cut:** the chain gone from the gate, its ends and the padlock on the ground; **forced:** the padlock lies there still shut |

The hostage area was already marked (a red floor patch and "HOSTAGES" painted on it, `level.gd _add_hostage_area`). Seen in a windowed render of the real level (cases, open safe, cut gate). The shop front and wall decor: see the next section.

### Jewelry shop front and wall decor on every target (2026-11-30, #118 part D)

- **Shop front** (`scripts/levels/storefront.gd`, built in code, visual only): a red and cream striped awning over the jewelry store's front door on the side street, a dark name board with "Lumière Jewellers" in gold (translated), and a framed display window with jewels on a velvet shelf by the office. Mirrored with the layout.
- **Wall decor** with #70's generated models (`prop_wall_clock`, `prop_painting`): the jewelry showroom (a clock, a painting) and office (a painting), the casino (paintings either side of the entrance, a clock over the floor), the depot office (a clock) and break room (a painting).
- Seen in windowed renders of the real levels (the shop front from the side street, the showroom decor); `test_storefront_decor.gd` checks every piece hangs on a wall facing the room (or the street) on both seeds, clear of the pay phone and under the roof line. Decor is never mirror-flipped on odd seeds (a clock reads the same); the name board is a translation key the Label3D translates live. The bank's emblem stays bank-only. Wanted from the art pass: a proper awning and sign model, and a jewelry-store emblem.

### Batch 3 (2026-11-30, #271): obstacles

The model hangs under the obstacle's own box MeshInstance3D (its box mesh removed), so the collision box, the interact id, hiding when opened and the vault door's swing are unchanged. `ObstacleDress` fits the model to the box's front face (flattening only the depth), sits it on the box's bottom and turns its front away from the wall behind it (two short rays along the box's thin axis, only this level's walls). The safe and the vault door fill their box exactly: the safe's box hides the loot inside it. The training warehouse keeps its cardboard practice vault.

| Asset | Tris | Source | Art direction | Dresses |
|---|---|---|---|---|
| `models/shared/kit_pay_phone.glb` | 1,480 | AI mesh | navy body (came out near-black), black handset, silver keypad | `phone` on every target |
| `models/shared/kit_tape_recorder.glb` | 1,480 | AI mesh | more colour clusters so the recorders' green displays survive | `tapes` on every target |
| `models/shared/kit_security_panel.glb` | 1,480 | AI mesh | teal like the old box, green screen; much deeper than the 0.2 m wall box, so flattened in depth | `panel` on every target, training too |
| `models/shared/kit_safe.glb` | 1,480 | **the user-approved `office_wall_safe`** (pipeline run `h01`, hinged-box route) | snapped; per-part swatches (new `--part-swatch`): silver wheel, black keypad | `safe` (jewelry) |
| `models/shared/big_vault_door.glb` | 1,548 | hinged-box route at the doorway's exact size (2.2 × 0.5 × 3.0 m) | steel, silver wheel, black keypad | `vault` (bank) |

Seen in game (windowed, seed 0): the bank vault door, the bank security panel with the tape recorder, the bank pay phone, the jewelry safe, the casino pay phone and the depot panel. The vault's old yellow placeholder wheel is hidden once the model is on (`dress_hides`). Tests: `test_obstacle_dress.gd` (11: every target on seeds 0 and 1, exact facings on the bank, `facing_yaw` against a wall on each side, NPCs ignored, a missing model keeps the box, a swapped-out level isn't dressed). Known issue K20: the non-filling models leave solid but empty space in their box.

The approved `bank_vault_door` (2.2 × 2.2 m, a round door in a frame) wasn't used: the bank's vault doorway is 3 m tall, so it would leave a gap or stretch the round door into an oval.

**Untracked pipeline output in the shared checkout** (`assets/models/generated/`, approved 2026-11-29 but not in git): it breaks `check_assets.sh` there (subfolders, per-asset PBR textures, LOD files) and shouldn't be committed as it is. `office_wall_safe` is now `kit_safe.glb`; `industrial_crate_proc`, `oil_drum_proc` and `warehouse_shelf_proc` are good, clean models with no place in the game yet (depot set dressing would be level design: new props change cover and paths); `bank_vault_door` is superseded; `old_brick_wall` and `worn_concrete_floor` are only `.assetgen.json` files with no material next to them.

**Still to make:** styled crew models (the CC0 mannequin stands in since #68; masks are generated since #282), first-person hands with use animations (#69; the pipeline can't rig or animate); the pistol and taser can't come from this pipeline (the DINOv3 licence forbids weapons use; they are CC0 downloads since #267); distinct vault/drawer/safe loot, `kit_bank_ceiling` and the environment kits, the planning signs, the other obstacles (keycard doors, chained gates, display cases, laser grids, vents, skylights, the armored truck, the dispatch board), `prop_star_marker`, audio.

## CC0 downloads: the pistol and the taser (2026-11-29, #267)

Kenney **Blaster Kit 2.1** (CC0 1.0, kenney.nl/assets/blaster-kit, downloaded 2026-11-29). Toy-like foam blasters: they fit the caper tone and the rule that nobody gets hurt, and they're weapons the generation pipeline may not make (DINOv3 licence). The kit's shared colour map (`Textures/colormap.png`, 10 KB) is **embedded** into each GLB (a byte-level repack: no art changed), so nothing lands outside `assets/models/`; the import keeps it embedded (`gltf/embedded_image_handling=3`). `ItemModels` keeps their own colours (`OWN_TEXTURE`), scales them to hand size and puts the pivot at the bottom centre (`FIT`).

| Asset | Source file | Tris | In game (m, W × H × L) | Used by |
|---|---|---|---|---|
| `models/shared/tool_pistol.glb` | `blaster-a.glb` | 470 | 0.06 × 0.14 × 0.24 | `tool_item.gd` (rack, in hand for everyone), `held_view.gd` (first person, aim down sights) |
| `models/shared/tool_taser.glb` | `blaster-o.glb` (twin prongs) | 664 | 0.11 × 0.15 × 0.22 | same |

Inspected: the kit preview and contact sheet, triangle counts (`tool_` budget ≤800), size and facing (`test_holdup_lines.gd`), and in game (the `holdup_lines` scenario screenshots: at the hip, aimed, the taser).

**Still to make:** styled crew models (the CC0 mannequin stands in since #68; masks are generated since #282), first-person hands with use animations (#69; the pipeline can't rig or animate; the guns float in view without hands), a muzzle-flash sprite and gunshot/taser sounds (placeholders: a light flash and the existing placeholder tones), distinct vault/drawer/safe loot, `kit_bank_ceiling` and the environment kits, interactive props (tape recorder, pay phone, security panel), `prop_star_marker`, audio.

## City Museum kit (#259, greybox today)

Everything in `museum_level.gd` is boxes. Art it needs, by priority (gameplay boxes stay; models dress them):

| Id (proposed) | What | Size (m) | Notes |
|---|---|---|---|
| `kit_display_case_museum` | Museum vitrine on a plinth (dresses `case:*` here) | 1.4 × 1.05 × 0.8 | Glass top hides when open, like the jewelry cases; a gold "marked" trim variant for the job's painting |
| `prop_painting_framed` (3–4) | Framed paintings: in the cases and on gallery walls | 1.2 × 0.9, and 2.0 × 1.4 on walls | Comedic fictional art, no real works or artists |
| `prop_statue` (2–3) | Sculpture-hall statues | 1 × 2.2 × 1 | Cover-sized; silhouette must read in the dark |
| `kit_grand_stair`, `kit_balcony_railing` | The atrium's grand stair and the balcony railings | stair 2 × 6 run × 3.7 rise; rail 1.0 high | The railings must stay see-through (guards on balconies see the hall) |
| `kit_glass_lantern` | The atrium's glass roof | 15 × 12 | Walkable glass on the roof |
| `kit_skylight_frame` | The sculpture hall's skylight | 2 × 2 | Shared with the bank's skylight |
| `kit_keycard_door_staff`, `kit_fire_door` | Staff door (badge reader), red fire door | 1.8 × 3 | Swing like the other doors |
| `kit_roller_door_chained` | The loading bay's roller door with a chain | 3.7 × 3 | Bolt cutters / force, like the chained gate |
| `prop_stage_lectern`, `prop_gala_table`, `prop_bar_counter` | The gala | stage 8 × 0.4 × 2.5 | |
| `prop_archive_stacks`, `prop_crate_art` | Basement shelving and crated reserve pieces | 3 × 2.2 × 0.8; crate loot uses `crate` | |
| `kit_fire_escape` | Steel flights and landings in the alley | 2 wide | |
| `char_civilian_gala` (guest, waiter, curator), `char_registrar` | Gala dress, a waiter's white jacket, the curator's suit | 1.7 m | Waiters and the curator read as staff (their badges clone) |

## Briefs for the ComfyUI pipeline (Phase 8)

Each brief has what a generated or modelled asset needs to drop in without code changes. The general import rules above apply to all of them.

| Asset | Purpose and where it's used | Size and scale | Pivot and orientation | Budget | Textures and materials | Collision | Animation | LOD | Format | Placeholder | Acceptance |
|---|---|---|---|---|---|---|---|---|---|---|---|
| `char_crew` | Crew member, third person (`scenes/player.tscn`) | 1.8 m tall, 0.7 m across the shoulders | Between the feet; faces −Z | ≤3,000 tris | Palette texture; outfit colour from `unlocks.gd` tints one material slot; the colour band is a separate slot | Code capsule (r 0.35, h 1.8) | idle, walk, run, crouch idle and walk, jump, carry (heavy), held, tied, cuffed, hands up | LOD1 must read at 20 m | `.glb` | Capsule | Silhouette distinct crouched and standing; band visible from behind |
| `mask_*` (9) | Masks in the locker (`unlocks.gd` ids) | Fits a 0.3 m head; full-head masks (#282) | Bottom centre; faces **+Z** like every generated model (`mask_models.gd` turns it half a turn and centres it on the head) | ≤600 tris | Palette, or one metal/glow material | None | None | Auto | `.glb` | Box/sphere/prism | Each readable at 10 m; matches the locker name |
| `fp_hands` | First-person hands and held tools (#69) | Real scale at the camera (head at 1.6 m standing) | Camera origin; −Z forward | ≤4,000 tris with a tool | Palette | None | Per tool: idle, use loop, pick up, drop, throw; lockpick pin "set" flick (#228) | None | `.glb` | Nothing drawn | Never covers the crosshair or the prompt; doesn't clip at FOV 110° |
| `char_guard`, `char_police` | Guards and the arriving police (#226) | 1.8 m | Between the feet; −Z | ≤3,000 tris | Palette; police reads as police at a glance (colour and silhouette, not text) | Code capsule | patrol walk, suspicious look-around, chase run, cuffing, out cold, tied, hands up, search sweep (#224) | LOD1 at 25 m | `.glb` | Capsule and Label3D | States readable without labels |
| `char_civilian_*` | Customers and staff (`civilian.gd`) | 1.7 m | Between the feet; −Z | ≤2,500 tris | Palette; per-person colour | Code capsule | idle variants, walk, witness gasp, run, cower, held, tied, calling; **temperament idles** (Phase 6): nervous fidget, bold stand-square, nosy glance | LOD1 at 20 m | `.glb` | Capsule | Temperament readable from posture at 5 m (now only from the casing read prompt) |
| `kit_bank_ceiling` | Replaces the greybox ceiling (`level.gd _add_ceiling`) | Covers the wall AABB at 3.5 m | Bottom centre | ≤1,500 per tile set | Palette; a light-fitting variant | None (visual only) | None | Auto | `.glb` | A flat grey slab | Interiors read as indoors and stay bright enough to read NPC tells |
| `prop_star_marker` | The job's marked item (#227) | 0.3 m icon | Centre | ≤100 tris | Emissive gold | None | A slow spin | None | `.glb` or a sprite | A Label3D | Visible through the level at 15 m, not mistaken for loot value |
| `sfx_ui_tick`, `sfx_bag_drop` | A soft, dry tick as each blooper-reel line appears on the results screen (`results_screen.gd` `REEL_TICK`, at −10 dB, pitched up a step per line); a soft thud for a dropped loot bag (`bag_dropped`; not the gold cart or the statue, `Sfx.NO_DROP_THUD`). **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest.** | — | — | — | — | — | — | — | `.ogg`, 44.1 kHz, under 0.15 s for the tick | A reused clip; silence | The tick must stay pleasant five times in three seconds |
| `sfx_*` (new ids) | `civilian_screamed` (Phase 6), `police_arrived` (#226) | — | — | — | — | — | — | — | `.ogg`, 44.1 kHz | The sfx table reuses other sounds | Loudness per `tools/check_audio.sh` |

## Hillside Mansion kit (#259 rev. 2, greybox today)

The mansion (`scripts/levels/mansion_level.gd`) is built from boxes. Replacing a piece keeps its collision box: the art goes over it like the obstacle dressing (#271).

| Asset | Where | Size | Notes |
|---|---|---|---|
| `kit_mansion_wall` / `kit_mansion_window` | House walls, main and upper floor (`_wall_x/_wall_z`, base 3.7 / 7.4) | 3.5 m tall, 0.3 m thick | Pale render, cornices; windows on the façades only (the walls stay solid) |
| `kit_retaining_wall` + `kit_balustrade` | The terrace's stone face along z −22 and its balustrade (`_add_railing` at 3.7) | 3.7 m tall face; 1.0 m balustrade | Stone; balusters must read as a railing you can see over |
| `prop_french_door` (open and shut) | Three balcony doors (`BalconyDoor0..2`), the garden doors | 1.8 × 3.5 m | The shut ones are solid; the open one must read as open from the garden |
| `prop_grand_stair` | `GrandStairs` (ballroom, 2.4 m wide, 8 m run) | Over the ramp box | Steps, banisters; the ramp stays the collision |
| `prop_chandelier` | Ballroom, 6.2 m up | 2.4 m | Emissive; the ballroom's landmark |
| `prop_fountain`, `prop_statue_collector` | Lower terrace (the drive), the garden | 3 m / 2.4 m basins | The statue is a comedic likeness of a fictional collector |
| `prop_pool`, water material | `Pool` (12 × 8 m), hot tub on the roof | — | Water reads as water at night |
| `prop_car_guest`, `prop_car_vintage` | Guest parking, the garage | 2 × 1.4 × 4.4 m | Cover; vintage cars are the collector's |
| `prop_hedge`, `prop_gazebo`, `prop_garden_urn` | The garden | Hedges 1.6 m tall | Hedges must hide a crouched player |
| `prop_wine_rack`, `prop_barrel`, `prop_tasting_table` | The wine cellar | Racks 0.6 × 2 × 7 m | Cover in the cellar |
| `prop_pump`, `prop_pool_filter` | The pump room | 1.2 m | Industrial, wet |
| `prop_bed_master`, `prop_bed_guest`, `prop_dresser`, `prop_bookcase`, `prop_desk_study` | Upper floor | Their boxes | — |
| `prop_lounger`, `prop_bar_cart`, `prop_parasol`, `prop_pergola` | Sun deck and pool | Their boxes | — |
| `prop_valet_podium`, `prop_key_cabinet` | Lower terrace, the garage | 0.8 × 1.1 m / 0.8 × 1 × 1.2 m | The key cabinet holds the job's car keys |
| `char_civilian_valet`, `char_civilian_waiter`, `char_collector`, `char_civilian_guest` | NPCs | 1.7–1.8 m | Valet and waiter in uniform (staff: they carry keycards); the collector in a smoking jacket; guests in party clothes |

## Marina Yacht Club kit (#259, greybox today)

The marina (`scripts/levels/marina_level.gd`) is built from boxes. Replacing a piece keeps its collision box: the art goes over it.

| Asset | Where | Size | Notes |
|---|---|---|---|
| `kit_yacht_hull`, `kit_yacht_superstructure` | The *Golden Parachute*: hull walls (lower deck), `Keel`, salon and wheelhouse walls, the bow (visual boxes today) | 10 × 31.5 m; three decks at −3.7 / 0 / 3.7 | The map's landmark: white hull, cream superstructure, a name board at the stern ("Golden Parachute"), portholes on the lower deck |
| `prop_passerelle` (down and stowed), `prop_side_gangway` | Stern gangway (`Passerelle`), the pier's side gangway | 1.6 × 1.7 m; stair 1.6 × 6 m | The stowed passerelle stands upright on the aft deck |
| `kit_yacht_rail` | Bulwark and sun deck rails (`_add_railing`) | 1.0 m | Chrome; must stay see-through |
| `prop_jacuzzi`, `prop_sunpad`, `prop_helm`, `prop_yacht_sofa` | Sun deck, foredeck, wheelhouse, salon | Their boxes | |
| `prop_cabin_bed`, `prop_suite_bed`, `prop_galley` | Lower deck | Their boxes | |
| `kit_boardwalk`, `prop_stilt`, `kit_pontoon`, `prop_bollard`, `prop_cleat`, `prop_ladder_swim` | Boardwalk on stilts, catwalk, piers, cross pontoon, harbour ladders | Boardwalk 92 × 6 m | Planks; the catwalk under the boardwalk reads as dark and quiet |
| Water material | `C_WATER` plane at y −4.45 over the harbour floor (`WADE` −5.4) | 220 × 90 m | Opaque enough to hide the floor, a waterline on the hulls |
| `prop_motorboat`, `prop_sailboat_moored` | `Berth` boats beside the piers, `Speedboat` in the boathouse, cradled boats in the yard | 3 × 9 m; 2.2 × 6.6 m | Comedic names on the transoms |
| `prop_tender` | The owner's tender (the job: untie it) | 3.2 × 1.4 m | |
| `kit_clubhouse_wall`, `prop_bar_counter`, `prop_lockers`, `prop_card_table`, `prop_chart_table` | Clubhouse | 3.5 m walls | Nautical club: navy, brass, burgee pennants |
| `kit_display_case_trophy` | The regatta room's three trophy cases (`case:trophy*`) | 1.4 × 1.05 × 0.8 | Cups and shields inside |
| `kit_boathouse`, `prop_sail_rack`, `prop_kayak` | Boathouse, loft, alley kayak racks (the racks are the alley stairs) | Racks 1.2 × 1.1 m | The kayak stack must read as a climb |
| `prop_travel_hoist`, `prop_boat_cradle` | The boat yard | Hoist 4.4 m span | |
| `prop_lighthouse`, breakwater | Beyond the map, at the harbour mouth | 8 m | Skyline only |
| `char_bartender`, `char_member`, `char_harbourmaster`, `char_steward`, `char_yacht_owner` | NPCs | 1.7–1.8 m | Staff (bartender, member, harbourmaster, steward) read as cardholders; the owner in white |
| `sfx_footstep_wood` | Boardwalk, piers and decks use "concrete" footsteps today (FootstepAudio has tile, carpet, concrete) | — | Wood planks |

## Ironclad Depot kit (#259 rev. 2, greybox today)

The depot (`scripts/levels/depot_level.gd`) is built from boxes. Replacing a piece keeps its collision box: the art goes over it.

| Asset | Where | Size | Notes |
|---|---|---|---|
| `kit_depot_fence`, `kit_depot_fence_gate` | The perimeter fence and its gates (`Fence`, `Gate`, `TruckGate`, `StaffGate`, `RailGate`, `WeakFence`) | 2.5 m tall | Chain-link with razor wire; the weak stretch reads as patched (cable ties, a sagging post); the turnstile reads as a staff gate with a card reader; the truck gate is a wide sliding gate |
| `prop_culvert_grate` | The drainage culvert's grate on the street (`CulvertGrate`) and the duct under the fence | 1.1 × 1.05 m | A storm-drain mouth in a kerb |
| `kit_garage_hall` | The double-height garage (walls 7.2 m), its open front | 20 × 14 m | Corrugated steel, roller-door tracks over the open front, bay numbers A/B/C painted on the floor |
| `kit_catwalk`, `prop_gantry_crane` | The catwalk round the garage (`Catwalk*`), its stairs and rails; the crane rail and hoist (visual boxes today) | Catwalk 3.4 m deep, rails 1.0 m | Steel grating; must stay see-through from the bays |
| `prop_armoured_truck` | The three trucks (hollow boxes + `ArmoredTruck` doors) | 2.4 × 2.6 × 6 m | A cab at the north end, the rear doors as today |
| `kit_control_room`, `prop_monitor_wall`, `prop_radio_desk` | The control room over the office (`MonitorWall`, `RadioDesk`, its open window over the yard) | Monitor wall 3.6 × 1.8 m | The upstairs landmark: a bank of glowing CCTV screens |
| `prop_guard_tower` | The tower in the east yard (`TowerDeck`, `TowerPost`, canopy, stairs) | 6 × 4 m deck at 3.7 m | A searchlight on the rail |
| `prop_fuel_pump`, `prop_fuel_canopy`, `prop_fuel_tanker` | The fuel yard (`Pump`, `CanopyPost`, `Tanker`) | Canopy 11 × 6 m | |
| `kit_wash_bay`, `prop_wash_brushes` | The wash bay shed (`WashGantry` and the brushes, visual today) | 12 × 8 m | Big blue rotary brushes, a floor drain |
| `prop_vehicle_ramp` | The ramp down to the basement (`VehicleRamp`) and its barriers (`Barrier`, 1.25 m) | 6 × 12 m | Hazard stripes on the barriers and the lip |
| `prop_coin_sorter`, `prop_coin_sack`, `prop_coin_pallet` | The counting room's sorter (`CoinSorter`), the vault's sacks (loot kind `cage`, today the green bag) and pallets | Sorter 3 × 1.6 × 1.4 m | The basement landmark: a hopper and chutes |
| `prop_vault_grille` | The coin vault's grille (`CoinGrille`; the badge door variant uses the keycard door) | 1.7 × 3 m | |
| `prop_boxcar`, `prop_rail_track` | The rail spur and the boxcar (`Boxcar*`, `BoxcarDoor`) | 12 × 3 × 3.2 m | A sliding side door with a chain; rust red |
| `prop_comms_mast`, `prop_satellite_dish`, `prop_comms_cabinet` | The garage roof (`CommsMast`, `DishMount` + dish, `CommsCabinet`) | Mast 6 m | The roof landmark, seen from the yard |
| `prop_maintenance_stairs` | The outdoor stairs behind the garage (`MaintStairs1/2`, landings) and the alley and staff stairs | 1.6 m wide flights | Galvanised steel |
| `kit_staff_block`, `prop_lockers`, `prop_canteen_table`, `prop_vending_machine` | The locker room and canteen | 18 × 12 m | Uses the existing lockers and cafe tables today |
| `char_cook`, `char_trucker` | The canteen cook, the trucker on his tea break by the turnstile (a mug) | 1.7–1.8 m | Staff: read as cardholders (hi-vis vests) |

## One More Thing: the Founder's Statue (bank; primitives and placeholder sounds today)

| Asset | Where | Size | Notes |
|---|---|---|---|
| `prop_founder_statue` | The statue (`FounderStatue`, built from boxes, cylinders and spheres in `founder_statue.gd`) | 3.0 m wide, 1.75 m tall, 0.5 m deep | A portly gentleman in a top hat and cape, a giant coin held up in one hand, a money sack swinging from the other. Polished gold. Front is -z; the origin 0.25 m above the base's underside. Seen from behind at 0.5 m by its carrier: the back must leave gaps to peek through (between the arms and the body, above the shoulders) |
| `prop_founder_statue_dent_1..3` | The same after each crash (today: the hat squashes and tilts, the coin twists, an arm droops) | — | Blend shapes or three meshes; dents must read from 5 m |
| `prop_statue_plinth` | `StatuePlinth` by the hall's south wall, with the plaque "THE FOUNDER" | 1.4 × 0.8 × 0.6 m | Marble, a brass plaque on the hall side |
| `anim_carry_statue`, `anim_statue_stagger` | The carrier's arms (third person): hugging it; a stagger on a clang | — | Today the statue floats at the chest of the normal crew body |
| `sfx_statue_clang` | A clang | ≤ 1.2 s | A loud, comic brass CLANG with a ring; heard 25 m. **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest.** |
| `sfx_statue_wobble` (loop) | While it wobbles: `loop_statue_wobble.ogg` (Loops, rising over 2 s) | 2 s loop | A wavering metallic hum that rises until it's steadied. **Generated (#444, 2026-12-04; `docs/audio-credits.md`); needs a listen in a playtest.** |
| `sfx_statue_crash` | A crash | ≤ 2 s | Brass on marble, a long ring-out; heard 40 m. **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest.** |
| `sfx_statue_steady` | A teammate's hand or standing still | ≤ 0.5 s | A slap of a palm on metal, the ring cut short. **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest.** |
| `sfx_statue_secured` | Into the van | ≤ 2 s | A short triumphant stinger with a suspension creak. **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest.** |
| `vfx_statue_sparks`, `vfx_statue_dust` | Clang and crash (today the shared `sparks` and `dust`) | — | Gold flecks would be nice |

## Bonk and tumble (#335; placeholder sounds and procedural motion today)

| Asset | Where | Size | Notes |
|---|---|---|---|
| `sfx_bonk` | A thrown thing hits a guard or a teammate (`guard_staggered`, `teammate_bonked`, `guard_bonked`) | ≤ 0.5 s | A comic hollow BONK, a little different for a bag (soft thump), a tool (clank) and a prop (plastic bin, pot). **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest. One bonk for every object; still wanted: the bag, tool and prop variants (need a hook in `sfx.gd`).** |
| `sfx_civilian_tumble` | A customer knocked over (`civilian_bonked`) | ≤ 1 s | A yelp and a bump on the floor. **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest.** |
| `anim_npc_stagger` | A bonked guard (today the dizzy pinwheel and a 0.4 m shove) | ~1 s | Rocks back a step, hand to the head, shakes it off |
| `anim_npc_flop` | Going down: out cold, or a customer knocked over (today a 35° sideways roll of the whole body for 0.4 s before the `out` pose) | 0.4 s, then `Death01` | A sideways topple that blends into the collapse |
| `anim_npc_get_up` | A tumbled customer getting up after 2 s (today a snap back to standing) | ~0.8 s | |

## Slip and trip (#337; a code-built puddle and placeholder sounds today)

| Asset | Where | Size | Notes |
|---|---|---|---|
| `decal_spill` | The mop bucket's puddle (`slip_trip.gd _draw_spills`; today a flat translucent blue disc, which runs into the wall where the bucket stands against it) | 1.4 m across, 2.6 m once the bucket is knocked over | A decal that follows the floor and stops at walls: soapy grey water, a few bubbles, a wet sheen |
| `sfx_slip` | A trip or a slip (`tripped`, `slipped`) | ≤ 0.8 s | A squeak of a shoe, a flail, a thump. **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest.** |

## A lemon tool each run (#336; a code-built sticker and placeholder sounds today)

| Asset | Where | Size | Notes |
|---|---|---|---|
| `decal_lemon_sticker` | On tonight's lemon tool (`lemon_tools.gd`; today a flat yellow box on top of the tool) | ~9 cm square | A cartoon lemon on a peeling yellow sticker, readable from a step away |
| `sfx_lemon_snap` | Lemon lockpicks snap (`lemon_snapped`) | ≤ 0.5 s | A tinny ping and a tinkle of metal. **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest.** |
| `sfx_laptop_bluescreen` | The lemon laptop blue-screens (`laptop_bluescreen`) | ≤ 1 s | A sad descending chime. **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest.** |
| `sfx_laptop_smack` | Someone smacks it back to life (`laptop_smacked`) | ≤ 0.4 s | A flat palm on plastic, then a hopeful boot chime. **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest. 0.58 s, over the brief because of the boot chime.** |
| `sfx_cutter_squeak` | Lemon bolt cutters (`lemon_squeak`) | ≤ 0.8 s | A long rusty squeal. **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest.** |
| `ui_laptop_bluescreen` | The held laptop's screen while it's blue (today only the prompt says so) | the held view | A blue screen with a frowny face |

## The two-person gold cart (#339; code-built primitives and placeholder sounds today)

| Asset | Where | Size | Notes |
|---|---|---|---|
| `big_gold_cart` | The bank vault's gold cart (`gold_cart.gd _build_visual`; today a grey deck, four box wheels, six gold bars and a push bar) | 1.2 x 0.8 x 0.8 m | A squat steel trolley piled with gold bars, a push bar at each end; wheels that read as rolling |
| `sfx_cart_roll` | The cart rolling: `loop_cart_roll.ogg` (Loops, louder with speed) | 4 s loop | Heavy casters on marble, a little rattle of bars. **Generated (#444, 2026-12-04; `docs/audio-credits.md`); needs a listen in a playtest.** |
| `sfx_cart_lurch` | A lurch when the pushers steer apart (`cart_lurched`; delivered 2026-12-04, generated) | ≤ 0.8 s | A jolt, gold bars clanking against each other |

## Loose things are physical (#413-#415; code boxes and no impact sounds today)

| Asset | Where | Size | Notes |
|---|---|---|---|
| `furn_cafe_chair` | The bank cafe's eight chairs (`FurnitureItem` "chair"; today a seat, back and four legs from boxes) | 0.45 x 0.85 x 0.45 m | A light bentwood cafe chair; reads at a glance lying on its side |
| `furn_office_chair` | The two office desk chairs ("office_chair") | 0.55 x 0.95 x 0.55 m | A swivel chair without wheels (it tumbles as a box) |
| `furn_cone` | Queue posts in the hall and traffic cones at the dock ("cone"; today an orange cylinder) | 0.36 x 0.6 x 0.36 m | One cone model; the queue posts could get a stanchion variant later |
| `furn_parcel` | Parcels in the alley and back lane ("parcel"; today a brown box) | 0.5 x 0.35 x 0.4 m | A taped cardboard parcel with a shipping label |
| `sfx_impact_soft` | A light loose thing landing hard (`Carryable._thud`, up to 3 kg: tools, cones, light bags): `sfx_impact_soft_1..3` | ≤ 0.4 s, 3–4 variants | A thud and a rattle, pitch by mass. **Generated (#444, 2026-12-04; `docs/audio-credits.md`); needs a listen in a playtest.** |
| `sfx_impact_bag` | A loot bag or parcel landing hard (over 3 kg): `sfx_impact_bag_1..3` | ≤ 0.5 s, 3–4 variants | A heavy canvas thump, coins shifting. **Generated (#444, 2026-12-04; `docs/audio-credits.md`); needs a listen in a playtest.** |
| `sfx_impact_wood` | A chair or prop landing hard (the knock keeps `prop_knock`): `sfx_impact_wood_1..3` | ≤ 0.5 s, 3–4 variants | A clattering wooden chair; a bin's metal clang as a variant. **Generated (#444, 2026-12-04; `docs/audio-credits.md`); needs a listen in a playtest.** |
| `sfx_scrape` | A loose thing shoved along the floor: `loop_scrape.ogg` (Loops, while `Carryable.sliding`) | 1 s loop | A short scrape, by surface if cheap (one surface today). **Generated (#444, 2026-12-04; `docs/audio-credits.md`); needs a listen in a playtest.** |

## Slapstick sabotage (#341; placeholder particles and sounds today)

| Asset | Where | Size | Notes |
|---|---|---|---|
| `vfx_confetti` | A rigged bag bursting (`bag_burst`; today Vfx's "confetti": pink squares) | ~1.5 s | Many colours of paper confetti and a few streamers, drifting down slowly |
| `sfx_confetti_pop` | The burst (`bag_burst`) | ≤ 0.6 s | A party-popper bang and a paper flutter. **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest.** |



## The crew photo (#424; code-built primitives and a placeholder sound today)

| Asset | Where | Size | Notes |
|---|---|---|---|
| `sfx_photo_shutter` | The crew photo pops up on the results screen (`crew_photo_view.gd`, `SHUTTER`) | ≤ 0.4 s | A chunky film-camera shutter click with a little flash-whine; -16 LUFS like the rest. **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest.** |
| Photo props | `photo_stage.gd` `_prop()` (the crew photo and the Lineup's mugshots): cash bills and a stack, cuffs, rope, a phone, a lineup placard, soot puffs, a stand-in Founder's Statue (gold capsule) | small | Optional: cartoon versions in the toon kit's style. The real statue model could replace the stand-in |
| Photo backdrops | `photo_stage.gd` `BACKDROPS`, `_height_chart()` (the busted one is also the Lineup ballot's wall): a flat gold wall (clean), a smoky wall (loud), a police height chart (busted) | 960x540 | Optional: painted backdrops (a getaway van at sunset, a smoky bank front, a precinct lineup wall) |

## The slow-mo replay (#426; no assets yet)

| Asset | Where | Size | Notes |
|---|---|---|---|
| `sfx_slowmo_whoosh` | The replay slows down around the moment (`replay_view.gd` `WHOOSH`, where `MomentReplay.slow_from()` says it starts slowing) | ~1 s | A comic tape-slowing "wooo" whoosh; -16 LUFS. **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest.** |
| `ui_replay_frame` | The "INSTANT REPLAY" card (`replay_view.gd`, a gold-edged panel today) | 960x540 overlay | Optional: a TV-sports replay frame with a REC dot |

## Grand Bank stage 2: the vault's layers, the machines and the loot (#352; greybox boxes and labels today)

The spec's full kit list (section "Art and audio needed") lands at stage 5; these are the stage 2 pieces that exist in code as placeholders now. Collision boxes stay when art arrives.

| Asset | Where (code) | Size | Notes |
|---|---|---|---|
| `prop_staff_door` | The staff line's eight doors (`GBDoor`, `GBLayers.STAFF_DOORS`); the two teller gates are counter-height | 1.8 × 2.4 m; teller gates 1.8 × 1.0 m | "STAFF ONLY" plate, a push-bar on the staff side, a swipe reader on the public side |
| `prop_day_gate`, `prop_checkpoint_terminal` | B1 checkpoint (`day_gate`, `checkpoint_terminal`) | 1.8 × 2.4 m bars; a desk terminal 0.6 × 1.0 × 1.2 m | A heavy barred gate; a chunky beige terminal |
| `prop_timelock_gate` (spec), `prop_timelock_box`, `prop_timelock_controller` | B2 (`timelock_gate`, `timelock_box`), the server room (`timelock_controller`) | 3 × 2.4 m; a 0.5 × 0.6 m lock box; a 1.6 × 1.8 m rack | The gate wants a visible countdown dial (the bank clock's next window) |
| `prop_master_clock` (spec), `prop_wall_clock_synced` (spec) | The mezzanine's north wall (`master_clock`); 10 wall clocks (`BankClock.faces`, Label3D today) | 1.6 m face; 0.45 m | Hands driven by `BankClock.bank_time()`; the master clock has a big crank |
| `kit_mantrap` (spec), `prop_mantrap_panel`, `prop_override_button` | B2 (`mantrap_out`, `mantrap_in`, `mantrap_panel`, `mantrap_override`) | 1.8 × 2.4 m doors; a 0.8 × 0.6 m panel; a desk button | A red mushroom button in the booth, a window from the booth onto the trap |
| `prop_vault_door_round`, `prop_vault_wheel` (spec), `prop_vault_dial`, `prop_vault_thermal_lock`, `prop_vault_keyhole` | B2 (`vault_door`, `vault_wheel_w/e`, `vault_dial`, `vault_thermal`, `vault_key_w/e`) | door 3 m; handles 2.4 m apart | The wheel needs two grab points that read as "one each"; the lock by seed |
| `prop_bullion_cage` (spec), `prop_gold_bar` (spec), `prop_bullion_cart` (spec) | The vault (`CageBars`, `bullion_cage`, `cage_slot`, `gold_bar.gd`, `BullionCart`) | cage 12 × 4 × 2.4 m; bar 0.5 × 0.18 × 0.22 m; cart 0.9 × 1.0 m | A gap in the bars where a bar can be wiggled out |
| `prop_cash_hoist` (spec), `prop_dumbwaiter` (spec), `prop_lift_panel` | The hoist shaft (`CashHoist`, its platform), the dumbwaiter column, 7 panels (`LiftPanel`) | 1.6 × 1.6 m platform; 0.8 × 0.8 m car | Call/send buttons and a bell |
| `prop_deposit_bank` | The deposit hall's four banks (`DepositBank`; stage 4 makes each box its own) | 0.6 × 2.0 × 2.4 m | 3 × 10 small doors |
| `prop_key_hook`, `prop_key`, `prop_staff_badge` | Keys on hooks and desks (`KeyHook`) | 0.3 m | Each key distinct: day gate, the clerk's, the president's, the cabinet's |
| `prop_janitor_cart` | By the janitor's vent in the loans hall (`JanitorCart`) | 0.6 × 1.0 × 1.0 m | Hides the vent grate |
| `sfx_mantrap_buzzer`, `sfx_hoist_bell`, `sfx_vault_wheel_clank`, `sfx_vault_door_swing`, `sfx_clock_wind`, `sfx_clock_chime`, `sfx_timelock_open`, `sfx_cage_bar_scrape` | The rules emit `mantrap_squeezed`, `lift_arrived`, the solo wheel's noise every 1.5 s, `vault_door_opened`, `clock_wound`, `bank_phase`, `timelock_opened`, `bar_through_bars` | — | Delivered 2026-12-04 (generated): `sfx_vault_wheel_clank` (`wheel_solo`), `sfx_vault_door_swing`, `sfx_clock_wind`, `sfx_clock_chime` (`bank_phase`, everywhere), `sfx_cage_bar_scrape`. Delivered 2026-12-04 (#444, generated, played at a `spot` in their events): `sfx_mantrap_buzzer`, `sfx_hoist_bell`, `sfx_timelock_open`. Before that: placeholders from the existing set (`Sfx.EVENTS`) or silent (the buzzer, the bell, the solo wheel, the phase change and the time lock opening have nothing yet) |

## Tool puzzles: the panel, the wires, the pins, the password, the circle and the pump (#628-#632; drawn in code today)

| Need | Placeholder today | Wanted |
|---|---|---|
| The wires puzzle's panel art (splicing a cut phone line) | `scripts/ui/tool_puzzles/wires_view.gd` draws a dark board, two grey blocks (the wall box and the phone), coloured wires and their end shapes (round, square, triangle, star, diamond, cross) with `_draw` | A cartoon phone junction box, open, with stripped wire ends; each end readable by shape at a glance (colour is never the only cue); a spark burst sprite |
| Wire click-in and spark zap | No click; the spark plays `camera_zap` (`Sfx.EVENTS["wire_spark"]`) at the player | Click-in ~0.15 s, quiet, UI (not positional); spark zap ~0.3 s, a crackle with a comic fizz, positional at the phone (it is a 3 m noise) |
| The lockpicks puzzle's panel art (#629) | `scripts/ui/tool_puzzles/pins_view.gd` draws a brass block, dark shafts, zig-zag springs, flat gold pins (a tick when set) and a grey line for the pick with `_draw`; "Boing!" as text | A cartoon lock cylinder cut open: springy pins on coil springs, a toy pick under them; the binding pin readable as stiff (the others loose) without colour |
| Pin set click and the *boing* | No click; the boing plays `confetti_pop` (`Sfx.EVENTS["pin_boing"]`) at the player | Pin set: a small dry click ~0.1 s, UI. Boing: a comic spring twang ~0.4 s, positional at the door but quiet (it is not a noise guards hear) |
| The laptop password puzzle's panel art (#630) | `scripts/ui/tool_puzzles/password_view.gd` draws a blue login screen, three slots, the last guesses, and five round keys with code-drawn symbols (a cat, a cactus, a rubber duck, a donut, a sock) and their names; marks are a green tick, a yellow dot, a grey cross | A cartoon laptop login screen; five icon keys whose silhouettes read apart without colour; tick/dot/cross marks |
| Wrong password beep | Plays `mantrap_buzzer` (`Sfx.EVENTS["laptop_beep"]`) at the player | A short comic "access denied" double beep ~0.3 s, quiet, positional at the terminal (not a noise guards hear) |
| The glass cutter circle's panel art (#631) | `scripts/ui/tool_puzzles/circle_view.gd` draws a pale blue pane, a dotted circle (solid where scored), a grey cutter wheel with spokes, short grey scratches, a red suction cup with a handle, a crack meter bar with a zigzag icon | A glass pane with a chalky dotted circle; a cartoon cutter wheel; a red rubber suction cup; a crack meter that reads without colour (a crack spreading up it) |
| Glass scratch, crack and suction pop (#631) | The crack plays `lemon_snap` (`Sfx.EVENTS["glass_crack"]`; not `glass_smash`, which means an alarmed smash) at the player; no scratch or pop sound yet | A thin scratch squeal while off the line (loop, quiet); a sharp crack ~0.4 s, loud enough to carry 8 m; a rubbery *thwup* pop for the disc |
| The bolt cutters pump's panel art (#632) | `scripts/ui/tool_puzzles/pump_view.gd` draws grey cutters with red grips on a beige chain link (dark notches as it's bitten), 4 square bite pips, a strain bar with a limit line and a zigzag spring that coils tighter | Cartoon bolt cutters with chunky grips; a chain link that visibly crimps; a strain gauge that reads without colour (the spring) |
| The jammer's screen art (#636) | `scripts/ui/tool_puzzles/wave_view.gd` draws a dark green oscilloscope with a faint grid, the camera's wave (thick solid red, a little fuzz) and yours (thin dotted blue), signal bars, a hold ring, a draining bar to the whine, and two grey knobs with blue dials; "Hold it…", "JAMMED", "FEEDBACK!". The whine plays `camera_zap` (`jammer_whine` in `sfx.gd`) | The jammer's own screen bezel and two chunky knobs; a feedback whine (a rising squeal, about 0.6 s, quieter than an alarm); a soft knob click per notch |
| The drill jam's panel art (#637) | `scripts/ui/tool_puzzles/rock_view.gd` draws a grey lock plate with screws, the yellow drill swinging from its bit (red on a clank, the panel shaking), arrows at both ends, a diamond per notch; "It gives a little…", "CLANK! Easy does it", "It's free!". A clank plays `prop_knock` (`drill_clank` in `sfx.gd`) | The drill from the side, stuck in a lock; a metal clank (about 0.3 s, loud); a creak per notch loosened |
| The safe dial's panel art (#637) | `scripts/ui/tool_puzzles/safe_dial_panel.gd` draws a grey dial with tick marks that turns with the mouse, a gold pointer, a curved yellow arrow for the way to turn, and a thin waveform strip (blue hiss, a green spike at the click, red mess when masked) | A brass combination dial face with numbers; a soft tick per number turned; the click itself is the existing `safe_click` |
| The knot's panel art (#635) | `scripts/ui/tool_puzzles/knot_panel.gd` draws a tan wavy rope with a loop forming, three arrow discs (up, down, right; the next one pulsing, done ones ticked) with their words, and a green-to-red slack bar; "Tight!" or "It slipped!" | A cartoon rope tying itself over, under and through; a wriggling-hostage meter; a rope creak and a cinch sound per move |
| The tapes' panel art (#634) | `scripts/ui/tool_puzzles/tapes_view.gd` draws a grey deck with a green display (a channel symbol, "CH n · hh:mm"), a monitor with scrolling static, and cream tape labels on dark spines (a symbol, "CH n", a time or a joke), a red cross on a wrong one; a wrong tape's clip is a white stick figure dancing on blue with a caption | A VHS shelf with handwritten labels; four channel stickers that read without colour; a few short silly monitor clips (a moth, a dancing janitor, a birthday cake) |
| Wrong-tape clip sound (#634) | `tape_wrong` plays `tape_eject` | A short tinny jingle or kazoo sting from the monitor, quiet (no noise a guard hears) |
| The phone's tangle panel art (#633) | `scripts/ui/tool_puzzles/tangle_view.gd` draws a grey wall box with 4 sockets (a yellow handset icon over the phone's, grey plugs over the rest), 4 copper wires with dark edges, grey snip posts, a red cross on a snipped one, "RING!" and a shaking handset on a ring | A cluttered junction box with tangled identical wires; a socket icon set (handset, kettle, lamp, radio) that reads without text; a snip and a ring burst |
| The rewire's handset strip (#633) | `scripts/ui/tool_puzzles/rewire_view.gd` draws a grey phone body with two prongs, a yellow ring for the cradle's reach, a squiggly cord and a yellow bar handset that swings back after a clatter | A cartoon pay-phone body and handset on a curly cord; a satisfying clip-on |
| Phone ring and handset clatter (#633) | A wrong snip plays `phone_ring` (`Sfx.EVENTS["phone_ring"]`); a short drop plays `tool_drop` (`handset_clatter`) | One loud ring (~1 s) that carries about 8 m; a plastic handset clatter that carries about 3 m; a clip-on click |
| Cutter squeak and snap (#632) | A squeak plays `cutter_squeak` (`Sfx.EVENTS["cutter_squeak"]`, the lemon's squeak); the cut plays `bolt_cut` as before; no sound per bite yet | A short creaky squeak ~0.3 s that carries about 6 m; a small metal crunch per bite; the final snap |
| The sticky note (#630) | `StickyNotes` puts a yellow `WorldSign` board with "PASSWORD:" and the symbols' names on a wall near each laptop terminal (bank, Grand Bank) | A crumpled yellow sticky note decal with the three symbols doodled in pen (the words stay as text so they translate and can be read out) |
| Someone working at a prop | `PuzzleHost` bobs a small gold box at the prop and pops it on each input | A third-person "working at it" pose per tool once rigs exist (an animation note) |

## NPC voice lines (pre-recorded talk, 2026-12-03)

**The recording kit is `docs/audio/npc-voice-lines.csv`**: one row per clip (voice, situation, take, file name, line, tone), about 600 clips in 12 voices, generated from `scripts/talk/talk_lines.gd` (`tools/talk_lines.sh --write`; a unit test fails if they drift). The cast, the direction and the recording spec are in `docs/audio/npc-voice-script.md`. Files go in `assets/audio/shared/` as `talk_<voice>_<situation>_<n>.ogg` (48 kHz mono, about 0.3 s of silence each end, loudness per `tools/check_audio.sh`); barks are `talk_<voice>_bark_<situation>_<n>.ogg`. A clip that's there plays at once, no code change; until then the line is a caption and the mouth moves. `tools/talk_lines.sh` counts what's recorded per voice (`--list` names the rest).

## Talk to anyone: the bank lobby (#383)

| Asset | Where (code) | Size | Notes |
|---|---|---|---|
| `prop_velvet_rope` | The concierge's `block`/`refuse` barrier (`NpcActions`, a red box labelled STAFF ONLY today) | 1.4 × 1.0 × 0.3 m | Two brass posts and a rope; must read as "not this way" from across the hall |
| `prop_wet_floor_sign` | The janitor's `wet_floor_sign` (`NpcActions`, a yellow box today) | 0.6 × 1.0 × 0.6 m | A folding A-frame with a slipping stick figure |
| `prop_concierge_desk` | The concierge's post by the front door (`BankLevel.CONCIERGE_AT`; no desk today, so nothing changes the ways in) | about 1.4 × 1.0 × 0.6 m | A lectern with a ledger and a stamp; needs a check of the front-door route before it gets a collider |
| Concierge and janitor looks | `Concierge`, `Janitor` civilians (`staff`, ToonNpc "staff" role, a colour each) | — | Concierge: a tailcoat; janitor: overalls and a mop |
| Mouth shapes for speech | Speaking NPCs (`ToonKitSkin`: the kit's `mouth_open` key flaps while `ToonBody.is_speaking()`) | — | Optional: a few viseme shape keys (A/E/O/M-B-P/F-V) on the kit's mouth would allow lip-sync from the recorded clips; today the mouth opens and closes on a sine |

## Grand Bank stage 2b: the silhouette (#373; greybox today)

The massing that makes the Grand Bank "not a box" (spec `docs/superpowers/specs/2026-12-01-grand-bank-silhouette.md`), all built in code now as flat-coloured placeholders (`gb_silhouette.gd`, `gb_shell.gd`'s thick walls, `gb_outdoors.gd`). The colliders stay when art arrives; the art must keep inside them and keep the draw-call budget (one MultiMesh for the columns; one mesh per material for the rest).

| Asset | Where (code) | Size | Notes |
|---|---|---|---|
| `arch_great_drum`, `arch_great_dome`, `arch_lantern_great` | Over the rotunda (`GBSilhouette._great_dome`) | Drum r 9.2–10.4 m, 11.1–13.6 m, a door on the west side; dome r 10.4 m × 5 m; lantern r 1.6 m × 2 m | Eight round windows in the drum; the dome is seen from inside (the drum ledge) too: coffers |
| `arch_pavilion_drum`, `arch_pavilion_dome`, `arch_lantern_small` | Over the portico (`_pavilion`) | Drum r 2.2 m × 1.2 m; dome 2 m; lantern 1 m | The street's landmark from the van |
| `arch_column_giant` | Every column (`GBSilhouette.columns()`: 4 colonnade, 4 portico, 13 engaged) | r 0.35 m (engaged 0.3 m), 7.4 m | One mesh, instanced; a classical order, plinth to capital |
| `arch_entablature_curved`, `arch_frieze_pavilion` | On the colonnade; over the portico (`_columns`, `_pavilion`) | 0.9 × 0.5 m section; 16.6 × 0.5 m | The portico's name frieze is done: a jade panel with the name as a gold `Label3D`, **by design (owner, 2026-12-02)**; see the texture pack below. No real bank's branding |
| `arch_blind_arch_panel`, `arch_cornice` | The screen wall (`_screen_wall`): 3 on the south front, 3 on the east, the cornice at 7.4 m round the fronts and the curve | 2.4 × 4.6 m panel with a round head; 0.4 × 0.4 m cornice | Recessed look; rustication on the thick walls |
| `arch_vault_lead`, `arch_saucer_dome` | The walkable humps: the Long Room, the boardroom, the lounge (`_barrel`, `_saucer`) | 5.6 × 8 m (rise 0.75); 8 × 10 m (rise 1); r 4 m (rise 1) | Lead roofing with standing seams; keep the surface on the colliders (players walk on them) |
| `arch_lantern_glass` | Every skylight's cap (`_lantern_caps`: three on the terraces, two on the vaults' crowns) | 2.4 × 2.4 m, 0.7 m pyramid on 2.8 m posts | Glazing bars |
| `prop_iron_railing_tall`, `prop_carriage_gate_piers` | The Bullion Yard's railing and gateway (`GBOutdoors._yard`) | 2.4 m tall, 6 m gateway | Spiked iron railing |
| `prop_gangway`, `prop_balcony_iron` | The fire escape's gangway; the courts' balconies (railings from `GBShell`) | 1.8 × 3.25 m; 2 m deep balconies | Cast iron, like the fire escape |
| `prop_scaffold_plank` | The plank across Pigeon Court on the roof (`GBLinks._plank`) | 0.6 × 6.6 m, a rope rail | Wobbly, a scaffolder's board |
| `prop_pigeon_loft`, `prop_wheelie_bins`, `prop_smokers_bench`, `prop_bike_rack`, `prop_drinks_machine` | The courts (`GBOutdoors._courts`) | 1.6 × 2 × 1.4 m loft; 1.2 m bins; 1.8 m bench; 1.6 m rack; 1.9 m machine | Pigeons (an animated flock) are a stretch goal: `sfx_pigeons_flap` with them |

## Hold watch (#379; a code-drawn triangle today)

| Asset | Where | Size | Notes |
|---|---|---|---|
| `ui_hold_arrow` | The edge arrow for a guard coming while you hold (`hold_watch.gd`; today an amber triangle) | ~36 px | A footsteps glyph or a small guard silhouette with an arrow, readable at the edge of view |

## Grand Bank stage 3: people, the Clink and 2b's leftovers (#353; placeholders today)

The population reuses the cartoon bodies (`ToonNpc`: guard, staff, civilian, police); no new rigs. Everything else is code-built boxes and labels (`gb_population.gd`, `gb_clink.gd`, `gb_extras.gd`, `gb_pigeons.gd`).

| Asset | Where (code) | Size | Notes |
|---|---|---|---|
| `lettering_bank_name` | The frieze over the portico (`GBLandmarks._frieze`; `GBExtras._frieze` stands down when it exists) | the jade panel, 15.4 × 0.44 m lettering | **"THE PROSPEROUS & UNASSAILABLE BANK"**, fictional. **Done: gold `Label3D` on jade, by design (owner, 2026-12-02)**: no lettering asset wanted (see the texture pack below) |
| `prop_armoured_truck`, `prop_pallet_stack` | The Bullion Yard (`GBExtras._yard`) | 2.3 × 2.6 × 5.6 m truck; 1.2 m pallets | Solid cover: keep inside the boxes. The delivery night (stage 6) parks it in the bay |
| `prop_pigeon` (×7), `sfx_pigeons_flap`, `sfx_pigeons_coo` | Pigeon Court (`GBPigeons`) | 0.3 m birds | Pecking idle, a take-off that swirls up 13 m over 3 s; the flap is the noise a running crew makes (12 m) |
| `prop_cell_door_barred`, `sign_the_clink`, `sfx_cell_door_clang` | The Clink's door off the east corridor (`GrandBankLevel._build_clink`) | 1.8 m door | A comic jail: a bench, a "THE CLINK" sign; the clang when a prisoner arrives (event `clinked`, silent today) |
| `prop_security_console`, `prop_tape_recorder` | The control room (`GBPopulation.build`) | 1.4 × 0.9 m panel; 1 × 1.2 m cabinet | The operator's monitors: a bank of screens |
| `prop_pay_phone` | The ATM lobby | as the bank's | Reuses the bank's pay phone |
| `prop_van_brief_backing` | The van's side behind the brief board (`heist.gd`, every map) | 5 × 1.6 m | A painted board; today a dark panel so the street doesn't see mirrored text |

## Grand Bank texture and decoration pack (owner-supplied, made with ChatGPT, 2026-12-02)

Source: **owner-supplied, made with ChatGPT, 2026-12-02**. The owner holds the rights and gave it to the project; no third-party licence. All files are in `assets/textures/grand_bank/` (Git LFS), renamed to the asset conventions (the pack had `assets/grand_bank/surfaces/` and `deco/`; deco pictures now start with `deco_`). Normal maps import with `compress/normal_map=1`.

**Surfaces** (`GBSurfaces`, `gb_surfaces.gd`: box-projected UVs on the batched shell, picked by the shell's flat colour). Each is a 512 px JPG albedo plus a `_normal.png`:

| File | Finish | Used on |
|---|---|---|
| `ashlar` | Cut-stone blocks, 3.2 m repeat | Every wall (`Level.C_WALL`), the screen wall's blind panels (`GBSilhouette.C_BLIND`) |
| `travertine` | Polished stone, 2.6 m | The silhouette's stonework (`GBSilhouette.C_STONE`): drums, frieze band, pavilion |
| `setts` | Granite setts, 2.4 m | The street, lanes and yard (`Level.C_GROUND`) |
| `terrazzo` | Terrazzo tiles, 3.0 m, tinted by district | Every district floor (`GrandBankRooms.DISTRICT_COLOR`) |
| `coffer` | Coffered panels, 2.4 m | Ceilings (`Level.C_CEILING`) |
| `tread` | Checker-plate steel, 0.65 m | Steel stairs, railings and the cage (`Level.C_STEEL`) |
| (tinted) `terrazzo` + `coffer_normal` | Patina, 2.0 m: the dome's green over the terrazzo's grain, a faint panel relief | The great dome and the pavilion dome (`GBSilhouette.C_DOME`) |
| (tinted) `terrazzo` + `coffer_normal` | Lead, 1.6 m: the lead's grey, panels like standing seams | The walkable vault humps, the lantern caps (`GBSilhouette.C_LEAD`) |

**Decoration** (`GBLandmarks`, `gb_landmarks.gd`: textured quads, one mesh per picture and storey):

| File | Where |
|---|---|
| `deco_rotunda_marble` | The hall's floor medallion under the rotunda (the top-hatted bird) |
| `deco_paving` | The paving band on the front steps |
| `deco_treasurer` | The bird roundel over the portico, above the frieze |
| `deco_sun_grille` | Sunburst panels: the portico, the vestibule, the hall's side walls |
| `deco_entrance` | "Grand Hall / Public entrance" over the door |
| `deco_millwork` | The teller counter's front panels |
| `deco_clock` | The teller wall's clock |
| `deco_tellers` | "Tellers" over the counter (two) |
| `deco_copper_penny`, `deco_blue_key`, `deco_gold_clock`, `deco_air_mail`, `deco_soup_bell`, `deco_green_umbrella`, `deco_iron_ox`, `deco_parcel_crane`, `deco_red_ladder`, `deco_paint_pail`, `deco_weathercock`, `deco_last_train` | The district waymark plaques (badge name + what's there), one per district entrance or landmark (`GBLandmarks.WAYMARKS`) |

**Changed or dropped on review (no real names in the game):**
- `frieze.jpg` **is not committed**: it said "FIRST NATIONAL", a real bank's name. The frieze is now a jade panel with the bank's name, "The Prosperous & Unassailable Bank", as a gold `Label3D` (the pack's gold, `#ffdf94`) in the panel's upper band, clear of the column capitals. (Roundels either end were tried and dropped: the outer columns hid them.) **Label3D by design (owner, 2026-12-02)**: no new frieze image is wanted. The name is the translation key the small bank's sign already uses.
- **`deco_clock.jpg` and `deco_sun_grille.jpg` are edited from the owner's originals** (`clock.jpg`, `sun_grille.jpg` in the pack): they carried the initials "FNB" (First National Bank). A script filled one rectangle in each with that picture's own flat background colour (clock: x 215-300, y 165-205, `#103f39`; sun grille: x 170-310, y 760-812, `#0a2e2c`; every edge pixel of each rectangle was that colour, so the fill is seamless) and re-saved them as JPG (quality 93). Nothing else in them changed. The other 18 pictures and all 12 surface files are byte-for-byte as supplied.

**Baked English text** (not translatable): the waymark plaques (badge names and their captions, e.g. "IRON OX / MOTOR BAY"), `deco_entrance` ("GRAND HALL / PUBLIC ENTRANCE"), `deco_tellers` ("TELLERS / DEPOSITS / WITHDRAWALS") and `deco_clock` ("EST. 1928"). They are decoration: nothing in play depends on reading them, and the badges (key, envelope, ox...) carry the meaning. The text that matters for play stays translatable `Label3D`: the frieze's name, the storeys' floor signs ("B1  CASH SERVICES"...) and "BULLION RESERVE". Wanted later: text-free versions of the waymarks (badge only) with the names as `Label3D` (`docs/KNOWN_ISSUES.md`).
| ~~`prop_van_brief_backing`~~ | Retired by the dispatch van (#395): the brief hangs on its bulkhead, which backs it | — | — |

## The Pigeon Parcel dispatch van (#395; owner-supplied textures on code-built boxes)

Owner-supplied, made with ChatGPT, 2026-12-02. The pack's five images are in `assets/textures/shared/` (renamed from the pack's `assets/dispatch/` to pass `tools/check_assets.sh`), drawn on quads by `scripts/levels/dispatch_van.gd`; the van's body is code-built boxes (the pack's dimensions). The pack's copy of the Grand Bank textures was not taken from it (that work has its own branch).

| File | Where | Size (px) | Baked text (English, can't be translated) |
|---|---|---|---|
| `dispatch_van_livery.jpg` | Both sides of the van, 5.62 × 1.75 m | 1440 × 448 | "PIGEON PARCEL", "DISPATCH COMPANY", "LOCAL DELIVERY / FLEET 07" |
| `dispatch_van_header.jpg` | The bulkhead, over the brief and job boards | 960 × 170 | "DISPATCH", "FIELD OPERATIONS / UNIT 07" |
| `dispatch_van_rack.jpg` | Over the pegboard | 960 × 170 | "EQUIPMENT", "ISSUE WALL / RETURN AFTER SHIFT" |
| `dispatch_van_radio.jpg` | Over the crew radio (host: start the job) | 960 × 170 | "CREW RADIO", "HOLD TO DISPATCH" |
| `dispatch_van_toolboard.jpg` | The pegboard on the cargo's west wall, 5.39 × 1.95 m | 1400 × 560 | The 13 tool names, one under each slot, in `VAN_TOOLS` order (rack and board must change together: `test_tool_rack.gd`) |

Play-relevant text stays translatable: every tool's name and prompt, the brief, the job and tier boards, the radio's "Drive to the job" prompt (#400; "Start heist" at a parked van) are `Label3D`/HUD text through `tr()`. The baked words are decoration that repeats them (K28 in `KNOWN_ISSUES.md`). Still wanted: a van model (`big_dispatch_van`, ≤ 5,000 tris, the same 4.3 × 8.1 × 3.05 m footprint, open rear, the livery as a texture), a horn and an idle sound of its own (`loops.gd` plays `van_idle` at the green zone today), and text-free versions of the boards for translated builds.

## The ride to the job (#400; code-built placeholders today)

The pregame lobby is the moving van's cargo (`scripts/gameplay/ride.gd`). Everything outside the van is a road set built in code from vertex-coloured boxes: one static road mesh, and a 96 m street strip (buildings, lit windows, lamp posts, trees, parked cars) drawn three times end to end and slid out of the open back. Art must keep the draw-call budget: the strip is 2 meshes (trim, glow) per copy, the road 1, the passing car 2.

| Wanted | Where it goes | Today | Requirements |
|---|---|---|---|
| `loop_van_ride.ogg` | `loops.gd` `van_ride`: flat on the Ambience bus while riding | `loop_van_idle.ogg` pitched to 0.72 (`Loops.STAND_INS`) | A seamless 6–10 s loop of a box van cruising (engine, tyres on asphalt, a faint rattle), −23 LUFS like the other loops, imported with loop on; it replaces the stand-in by existing **Delivered 2026-12-04** (generated). |
| `sfx_van_brake.ogg` | The `van_braking` event (`Sfx.EVENTS`) | **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest.** | A brake squeal into a stop with a jingle of loose tools, 1.5–2 s, flat |
| `sfx_van_doors_open.ogg` | The `van_arrived` event | **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest.** | The van's rear roller door going up, 0.8–1.2 s |
| A street kit for the ride | The scrolling strip (`Ride._build_segment`) | Coloured boxes | Modular facades 8–16 m wide (shop fronts with awnings, lit windows as an emissive atlas), a lamp post, a street tree, 2–3 parked cars; ≤ 800 tris a piece; one atlas so a 96 m segment stays at most two draw calls |
| Tailgate and cargo net | Across the van's rear while riding | Boxes and a `Label3D` ("PLEASE HOLD ON") | Fits the open rear (3.96 × 2.75 m); the net see-through; the sign as translatable `Label3D` text, not baked |
| The riding pigeon, a loose parcel, hand straps, the HOLD ON sign | Inside the cargo (they hop and swing on bumps) | Boxes | Small props, ≤ 300 tris each, pivots at the top (straps, sign) and the base (parcel, pigeon) |
Play-relevant text stays translatable: every tool's name and prompt, the brief, the job and tier boards, the radio's "Start heist" prompt are `Label3D`/HUD text through `tr()`. The baked words are decoration that repeats them (K28 in `KNOWN_ISSUES.md`). Still wanted: a van model (`big_dispatch_van`, ≤ 5,000 tris, the same 4.3 × 8.1 × 3.05 m footprint, open rear, the livery as a texture), a horn and an idle sound of its own (`loops.gd` plays `van_idle` at the green zone today), and text-free versions of the boards for translated builds.

## Grand Bank stage 4: the set pieces (#354; placeholder boxes, labels and borrowed sounds today)

| Asset | Placeholder now | Needed |
|---|---|---|
| Revolving door: drum, canopy, four wings | glass boxes, a brass disc | a brass-and-glass revolving door; a clunk (jam), a whoosh (spin) |
| Pneumatic tube station (x6), Exchange dial, glass pipe, capsule | brass box, a dial plate, a glass bar, a capsule mesh | a station with a flap; a dial; a pipe run; a capsule; sounds: whoosh, thunk (now `vent_unscrew`) |
| Floor polisher, wet puddle decal | orange box on a disc, blue discs | a polisher model with a handle; a drone loop; a squeak-and-slip sound (`sfx_slip` since #444) |
| Mail conveyor belt, the flap, the mail cage | dark strip, a door box, glass panes | belt with rollers; a rubber flap; a wire cage; a motor hum, a jam bell (now `alarm_bell`) |
| Vault door sweep | — | a door-bonk thud (now `takedown_thud`) |
| Chandelier and four crystals | brass cylinders, glass drops, loot bags | a crystal chandelier; crystal loot; a crash (now `glass_smash`) |
| Forty deposit boxes, the clerk's lectern and ledger, junk items | a MultiMesh of box fronts, a lectern box, labels | box doors that swing; a ledger; small junk props (false teeth, sandwich, rubber duck...); a deposit bell; a dye-pack puff |
| Walk-in freezer door, frost overlay | white box, a pale screen tint | a freezer door with a latch; a frost overlay; thumping and shivering sounds |
| Roof sign letters (14) | Label3D letters | big metal letters; a crash on the pavement (now `door_break`) |
| The trading floor's SELL! bell and its ticker (#430) | a stack of brass boxes, a red rope, Label3D ticker strips on dark bands; the stampeding traders are toon-kit stand-ins | a big brass trading bell on a wall bracket; an LED ticker strip (or a text-free board the Label3D sits on); traders' jackets and lanyards; a bell clang (now `alarm_bell`), a crowd roar "SELL!" loop, a bowling thud (now `takedown_thud`) |
| Metal detector, ATM, boardroom table, grand piano, archive stacks, laundry cart | boxes and labels | a walk-through arch and its beep (now `camera_beep`); an ATM and its chirp; a long table; a grand piano and notes (now `surprise_sting`); rolling stacks with a crank (now `rollup_rattle`); a laundry cart |

## Grand Bank working machines and neighbour fronts (owner-supplied, made with Codex, 2026-12-02; #401)

Source: **owner-supplied, made with OpenAI Codex, 2026-12-02**. The owner holds the rights and gave it to the project; no third-party licence. Integrated in #401.

**Working machines** (`GBLandmarks._working_machines`, `gb_landmarks.gd`): three animated models in `assets/models/grand_bank/` (Git LFS), built from code by `tools/build_grand_bank_machines.py` in Blender 5.3 (`docs/DEPENDENCIES.md`). Each GLB holds one looping clip. Flat materials, no textures.

| File | Triangles | Clip | Where |
|---|---|---|---|
| `bill_counter.glb` | 2,936 | 1.0 s: three notes flip through the feed | On the counter beside teller 02 (public side), and on a jade-and-walnut cabinet in the counting room (B1) |
| `post_press.glb` | 2,636 | 2.5 s: an envelope slides under the ram, the ram stamps it, it moves on | On a cabinet in the mail room (G) |
| `tube_dispatch.glb` | 4,744 | 4.0 s: a capsule rises up the glass riser and comes back; the pressure needle kicks | On the Tube Exchange's north wall (1), floor to ceiling; its footprint is a collider |

Changed on review: the GLBs had one clip per moving part and the game played only the first, so the stamp ram, the needle and two of the three notes stood still. The script now exports one clip per machine (`export_anim_scene_split_object=False`). The tube dispatch was 5,032 triangles, over the 5,000 default budget; its guide rods and riser have fewer sides now (4,744). The `.blend` sources aren't kept in the repo (source art lives outside it, ROADMAP §4): the script rebuilds every GLB on its own, and `HR_BLEND_OUT=<folder>` saves `.blend` files elsewhere.

Wanted later (artist or the ComfyUI pipeline): textured versions with the same clip lengths and pivots, if the flat look doesn't hold up next to the textured shell.

**Neighbour fronts** (`GBOutdoors._neighbour_fronts`, `gb_outdoors.gd`): code-built, no asset files. Twelve buildings, four on each of the three walls that close the map (west alley, east lane, back lane): painted masonry or slate, sash windows or shopfront lights with blinds, sills, string courses, piers, a chimney each, canopies over the street-side shopfronts, and a water tank on the west corner workshop. Visual only, behind the walls' faces (nothing within reach stands more than 0.13 m proud). One mesh per material per side.

**Shell finishes** (`gb_shell.gd`, `gb_links.gd`, `gb_outdoors.gd`, `gb_landmarks.gd`; code-built): stepped treads with a nosing on every flight (over the unchanged ramp collider), skirting and door casings on every wall, caps on the landing rails, walnut-and-brass handrails on the grand stairs, iron rails and posts on the scaffold and fire escape, the teller stations (number plates "01"–"03", slip trays) on the counter, the teller wall's skirting and pilasters with housed light bars, and the forecourt's granite curb and drain.

## Grand Bank stage 5: dressing (#355; code-built placeholders today)

Built in code (`gb_dressing.gd`, `gb_furniture.gd`), no asset files: GBFurniture's kinds are boxes in a 16-colour shared palette, batched per district and storey; solid kinds have one box collider each (folded into a body per district). Art that replaces a kind must stay inside its footprint (`GBFurniture.KINDS[kind].size`; the boardroom chairs' `colliders`) and keep to a few materials per district, or the draw calls go up (one batch per material per district in sight).

| Asset | Placeholder now | Where | Needed |
|---|---|---|---|
| `kit_desk_office`, `kit_desk_pair`, `kit_desk_exec`, office chair | oak/walnut boxes with a box monitor, keyboard, phone | cash office, trading floor (pairs), loans hall, manager, president, company secretary, VPs, Tube Exchange | desks with drawers and a monitor; a swivel chair (the prop chair has a model already) |
| `kit_counter_cafe`, `kit_kitchen_unit`, `kit_bar` | wood and enamel boxes, a box till | Penny's Cafe, the canteen kitchen, the staff break room, the lounge bar, the pantry, the guards' mess | a cafe counter with a till and cake stand; kitchen units with a hob and sink; a bar with bottles |
| `kit_shelving_steel` (parcels, stock, ledgers), `kit_bookcase` | steel posts and shelves with card, tin and ledger boxes | mail room, stores, cold store, coin store, the Clink's evidence shelf, archives, manager, president | steel shelving with the three loads; a wooden bookcase |
| `kit_filing_cabinet`, `kit_map_drawers`, `kit_lockers_row` | steel boxes with brass pulls; ochre drawer fronts; district-coloured locker doors | cash office, loans, Tube Exchange, company secretary, counting room; reading room; staff lockers, security lobby, armoury | filing cabinets; plan chests; a row of five lockers (the shared `kit_lockers` is single) |
| `kit_sofa`, `kit_armchair_pair`, `kit_coffee_table`, `kit_bench` | upholstered boxes in the district accent | break room, lounge, private banking, reception, the hall and mezzanine, lockers, the deposit hall | a club sofa; leather armchairs with a side table; a slatted bench |
| `kit_cafe_set`, `kit_canteen_table`, `kit_dining_table`, `kit_board_chairs`, `kit_reading_table` | enamel and walnut boxes | cafe, canteen, break room, executive dining, the boardroom's table, the reading room | bistro tables and chairs; a canteen table with benches; a laid dining table for ten; boardroom chairs; a library table with green banker's lamps |
| `kit_server_rack`, `kit_switchboard`, `kit_security_console`, `kit_monitor_wall` | dark boxes with emissive dots; a jack field with cords | server room, the control room's tape racks, the Tube Exchange's telephone frame, the plant room's panel, the security lobby and the control room | racks with blinking lights; a switchboard with patch cords; a security desk; a wall of 18 CCTV monitors |
| `kit_boiler`, `kit_generator`, `kit_sump_pump`, `kit_pipe_run` | rust and green boxes with a lit firebox | the plant room, the pump room | riveted boilers with gauges and flues; a generator; pumps; overhead pipe runs with brackets |
| `kit_pallet_stack`, `kit_crates`, `kit_sacks`, `kit_cash_cage`, `kit_pallet` | oak and card boxes; steel bars | the bay, stores, cellar (coffee sacks), counting room and vault (cash cages), the vault (pallets under the bags) | pallets of boxes; crates; coffee sacks; a wire cash cage with bags; a low pallet |
| `kit_viewing_booth`, `kit_display_case`, `kit_coat_rail`, `kit_washer`, stepladder, sawhorses, plastic sheet, drop cloth | wood and steel boxes | the deposit hall, the trophy nook, the cloakroom, the laundry, the wing under renovation | a deposit viewing booth; a glass trophy case; a coat rail with coats; a washing machine; renovation clutter |
| Wall pieces: `prop_ticker_board`, `prop_portrait_frame`, `prop_noticeboard`, `prop_dartboard`, `prop_key_cabinet`, `prop_hose_reel` | flat boxes, emissive amber strip | trading floor, executive floor, every staff room | a stock ticker with moving text; gilt-framed portraits of dead chairmen; cork boards; a dartboard; a key cabinet; a fire-hose reel |
| Knock-over props: water cooler, parcel, stock pot, stapler, mug, paint tin, vending machine, drinks trolley, globe, wet-floor sign, coffee sack, bucket | coloured boxes (bins, plants and chairs already have models) | 46 props on every storey: a throwable near every guard | small props, one mesh each, that read at 10 m and look right lying on their side |
| Room plaques (24) and directory boards (5) | district-coloured boards with brass edges, Label3D text | over the main doors, and on the core corridor's south wall on B1, G, 1 and 2 | enamel door plaques; a "you are here" board (the text stays a translated Label3D) |
| Deposit wall, revolving door, polisher, conveyor, chandelier (stage 4's, restyled) | brass boxes on a dark casing; brass frames on glass; a red round housing; slats and hazard stripes; the pack's tiers on the rideable rig | the deposit hall, the portico, the hall, the mail room, the atrium | see stage 4's table; the deposit wall wants a model of a box door that swings |

## Grand Bank stage 6: the vault, the nights and the room tone (#356; code-built placeholders today)

| Asset | Placeholder now | Where | Needed |
|---|---|---|---|
| `kit_vault_interior` (jade wainscot, brass pilasters, coffered steel ceiling) | jade and brass boxes, dark steel beams with brass edges (`gb_vault_dressing.gd`) | the vault (D12, B2) | marble and jade panels, brass mouldings, a riveted coffered ceiling |
| `kit_deposit_drawers_vault` | dark casings with steel drawer fronts and brass pulls, six banks | the vault's side walls | drawer banks with numbered brass plates and keyholes |
| `kit_bullion_shelving`, `prop_gold_bar_stack` | steel shelves with stacked gold boxes, lit by a spot | behind the bullion cage | shelving with bar stacks that read as gold at 10 m |
| `prop_bullion_cage_bars` | steel rods and brass rails on the cage's collision | the bullion cage and its gate | a riveted cage with a padlocked gate |
| `prop_vault_door_round` (inner face) | a steel disc, brass rings, a six-spoke handwheel, locking bolts; a brass ring round the doorway | the vault door | the great round door, both faces, bolts that read as withdrawn when open |
| `prop_pendant_lamp_vault` | a brass cone and a glowing disc | the vault's ceiling (three) | brass industrial pendants |
| `prop_armoured_car` | a green box with a cab window and wheels, "ARMOURED CAR" | the yard behind the bay (delivery day) | an armoured truck, back doors open |
| `prop_mail_van` | a red box, "MAIL" | the kerb by the west alley (mail day) | a postal van with a dashboard key card |
| `prop_champagne_tower` | a pale yellow knock-over box, "CHAMPAGNE" | by the Founder's Statue (Founder's Day) | a glass pyramid that shatters when knocked |
| `prop_work_light`, `prop_power_tools` | a yellow pole and a glowing box | the renovated wing (the night shift) | tripod work lights, tool boxes, a cement mixer |
| `fx_pest_haze`, `prop_pest_tent_sign` | translucent green sheets; "PEST CONTROL — KEEP OUT" labels | the east wing's ground floor (pest control) | a fog volume and tent tape |
| `prop_reno_board`, `prop_tarp`, `prop_stud_wall`, `prop_rubble` | plywood box, blue tarp boxes, a pale wall panel with a sign, brick-coloured boxes | the renovation hole, the control room's skylight, the deposit hall's south wall, the spur's mouth | plywood sheet, tarp with ropes, plasterboard on studs, a collapsed tunnel |
| `amb_room_grand_bank.ogg` | the small bank's room tone (`Loops.ROOM_STAND_INS`) | the Head Office | a bigger, echoing marble-hall tone **Delivered 2026-12-04** (generated). |
| `amb_room_high_street.ogg` | the small bank's room tone (`Loops.ROOM_STAND_INS`, #624) | the High Street Branch | a mid-sized high-street banking hall: air conditioning, a far-off till, street traffic through the glass |

## Grand Bank polish pass (gb-polish, 2026-12-02; code-built placeholders today)

Built in code (`gb_polish.gd`, `gb_polish_kit.gd`, `gb_grand_hall.gd`, `gb_street.gd`), no asset files. Wall kinds must stay within 0.2 m of their wall (`GBPolishKit.WALL_PROUD`); solid kinds inside their footprint (`GBPolishKit.KINDS`). Art that would lift these the most, in order:

| Asset | Placeholder now | Where | Needed |
|---|---|---|---|
| `kit_car_parked` (three or four body styles) | chamfered boxes, round box wheels, chrome strips | ten cars along both kerbs of the street | 1930s-ish saloons and a delivery van, 4.2 × 1.8 m, read at 40 m: the street is the first impression |
| `kit_terrace_shopfront` | the neighbour fronts' boxes, reused across the road | the far side of the street (five lots) | shopfronts with signs and lit windows facing the bank |
| `prop_lamp_standard` | iron cylinders and a glowing globe | eleven along both pavements | a fluted cast-iron lamp standard with a lantern |
| `kit_soane_trim` (pilaster with Ionic capital, cornice with dentils, coffer panel, balustrade baluster) | travertine boxes and cylinders | the great hall, the teller line, the soffit, the atrium's balustrades | carved stone pieces at the same sizes; the coffers want a rosette |
| `prop_pendant_lamp`, `prop_lantern_hall`, `prop_wall_sconce`, `prop_troffer`, `prop_bulkhead`, `prop_strip_light` | brass cylinders with an emissive shade; steel trays with an emissive panel | every ceiling, by district mood | light fittings in the bank's brass and green |
| `prop_radiator`, `prop_picture_frame` (landscape, portrait), `prop_office_poster`, `prop_wall_chart`, `prop_fire_extinguisher`, `prop_switch_box`, `prop_conduit`, `prop_coat_hooks` | enamel fins; brass frames round flat canvases; paper boxes | the walls of every room (769 pieces) | wall pieces under 0.2 m deep; posters and charts with comedic bank-internal text (translated, or wordless) |
| `prop_potted_palm`, `prop_coat_stand`, `prop_water_cooler`, `prop_umbrella_stand`, `prop_archive_boxes`, `prop_photocopier`, `prop_founder_bust`, `prop_floor_lamp`, `prop_small_safe`, `prop_tool_chest`, `prop_oil_drum` | boxes and cylinders | 166 room corners | corner props inside their footprints |
| Desk clutter (mug, pen pot, photo frame, folders, desk plant, banker's lamp, inkstand, kettle, toaster) | small boxes on the furniture | every desk, counter and table | a small-props sheet; they are part of the furniture batches |
| `vfx_light_shaft` | three additive quads with a generated gradient | two shafts from the dome to the hall floor | a soft volumetric shaft texture, or a fog volume if the renderer allows |

| Round two (rooms' middles, `gb_polish_rooms.gd`): `kit_counting_table` (with note counters), `prop_coin_sacks`, `prop_cash_trolley`, `prop_money_pallet`, `kit_supervisor_desk`, `kit_trading_pod` and `kit_trading_row` (three screens a trader), `prop_quote_board`, `kit_partners_desk` dressing, `prop_leather_chair`, `prop_globe_stand`, `kit_drinks_cabinet`, `kit_trophy_case`, `kit_serving_counter`, `kit_canteen_set`, `kit_lounge_set`, `kit_meeting_table`, `prop_parcel_cage`, `kit_workbench`, `kit_server_cabinet`, `prop_display_plinth`, `prop_menu_board`, `kit_pipe_run`, floor tape decal | boxes and cylinders in the shared palette | about 300 islands and cabinets in every district but the vault | pieces inside the same footprints (`GBPolishKit.KINDS`); the trading floor's screens want a scrolling-prices shader |

## Knocked-out bodies (#409-#412; placeholder sounds and procedural motion today)

| Asset | Today | Length | Wanted |
|---|---|---|---|
| `sfx_body_thud` | A limp body landing hard (`limp_thud`), or punched across the floor | ≤ 0.6 s | A soft, comic sack-of-flour thump, two weights by speed; never a bone crunch. **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest. One weight; the faster, heavier variant is still wanted.** |
| `sfx_body_pickup` | Hoisting a body over the shoulder | ≤ 0.8 s | A cartoon grunt and a cloth rustle. **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest.** |
| `sfx_body_throw` | Throwing a body | ≤ 0.6 s | A heave and a whoosh. **Generated (#444, 2026-12-03; `docs/audio-credits.md`); needs a listen in a playtest.** |
| Carried pose (animation) | The ToonBody hangs off the sack in its knocked-out pose, crossways over the carrier's shoulder; the carrier walks in the ordinary carry pose | — | A fireman's-carry pose for the carrier (one arm round the legs) and a dangling pose for the carried body, for the toon kit |

## HUD icons (2026-12-03; drawn in code today)

The in-heist HUD shows state as icons instead of sentences (`scripts/ui/hud_icon.gd`, ids below). Today they are vector shapes drawn in code; a proper set replaces them with the same ids.

| Icon id | Where | Acceptance criteria |
|---|---|---|
| `eye`, `person`, `warning`, `siren`, `shield` | Mode badge, top centre (stealth, casing, staff only, alarm, assault) | 64 × 64 px white-on-transparent SVG or PNG with a 2 px dark outline, tinted in code; each tells its mode apart by shape alone at 20 px |
| `camera`, `camera_off`, `vault`, `safe`, `job`, `bag` | Stat chips and loot bar, top right | Same format; `camera_off` is `camera` with a slash; `bag` is a money sack with a `$` |
| `lock`, `unlock`, `check` | State badges on a chip's corner | Same format, readable at 12 px |
| `crown` | Status bar (you host) | Same format |


## Face-plate masks and toon wardrobe (Codex, 2026-12-03; code-built placeholders today)

| Asset | Where | Acceptance criteria |
|---|---|---|
| Copper Owl, Night Courier, Tin Grin, Domino Jester masks | `heist_mask_art.gd` builds them from spheres and boxes | A face plate per mask (front of the head only, with a strap), original designs as named, under 3k triangles each, on the shared palette; must fit every toon head preset without hiding ears |
| Tops: jacket, crew neck, zip hoodie; trousers: charcoal, denim, khaki | `toon_wardrobe.gd` generates them on the torso shapes | Skinned to the toon kit torso, every torso shape, readable silhouettes at 20 m |
| Baseball cap | `toon_wardrobe.gd` (replaces the kit's parcel cap) | On `socket_headwear`, tinted by the headwear colour |

## Grand Bank vault routes: tools found on site (2026-12-04; code-built placeholders today)

| Asset | Where | Acceptance criteria |
|---|---|---|
| Lost property tray on a stand, with a "LOST PROPERTY" tag (#504) | `roles/sec_lost_property.gd` (cylinders and boxes) | A council-office wire tray on a chrome stand, about 0.95 m high; reads as "things handed in" from across the security lobby |
| The stores' pegboard: tool outlines, one hook, a "SIGN TOOLS OUT" header and a "BORROWED - DEREK" luggage tag (#507) | `roles/str_cutters.gd` | Freestanding pegboard on legs, 1.2 m wide; a painted bolt-cutter outline under the hook, so an empty hook reads as "missing" |
| Builders' dust sheet under the kit (#505) | `roles/ren_kit.gd` | A paint-spattered dust sheet, 2.2 x 1.3 m, flat on the floor |
| Pigeon Court's skip in the lane, full of old curtains (#496) | `roles/pgc_skip.gd` (a yellow open box of five slabs, 2 x 1 x 1.2 m inside) | A builder's skip, yellow, with a hire company's made-up name stencilled on (no real firm); old curtains and a lampshade inside; a soft "flump" when a bag lands in it (~2 m audible at most) |
| The pallet jack and its clatter (#506) | `roles/pls_jack.gd` (two forks, a pump box, a handle; `sfx_jack_clatter`: delivered 2026-12-04, generated) | A hand pallet jack, warehouse yellow, forks 1.1 m, a tiller handle with a lever; held like a long tool (the forks behind). A rattly steel clatter every 2 s while it rolls, readable at 6 m, loud enough that a player hears why a guard turned |
## Grand Bank vault routes: KEY and CODE rooms (#471-#484; code-built placeholder boxes and labels today)

| Asset | Where | Acceptance criteria |
|---|---|---|
| VP desk drawer pedestal (x3) | `roles/vpo_digits.gd` (`vpo_drawer_1..3`) | A three-drawer pedestal beside a desk, 0.45 x 0.6 x 0.5 m; a top drawer that reads as openable; a drawer-squeak sound (short, wooden, ~3 m audible) |
| The Founder's brass plaque | `roles/pvu_plaque.gd` (`pvu_plaque`) | 0.7 x 0.45 m engraved brass plate under a portrait; legible "THE FOUNDER" at 3 m |
| Card catalogue cabinet | `roles/rdg_catalogue.gd` (`rdg_catalogue`) | 1.2 x 1.2 x 0.7 m oak cabinet of small index drawers, library style |
| Cash officer's desk diary | `roles/csh_diary.gd` (`csh_diary`) | A red leather desk diary lying open on a desk, 0.35 x 0.28 m |
| Staff locker doors (x12), numbered 1-12 | `roles/lok_lockers.gd` (`lok_locker_1..12`, on GBDressing's locker banks) | Hinged steel locker doors with a number plate each, 0.6 x 1.8 m; an opening animation; a metal clang (~4 m audible); a pair of gym socks inside the 11 without the badge |
| Staff rota sheet | `roles/brk_rota.gd` (`brk_rota`, pinned on the noticeboard) | A printed shift rota, 0.45 x 0.6 m, readable as a table from 2 m |
| ATM "OUT OF ORDER" sign and the engineer's card | `roles/atm_card.gd` (a label today) | A taped paper sign on the ATM screen; a card ejected from the card slot (small mesh + a chunky dispense sound) |
| Plant room key hook | `roles/plt_key.gd` (`plt_key`) | A key on a labelled hook board, 0.3 x 0.35 m |
| Loan application forms | `roles/loa_loan.gd` (`loa_loan`, on the first loan desk) | A stack of forms and a rubber "APPROVED" stamp, 0.4 x 0.32 m; a stamp thunk when approved |
| Registered parcel and the counting room's pigeonhole | `roles/mai_parcel.gd` (`mai_parcel`, `cnt_pigeonhole`) | A brown-paper parcel with a red REGISTERED label and a visible delivery time; a wall pigeonhole unit, 0.6 m wide |
| The boardroom's ceremonial box | `roles/brd_box.gd` (`brd_box`) | A velvet-lined presentation box with a big ribbon, 0.45 x 0.3 m; a music-box chime when opened (~6 m) |
| The president's diary | `roles/scy_diary.gd` (`scy_diary`, on the filing cabinet) | A navy leather appointment diary, open, 0.32 x 0.26 m |
| The company seal | `roles/cmp_seal.gd` (`cmp_seal`, on the exec desk) | A brass embossing seal press, 0.22 m; a heavy stamp thunk |
| The guards' key cabinet | `roles/gbr_cabinet.gd` (`gbr_cabinet`) | A wall key cabinet with labelled hooks, one marked OVERRIDE, 0.5 x 0.6 m; a key-turn click for the override key in the booth |
| Mr Fennimore (VIP, dozing) and his bowler hat | `gb_population.gd` (`MrFennimore`, a customer body today, standing), `roles/pvt_fennimore.gd` (`pvt_hat`) | A portly gent asleep in a lounge armchair (seated idle + snore loop, a wake-up snort); a black bowler hat that reads at 10 m |
| The pavilion's lookout spot | `roles/pav_lookout.gd` (a "LOOKOUT" label today) | A pair of opera glasses on the window sill, or a floor mark at the window |
## Grand Bank vault routes: lever rooms (#485-#495; code-built placeholders today)

| Asset | Where | Acceptance criteria |
|---|---|---|
| The canteen's lunch bell on its post | `roles/can_bell.gd` (two boxes) | A brass hand bell on a wall bracket or post, readable as "ring me" at 6 m; under 1k triangles |
| Sheet music on the grand piano's stand | `roles/lng_anthem.gd` (two boxes) | A music stand with an open score titled for the Founder; reads apart from the piano at 4 m |
| Sound: the lunch bell | `can_bell.gd` (no sound yet; the lever's 15 m noise is silent) | A loud brass hand bell, 1.5 s, heard across the canteen |
| Sound: the Founder's anthem on piano | `lng_anthem.gd` (no sound yet) | An original pompous anthem, about 40 s, loopable to the lever's window |
| The server room's reboot console | `roles/srv_reboot.gd` (two boxes) | A rack console with a big guarded red switch; reads as "reboot" at 4 m |
| The control room's vault laser switch | `roles/ctl_lasers.gd` (a plate and a lamp) | A key switch on a labelled plate with a red/green lamp, visible from the operator's desk |
| The roof's breaker cabinet | `roles/pln_breaker.gd` (two boxes) | A weathered breaker cabinet with a big throw handle; readable at 8 m on the roof |
| The pump room's flood valve | `roles/pmp_valve.gd` (two boxes) | A red wheel valve on a fat pipe, "DO NOT OPEN" stencil |
| Flood water in the gate hall | five SlipTrip puddle discs | A shallow water sheet over the gate hall floor, ripples, readable as slippery |
| Sounds: the server relay click, the breaker thunk and emergency hum, pipes groaning and water | levers are silent today (their noise is gameplay only) | Click 0.3 s; thunk 0.5 s plus a 60 s hum loop; pipes 2 s plus running water loop |

## Grand Bank vault routes: the news chopper (#502, 2026-12-04; code-built placeholders today)

| Asset | Where | Acceptance criteria |
|---|---|---|
| The news chopper (hovering 6 m over the pad) with its winch cable and hook | `roles/hel_chopper.gd` (a white box; a dark cube for the hook) | A cheerful TV-news helicopter with a station logo (made up), a camera operator leaning out; the hook on a cable down to 1.2 m over the roof; reads as "the press" from the street |
| The flare by the helipad | same (a red cube) | A road flare in a stand, lit and unlit states, red smoke while the chopper comes |
| Sounds: the flare's hiss; the chopper's rotors (coming, hovering, leaving); the winch | `flare_lit`, `chopper_arrived`, `chopper_left`, `bag_secured_elsewhere` events | Rotors audible across the roof and the terraces; the winch a short ratchet |
| The cafe's order board and the coffee tray | `roles/caf_decaf.gd` (a board on a post, a shelf; the tray a box and two cups) | A chalk order board ("CONTROL ROOM: 2 COFFEES"); a tray with two mugs readable at 5 m in a player's hand |
| The donut box and its shelf | `roles/gbr_donuts.gd` (a pink box) | A pink bakery box, lid ajar, donuts visible; under 1k triangles |
| Sound: the rover banging out of the freezer | `walk_in_freezer.gd` (`freezer_banged_out`, no sound yet) | A door kicked open and a shiver-grumble, 1.5 s |


## Grand Bank vault routes: route and tool rooms (2026-12-03; code-built placeholders today)

| Asset | Where | Acceptance criteria |
|---|---|---|
| The barrel ramp's crawl (#500): timber ramp and landings, brick sides and lid, the hatch over its mouth, two barrels, the "BARREL RAMP" board | `roles/cel_ramp.gd` builds them from boxes and cylinders | Inside sizes stay as built (1.2 m wide, 1.25 m clear over the floor, 20° ramp); a worn timber ramp with battens to crawl on, a hinged wooden hatch (open and shut states), old ale barrels; reads as a cellar delivery chute at a glance |
| Sounds: the hatch prised open; crawling on timber | the hatch uses the vent grate's event (`vent_opened`) | Quiet (a stealth way in): under the footstep level |
| The hoist's counterweight cage in the coin store (#503) | `roles/coi_counterweight.gd` (a grey box, an obstacle) | A steel-mesh cage on the counterweight's rails beside the hoist shaft, 1.2 x 1.8 x 0.9 m, room for three coin sacks inside; a chalked "3 SACKS = FAST" note |
| The spare radio and the cuff keys (#508) | `roles/arm_locker.gd` (the van-tool placeholder box; the key hook's cube) | A chunky handheld radio with a stubby aerial, held in one hand; a ring of three handcuff keys on a hook by the key cabinet |
| Sounds: the counterweight clanks as each sack goes on; radio squelch before each relayed callout | `counterweight_loaded` / `hoist_fast` events; the radio's caption | Short, quiet; the squelch heard only by the carrier |

## The bank's map (#575; code-built placeholders today)

| Asset | Where | Acceptance criteria |
|---|---|---|
| The folded map (in hand and on the rack) | `scripts/gameplay/map_item.gd` (a paper box with a blue band, MAP on it) | A tri-folded paper map with the bank's crest on the cover, readable as "a map" in hand at arm's length |
| The unfolded plan's paper and lettering | `scripts/ui/map_view.gd` (drawn rects, the fallback font) | A cream paper texture with a printed border and compass rose; a clear sans for room names; the YOU ARE HERE arrow as a red pin |
| Sound: unfolding and folding a map | `map_read` / `map_shut` events (silent today) | A paper rustle, 0.4 s, heard only by the reader |


## High Street vault routes: the Night Shift and the Fire Drill (#612, #613, 2026-12-05; code-built placeholders today)

Built in Blender (the owner's rule for this map, #586), not generated.

| What | Where (placeholder) | Needed |
|---|---|---|
| The staff rota on a café table | `hs_route_props.gd` (a pale box, 0.8 m) | A small café table with a printed rota sheet and a coffee cup on it; reads as "someone left this here" |
| The time lock's schedule in the archive's cabinets | `hs_route_props.gd` (a grey box) | A filing cabinet, drawer T half open |
| The plant room's breaker cabinet | `hs_breaker.gd` (the Grand Bank breaker's grey box and red handle) | As the Grand Bank's breaker (shared model is fine) |
| The fire alarm's call point | `hs_fire_alarm.gd` (a red box with a glass pane) | A red "break glass" call point (made-up wording, no real standard's marks) |
| The news van | **Done 2026-12-06** (`hs_street_props.glb`'s `news_van`, #801): a cream van with a roundel and a roof dish, seen only while parked | Its side door open with a camera operator |
| The news van's engine and doors | none (`news_van_arrived` is silent) | A short pull-up and door-slide sound |

## High Street 5.2: the hall (#618; built in Blender, 2026-12-05)

Built headless in Blender 5.3 from `tools/blender/build_high_street_hall.py` (bpy.data only; `blender -b --python … -- --preview=PNG` renders a check still); the source is `art/high_street/hs_hall.blend`. The Branch Office's green marble and brass, flat PBR colours (no textures, no UVs needed). Placed by `HSHall` (`scripts/levels/high_street/hs_hall.gd`), which keeps the greybox (the ramp's steel, the door's box) if a file is missing; every pane is its own `Glass…` node, kept out of the shadow pass.

| Asset | Tris | Origin | Where | Still wanted |
|---|---|---|---|---|
| `models/high_street/hs_atrium_lantern.glb` | 1,038 | the atrium's hole centre, roof level | the glass lantern over the atrium (22 × 10 m, 3 m rise), curb, iron rafters and purlins, brass cresting and finials | glazing bars with a texture; a little dirt on the glass |
| `models/high_street/hs_grand_stair.glb` | 4,620 | the flight's low end, on the floor, runs along -Z | 22 marble treads, a green runner with brass rods, marble stringers, cast-iron balusters, brass handrails, newel lamps | turned balusters with more sides once the budget allows; a carpet texture |
| `models/high_street/hs_tellers_counter.glb` | 470 | its back on the wall, on the floor; the hall at +Z | ten 2 m teller windows: marble counter with brass panels, mahogany top, glass screen, speaking grille, deal tray, brass grille band, number plate | numbers on the plates; a teller's lamp in each booth |
| `models/high_street/hs_tellers_pier.glb` | 60 | as the counter (1 m wide, scaled in x) | marble piers at the runs' ends and either side of the staff gate | |
| `models/high_street/hs_glass_door.glb` | 180 | the door box's centre | the antechamber's two glass leaves in brass with push bars (the door's swinging mesh) | |
| `models/high_street/hs_glass_door_surround.glb` | 314 | the gap's centre, on the floor | marble pilasters, the brass transom bar, the sunburst fanlight, the head on both faces | a "VAULT" plaque over the door (WorldSign, #620) |

## High Street street front and lighting (#620, 2026-12-05; Blender kits built headless)

Built by `tools/blender/build_hs_street.py` (`D:/blender/blender.exe -b --python ... -- <name>`; the lamp by `build_hs_lamp.py`, the fascia and the awning by `build_hs_front.py`, the yard's canopy and floodlight by `build_hs_yard.py`), sources in `art/high_street/*.blend`, placed by `scripts/levels/high_street/hs_street.gd` (a code greybox if a kit is missing) and lit by `hs_lighting.gd`. Visual only: no collider, no navmesh edge, except the loading canopy's two posts. Triangle counts are the exported GLBs' (measured with Blender's glTF import).

| Asset | File | Tris | Where | Still needed (for the art pass) |
|---|---|---|---|---|
| Fascia bay (#686, the art bar): a 4.25 m bay of the bank's entablature, 1.5 m tall, 0.74 m deep at the cornice: brass architrave, a jade enamel board in a studded brass frame with the bank's crest in a roundel, a lit cove, cream dentils, a deep brass cornice under a lead flashing, half a bottle-green scroll console at each end | `models/high_street/hs_fascia_bay.glb` (`tools/blender/build_hs_front.py -- --asset=hs_fascia_bay`) | 2,776 | `StreetFront`, six of the eight bays along the hall's whole frontage (x -22..12, z 0, 3.2 m up); a seam over the middle of the front door | Nothing for the bar. Later: a wear pass on the brass |
| Fascia name bay (#686): the same bay with HIGH STREET SAVINGS in raised cream capitals (a fictional name, Blender's own font; a proper name, so not translated) | `models/high_street/hs_fascia_bay_name.glb` (`... --asset=hs_fascia_bay_name`) | 2,740 | Bays 1 and 6 (centres x -15.6 and 5.6), a lamp under each; the door's own two bays are left for the name board (#690) | Nothing for the bar |
| Café awning (#686, the art bar): a 4.6 m box awning in coral and cream canvas with a sag, closed sides, a scalloped valance all round, a brass wall rail, a brass front rail with ten marquee bulbs, iron arms and curved stays; over it a round enamel sign, a cup in a ring of twelve bulbs (no lettering) | `models/high_street/hs_cafe_awning.glb` (`... --asset=hs_cafe_awning`) | 6,016 | Over the café's front door (-27, 0); lowest point 2.03 m (the stays' wall plates) | Nothing for the bar. Later: a worn-fabric texture |
| Loading canopy (#691, the art bar): a cantilevered shelter clear of the fire escape's flight: two bottle-green posts on concrete feet (a red band, brass collars), tapered beams on curved iron braces with a brass ring, three purlins, a corrugated teal roof with a gutter, two caged bulkhead lamps, and a lit box sign on the gutter: a crate under an arrow (no lettering) | `models/high_street/hs_loading_canopy.glb` (`tools/blender/build_hs_yard.py -- --asset=hs_loading_canopy`) | 4,354 | By the staff stair's door into the yard (22, -26), 1.76 to 4.7 m out from the wall; turns with the layout; each post has a collider (`CanopyPosts`) | Nothing for the bar. Later: rust on the roof, bay paint on the yard's ground (flush decals) |
| Yard floodlight (#691): a mast off the canopy's front purlin with a cross-arm and two hooded, finned floodlight heads with lit lenses and guard bars, aimed out and down | `models/high_street/hs_yard_floodlight.glb` (`... --asset=hs_yard_floodlight`) | 1,828 | On the canopy (the same origin); `HSLighting`'s spot sits between the heads | Nothing for the bar |
| Street lamp (#685, the art bar): a bottle-green iron standard on an octagonal plinth (brass band, a jade plaque with the bank's crest), a vase, a fluted shaft, two brass swan-neck arms and two hanging four-sided lanterns (jade roof, brass frame, frosted glass with a painted glow: a 32x48 image embedded in the GLB). 3.17 m, under the fascia; 5 materials | `models/high_street/hs_street_lamp.glb` (`tools/blender/build_hs_lamp.py` on the shared `hs_street_kit.py`, `art/high_street/hs_street_lamp.blend`) | 4,952 | Four on the pavement against the frontage (x -31, -15.6, 5.6, 17; z 0.25); a light in each lantern (`HSStreet.lantern_points`) | Nothing for the bar. Later: a wear pass on the plinth's corners |
| Flagpole (the stand-in since 2026-12-06: `hs_street_props.glb`'s `flagpole` is drawn, #798): steel pole with a brass collar, finial and bracket, a green cloth flag (9 m to the finial) | `models/high_street/hs_flagpole.glb` | 128 | On the pavement in front of the hall (x -9.25, z 0.25, up a seam of the fascia): the one roof-level cue the street sees above the parapet (the atrium's lantern is hidden behind it) | A printed bank flag (WorldSign or a texture, not baked text); cloth folds |
| Interior room lights (no mesh): warm omni lights on an 8 m grid under the public rooms | none (`hs_lighting.gd`) | - | Hall, loans, café, mezzanine, deposit hall and stair | None: code lights only |

## High Street room dressing (#619, 2026-12-05; Blender placeholder kit in place)

Built in Blender, headless (`tools/blender/build_hs_dressing_kit.py`, `D:/blender/blender.exe -b --python ...`), from `tools/blender/hs_kit_pieces.json` (dumped from the Grand Bank's `GBPolishKit` and `GBFurniture` by `tools/blender/dump_kit_pieces.gd`): `assets/models/high_street/hs_dressing_kit.glb` (112 kinds, one mesh per kind and palette key, the Branch Office's green accent), source `art/high_street/hs_dressing_kit.blend`. Flat palette colours, no textures, no UVs. Placement: `scripts/levels/high_street/hs_dressing.gd` (falls back to the Grand Bank's code boxes if the `.glb` is missing).

| What | Where (placeholder) | Needed |
|---|---|---|
| The rooms' furniture (desks, count tables, lounge sets, cabinets, drums, plants, server cabinets, ...) | `hs_dressing_kit.glb`, one placeholder block per kind, footprints as the Grand Bank's | Modelled furniture per kind, the same names and footprints (the collision boxes stay as they are) |
| Stair signs (UP TO / DOWN TO, the floor's name) | WorldSign boards, as the Grand Bank's | None (text is translated; the board is the sign) |

Triangle guide: the kit is a whole kit, not one model (`tests/unit/test_asset_budgets.gd`, `hs_dressing_`).

### Density pass (#619, 2026-12-05; placeholder props built in Blender)

Built headless by `tools/blender/build_hs_room_props.py` (source `art/high_street/hs_room_props.blend`, export `assets/models/high_street/hs_room_props.glb`, about 800 triangles, five props: `records_shelf`, `desk_drawers`, `filing_cabinet`, `plant_fern`, `notice_board`). Placed by `HSDressing` in the rooms that use them (`PROPS_IN`); the notice board on the offices' walls.

| What | Where (placeholder) | Needed |
|---|---|---|
| Records shelves, desks with drawers, filing cabinets, the fern | `hs_room_props.glb` (blocky, flat colours) | Modelled props with the same names and footprints |
| Wall pieces (pictures, posters, sconces, extinguishers, switch boxes, conduits, charts) | **Done 2026-12-06** (`hs_public_props_2.glb`, see below); the notice board too (`hs_public_props_3.glb`) | None |
| Room name plates | WorldSign boards with the room's name | None (text is translated) |

### High Street ceiling pieces (#619 overheads)

Built headless in Blender (`tools/blender/build_hs_overheads.py`, `D:/blender/blender.exe -b --python ...`): `assets/models/high_street/hs_overheads.glb` (eight kinds, one mesh per kind and palette key, `ovh__<kind>__<key>`), source `art/high_street/hs_overheads.blend`. About 2,000 faces (1,980 as built; the glTF is triangulated on export). Placed by `HSOverheads` (`scripts/levels/high_street/hs_overheads.gd`), hung from the ceiling's underside (3.5 m), lowest point at 3.0 m or higher; visual only, no collider. Flat palette colours, bevelled boxes, no UVs.

| What | Where | Needed |
|---|---|---|
| Pendants and lanterns (public and executive rooms), vents, bulkheads, sprinkler heads, cable trays, a pipe run, a hanging green board (no text) | `hs_overheads.glb` | A modelled finish per kind (the art bible's look), a textured shade or lens, and any wording on the board as a WorldSign |

### High Street room props, modelled (#619 finish)

Rebuilt headless by `tools/blender/build_hs_room_props.py` (`D:/blender/blender.exe -b --python ...`, `-- --preview=PREFIX` for three Workbench stills): `assets/models/high_street/hs_room_props.glb` (five props, 33 meshes, about 10,500 faces as built), source `art/high_street/hs_room_props.blend`. Every box is bevelled; footprints unchanged. Palette and emission keys are in `HSDressing.PROPS_PALETTE` (the lit screen and the desk lamp's bulb glow).

| What | Where | Needed |
|---|---|---|
| Records shelves (labelled box files in four colours), desks with drawer pedestals, a lit monitor, a keyboard and a desk lamp, filing cabinets (teal drawers, brass pulls), the fern (curved fronds in a terracotta pot), the notice board (wood frame, cork, pinned sheets) | `hs_room_props.glb` | The art bible's finish once it lands (textured wood and metal, labels as WorldSign or a texture, the screen's content) |

## High Street floors (#815, 2026-12-06; painted in Blender)

Built headless by `D:/blender/blender.exe -b --python tools/blender/build_hs_floors.py` (`HS_FLOOR_PREVIEW=<folder>` also writes each sheet tiled 2 x 2 as a seam check). The designs are in `tools/blender/hs_floor_sheets.py`, painted with `hs_paint.py` as the walls are (no photographs). Every sheet is 4 m square and tiles both ways; `HSSurfaces` box-projects it in level space, so the 2 m brass grid lands on the rooms' plan grid.

| Asset | Files | Size / triangles | Used by | Still wanted |
|---|---|---|---|---|
| Public terrazzo: warm umber (the bible's `#4A4238` on screen), a 2 m chequer a shade apart, chips in cream, jade, plum and ochre, brass divider strips, a brass diamond with a jade stone at each crossing | `assets/textures/high_street/hs_floor_terrazzo.png`, `hs_floor_terrazzo_normal.png` | 1024 x 1024, normal 512 x 512 | `HSSurfaces.OWN["terrazzo"]`: hall, café, loans, deposit hall and stair, mezzanine | A border course along the walls (needs the rooms' outlines, not a tile) |
| Staff concrete: sealed cool grey (`#3A3F46`), 2 m slabs, trowel sweeps, aggregate speckle, saw-cut joints, stains, a worn path, hairline cracks | `hs_floor_concrete.png`, `hs_floor_concrete_normal.png` | 1024 x 1024, normal 512 x 512 | `HSSurfaces.OWN["sealed_concrete"]`: every staff room and corridor | Lino or carpet for the offices and the executive lounge |
| Vault terrazzo: a deeper, redder umber, 1 m panels, chips in brass ochre, cream and oxblood, brass strips, brass studs (every other one with an oxblood stone) | `hs_floor_terrazzo_vault.png`, `hs_floor_terrazzo_vault_normal.png` | 1024 x 1024, normal 512 x 512 | `HSSurfaces.OWN["terrazzo_vault"]`: the vault level and the checkpoint | Nothing for the bar |
| The hall's inlay: a 4.4 m roundel, brass rim, a jade band of cream lozenges, a cream terrazzo field, a sixteen-point compass star in brass, oxblood and jade, a brass boss | `assets/models/high_street/hs_floor_medallion.glb` (geometry and UVs; source `art/high_street/hs_floors.blend`), `assets/textures/high_street/hs_floor_medallion.png` | 144 triangles (a 48-sided disc 6 mm proud with a chamfered lip); 1024 x 1024 | `HSFloorInlay` (`scripts/levels/high_street/hs_floor_inlay.gd`): the hall floor before the front door, no collider, no shadow | The bank's monogram in the boss once the bank has one |

## High Street walls and signage (#684, #690, 2026-12-05; built in Blender, painted sheets)

Built headless (`D:/blender/blender.exe -b --python tools/blender/<script>.py`, `-- --preview=PREFIX` for stills). The sheets are painted in Blender's Python by `tools/blender/hs_paint.py` (flat palette colours broken into brushed blotches, bevels and contact shadows painted in, patterns from distance fields; no photographs).

| Asset | Built by | Files | Triangles | Placed by |
|---|---|---|---|---|
| The wall kit: 17 pieces (the interior profile, a raised wainscot panel, mitred outside corners, the street face's ground and upper storeys and parapet, a window dressing, the hall's pilaster, the façade's pier, a door casing's jamb, beam and keystone, a brass wall lamp and its globe) | `build_hs_walls.py` (+ `hs_wall_sheets.py`) | `assets/models/high_street/hs_walls.glb`, source `art/high_street/hs_walls.blend` | 850 in the kit; 60,630 on the level in 107 meshes (one per room and sheet) | `HSWalls` (`scripts/levels/high_street/hs_walls.gd`) |
| The wall sheets, 1024 x 1024 (4 m of wall each): public (jade plaster, panelled wainscot, brass rails, cream frieze), staff (slate over a boarded dado), works (glazed brick), vault (riveted plate), the bank's ground storey (jade faience on granite) and upper storey (ashlar, lit windows, with a glow map), the parapet (1024 x 256), the café's ground and upper storeys (red brick, with a glow map), the uprights' trim sheet (512 x 1024) | `hs_wall_sheets.py` | `assets/textures/high_street/hs_wall_*.png` (14 files) | n/a | `HSWalls.material` |
| The bare wall's cream stone and the neighbours' dusk-plum brick (both tile both ways, box-projected) | `hs_wall_sheets.py` | `hs_wall_stone.png`, `hs_wall_brick_plum.png` | n/a | `HSSurfaces` (`OWN`) |
| The branch's name board (enamel face, brass frame and bosses, three lit picture lamps) | `build_hs_signage.py` | `hs_name_board.glb`, source `art/high_street/hs_signage.blend`, face `assets/textures/high_street/hs_sign_enamel.png` | 3,410 | `HSSignage` |
| The blade sign (wall plate, iron arm, scroll and tie rod, a two-sided board on hangers, a lantern) | `build_hs_signage.py` | `hs_blade_sign.glb` | 3,144 | `HSSignage` |
| The Open sign (an iron lightbox, a lit opal face, a glowing tube) | `build_hs_signage.py` | `hs_open_sign.glb` | 1,824 (two placed) | `HSSignage` |

The signs' wording is not modelled: `HSSignage` prints it with translatable labels ("HIGH STREET SAVINGS", the fascia's name).

| What | Where | Needed |
|---|---|---|
| Real windows and shopfronts on the neighbours' walls | the plum brick is one flat sheet | A neighbours' kit (shopfronts across the street, doors on the back lane) |
| The signs' lettering | `Label3D` in the default font | A display typeface (a font file, `assets/fonts/`), or raised brass letters per language |
| Floors darker than the walls (art bible) | the terrazzo is the Grand Bank's, lighter than the jade | High Street's own floor sheets |

## High Street railings and plain stair flights (#727, #751, 2026-12-06; built in Blender, the props' sheet)

Built headless by `tools/blender/build_hs_railings.py` (`D:/blender/blender.exe -b --python ...`, `-- --preview=PREFIX` for Workbench stills) on `tools/blender/hs_props_kit.py`. One file, `assets/models/high_street/hs_railings.glb` (source `art/high_street/hs_railings.blend`), 2,712 triangles, objects `kit__<piece>__paint` on the props' swatch sheet `hs_props_paint.png` (read only: this script does not repaint it). They are pieces, not props: `HSRailings` lays them along every `Level._add_railing` run and every plain flight of `HSLinks.STAIRS` on High Street and merges them per storey; `HSArtProps` reads the file beside `hs_public_props.glb`. The shared builders and their colliders are untouched (other maps keep the steel boxes); without the file the boxes stay.

| Piece | What | Triangles | Fits |
|---|---|---|---|
| `rail_span` (#727) | 1 m of the run between two posts, scaled along its length to a bay of at most 2.2 m: a green marble kerb with a brass fillet, an iron bottom rail, a brass handrail on an iron core | 52 | the slab: 0.12 m across, `Level.EDGE_H` (1.25 m) to the handrail's top |
| `rail_baluster` (#727) | A cast-iron baluster with a turned foot and a brass knop, one every 0.22 m or so | 108 | between the bottom rail and the handrail |
| `rail_post` (#727) | A newel post at every end, corner and bay: a marble plinth, a square iron shaft with a brass band, a brass cap and ball | 308 | 0.17 m square, the ball 8 cm over the handrail |
| `stair_grand` (#751) | Twenty cream marble treads with rounded nosings carrying a brass strip, cream risers, a plaster soffit; 1 m wide, scaled to the flight | 242 | a flight of 8 m run and 3.7 m rise, the steps straddling the ramp's top |
| `stair_runner` (#751) | A jade runner with cream borders, a brass rod at the back of every tread; scaled to 0.62 of the flight's width | 1,304 | on `stair_grand` |
| `stringer_grand` (#751) | A green marble stringer under a brass cap, one each side | 28 | 0.09 m thick, just outside the flight, inside its opening's margin |
| `stair_service` (#751) | Steel treads with a black rubber nosing and an amber safety line, green iron risers, a steel soffit | 282 | as `stair_grand` |
| `stringer_service` (#751) | A green iron plate with a steel flange and a line of rivets | 388 | 0.05 m thick |

Where: the grand finish on the deposit stair and both vault flights; the service finish on the four staff flights, the cellar stair and the café's back stair. The grand stair keeps its own model (`hs_grand_stair.glb`) and the fire escape is its own prop (#809, still greybox). On seed 0 the level draws 42 runs (4 of them buried in a wall and skipped), 111 posts, 763 balusters and 9 flights as 24 meshes, 133,050 triangles, one material.

Still needed:

| Need | Stand-in today | Wanted |
|---|---|---|
| A balustrade down the open side of a flight | none: the flights have no side collider, and a rail a player walks through would lie | A solid sloped rail (a collider, so a gameplay change) with this kit's handrail on it |
| Shadows from the balusters | none (as the rest of the dressing) | A cheap shadow proxy per run if the atrium wants it |
| The fire escape's flight and landing | **The flight done 2026-12-06** (`hs_street_props.glb`'s `fire_escape`, #809); the landing's rails are this kit's | A grated landing |

## High Street street and yard props (#798, #801, #805 to #809, 2026-12-06; built in Blender, the props' sheet)

Built headless by `tools/blender/build_hs_street_props.py` (`D:/blender/blender.exe -b --python ...`, `-- --preview=PREFIX` for Workbench stills) on `tools/blender/hs_props_kit.py`. One file, `assets/models/high_street/hs_street_props.glb` (source `art/high_street/hs_street_props.blend`), 6,004 triangles, every mesh `kit__<kind>__paint` on the props' swatch sheet `hs_props_paint.png` (read only: no texture is added or repainted), so one material. Read by `HSArtProps` (`STREET_KIT`), laid by `HSYardArt` (`scripts/levels/high_street/hs_yard_art.gd`): the fence, the fire escape and the flagpole are merged into three meshes with no shadow (the fence's slabs and the flight's ramp stay as shadow casters only); the gate, the vans and the cart are their own bodies' meshes, swapped. Colliders, ids and behaviour are their builders'.

| Kind | What | Triangles | Fits |
|---|---|---|---|
| `yard_fence` + `yard_fence_post` (#806) | A 2 m bay: a concrete kerb, a corrugated bottle-green sheet between two steel rails, a row of steel spikes, a green post with a brass cap; a closing post a run. 14 bays and 5 closing posts round the yard and down the alley | 188 a bay, 56 a post | 2.4 m high, 0.12 thick (the fence's collider) |
| `yard_gate` (#805) | A roll-up shutter between two green guides under its roller's housing (coral end caps, a brass plate): ribbed steel slats, an amber and black bar at its foot, a padlocked hasp low on the lane's side (where the thermal charge burns), a brass lift handle on the yard's side | 512 | 4.0 x 2.4 x 0.15 (its collider); hidden when it is open, as the box was |
| `fire_escape` (#809) | An iron stair up the east wall: 40 open steel treads with an amber nosing between two green stringers, five beams out of the wall under its upper half, a brass hand rail on the wall | 1,224 | The flight's 14 m run, 7.4 m rise, 1.4 m width; a tread's top is the ramp's height at its middle |
| `flagpole` (#798) | A cream pole on a stepped green base with brass collars and a brass ball, a halyard on its cleat, the bank's flag (jade, a cream band) caught mid-wave | 380 | 9 m to the ball (as `hs_flagpole.glb`, which stays as the stand-in) |
| `news_van` (#801) | A cream van with a coral band and a jade skirt, the station's roundel (no lettering), a dark edit-suite window, a sliding door, a roof rack with a dish on its mast, a whip aerial, an equipment case, a ladder up the back | 1,586 | 5.0 x 2.6 x 2.2 (its collider) |
| `courier_van` (#807) | A squat green strong-box van with a cream band and the firm's brass seal, a barred window, double doors under a hasp and padlock, an amber beacon, a roof vent | 1,410 | 3.0 x 2.1 x 1.8 (its collider) |
| `cash_cart` (#808) | A flat steel trolley on four castors with an amber edge; a shelf under it with two strong boxes and banded notes; a push bar | 648 | 1.3 x 0.6 x 0.8: its deck is the collider's top (the bags lie on it); the push bar rises 0.37 m over it at one end |

Still needed:

| Need | Stand-in today | Wanted |
|---|---|---|
| The crew's dispatch van (#802) | the shared van model, every map's | Its own pass, with the other maps |
| The news van's crew, its open side door | none | A camera operator at the door (a character, not a prop) |
| Lettering on the vans and the flag's emblem | bands and roundels, no text | `WorldSign` text or a printed sheet, translatable |
| Lit lamps on the vans (head lamps, the courier's beacon) | painted lenses | A glow key if the nights want them lit |
| The fire escape's landing | the roof slab and this map's railings | A grated landing to match |

## High Street vault door set (#763 to #766, 2026-12-06; built in Blender)

Built headless by `tools/blender/build_hs_vault_door.py` (`D:/blender/blender.exe -b --python ...`, `-- --preview=PREFIX` for Workbench stills) on `tools/blender/hs_props_kit.py`. One file, `assets/models/high_street/hs_vault_door.glb` (source `art/high_street/hs_vault_door.blend`), objects `vault__<piece>__<key>` (`paint`: the props' swatch sheet `hs_props_paint.png`, read only; `detail`: this set's own picture; `lamp`: a lens the game tints), 6,284 triangles in the file. High Street only: the other maps keep `models/shared/big_vault_door.glb`. `HSVaultDoorArt` places them over the obstacles `HSLayers` builds; every piece fits the collider it dresses (checked by the build and by `test_high_street_vault_door_art`).

| Piece | What | Triangles | Fits |
|---|---|---|---|
| `leaf` (#763) | The swinging door: a steel slab recessed in the surround, a jade plate in a brass rule, a round steel boss with a brass ring and twelve bolts, a jade dish, the bars' brass keeps, strap hinges, rivets, hazard stripes; on its back the inside release (a coral lever under a PULL label) | 2,350 | the door's collider, 2.0 x 2.6 x 0.4 |
| `wheel` (#763) | The door's five-spoke brass wheel with knobbed spokes, about its hub (`GBVaultDoor.wheel_visual` turns it) | 540 | the collider's front |
| `bolt_p`, `bolt_n` (#763) | A steel locking bar per side, placed twice (`GBVaultDoor.face_bolts` draws them 0.245 m as the wheel finishes) | 88 each | the doorway |
| `surround` (#763) | The fixed frame: cream marble jambs on jade plinths with jade panels and the handles' brass roses, a head with a brass arch, the VAULT plate, three lamp housings, a keystone and a brass cornice, the hinge barrels, the locks' steel wall plates and brass conduits; a plain band with brass rules on the vault's side | 1,810 | no collider; leaves the 2 m doorway clear |
| `handle` (#764) | A wheel handle: a four-spoke brass handwheel on a steel axle with a coral crank knob (the game turns the pair with the wheel) | 366 | 0.3 m cube |
| `dial` (#765) | The combination dial: a brass case, a black bezel, a cream face numbered 0 to 90 with a hundred ticks, a knurled brass knob with a jade cap, a coral pointer | 402 | 0.4 x 0.4 x 0.2 |
| `thermal` (#766) | The thermal lock: a steel case, cooling fins, the drill's target (a coral plug in a brass collar), a heat gauge in the red, a HEAT label, hazard stripes | 600 | 0.5 x 0.6 x 0.25 |
| `lamp` | A warning lamp's lens: three over the door, one on each lock (`GBVaultDoor.lock_lamps`: amber locked, green unlocked) | 40 | - |

The door as placed (leaf, wheel, four bars, surround, three lamps) is 5,172 triangles: about the `big_` guide (5,000).

| Texture | What |
|---|---|
| `assets/textures/high_street/hs_vault_details.png` | 1024 x 512. Left half: the dial's face, the VAULT plate, hazard stripes, the heat gauge, the HEAT and PULL labels (a 5 x 7 pixel face drawn by the script). Right half: each of them mirrored in place, which a mirrored layout reads so the letters still read |

| What | Where | Needed |
|---|---|---|
| The plate's and labels' lettering | a pixel face painted into the picture, English only | A display typeface, or a word-free plate, when the signs get theirs |
| The dial's turn while it is cracked | the knob and face are still | A turning knob driven by `SafeEar` (a gameplay hook, not art) |
| A scorched plate once the thermal lock is drilled | the lock's model hides, as its box did; its wall plate stays | A burnt-through variant |
| Door sounds | as before (`sfx_vault_wheel_clank`, `sfx_vault_door_swing`) | - |

## High Street notice board and nine office and back-room props (#790, #735, #736, #738 to #741, #745, #756, #757, 2026-12-06; built in Blender, the same two sheets)

Built headless by `tools/blender/build_hs_public_props_3.py` (`D:/blender/blender.exe -b --python ...`, `-- --preview=PREFIX` for Workbench stills) on `tools/blender/hs_props_kit.py`. A third props file, `assets/models/high_street/hs_public_props_3.glb` (source `art/high_street/hs_public_props_3.blend`), 12,457 triangles: the first two share a triangle guide (`test_asset_budgets`) and are not grown. Objects `kit__<kind>__<key>`: `paint` on the props' swatch sheet `hs_props_paint.png`, `art` on the pictures' sheet `hs_wall_art.png` (both read only: no texture is added or repainted), `lamp` a lit shade or pilot lamp (the wall lamps' glow material). Drawn by `HSArtProps` in place of the stand-ins; the footprints are `GBPolishKit`'s (the colliders `HSDressing` plans), not solid and no shadow for the board, as before.

| Kind | What | Triangles | Fits |
|---|---|---|---|
| `notice_board` (#790) | A cork board in a moulded walnut frame under a brass plate, brass corner studs; pinned to it two or three prints from the pictures' sheet (posters, a chart, a warning plate), typed sheets with ink lines and coloured notes, each on its own pin. 3 looks (walnut, dark walnut, walnut; different layouts) | 586 each | 1.2 x 1.0 hung 1.16 m up (the stand-in stood on the floor), 5 cm deep |
| `globe_stand` (#741) | A jade globe with cream and amber lands and ice caps, tilted 23 degrees in a brass meridian with a finial, on a turned walnut column with a brass collar and three sprung legs on brass ball feet | 888 | 0.65 x 1.15 x 0.65 (its collider) |
| `floor_lamp` (#740) | A brass standard lamp: a stepped foot, a stem with a walnut grip and beads, a lit drum shade in brass rims on a spider, a finial, a pull chain with a coral bead | 632 | 0.45 x 1.7 x 0.45 |
| `photocopier` (#735) | A cream copier on a rubber plinth: two paper drawers with steel pulls, a dark platen under a lid with a grip, a green sloped panel with a screen and three buttons, an out tray with copies, side vents, a ream on top and a typed note taped to its front | 894 | 1.0 x 1.05 x 0.7 |
| `server_cab` (#745) | The branch's computer: a green steel cabinet on rubber feet, a steel door frame over a dark rack with two tape reels and a brass head, two rows of pilot lamps (four lit), five toggles and a dial, three vented drawers with pulls and lamps; side louvres, three cables over its top | 1,615 | 0.7 x 2.0 x 1.0 |
| `workbench` (#738) | A walnut top on a steel frame with a shelf: a green vice with a brass bar, a tool rail with a saw, a spanner and three screwdrivers, a coral tool box, a jade oil can, a mug, a drawing under a brass weight; a green drawer unit, three tins and a crate under it | 1,462 | 2.0 x 1.1 x 0.8 |
| `safe_box` (#736) | A squat green safe on brass ball feet: a brass-trimmed door with a cream dial and ticks, a three-spoke handle with coral knobs, two hinges, rivets, a maker's plate | 896 | 0.7 x 0.9 x 0.6 |
| `coin_sacks` (#739) | Three cream sacks tied in coral with the mint's brass seal, one thrown across them tied in jade, one tipped over with its mouth open on brass, spilling brass and silver coins | 1,370 | 1.1 x 0.75 x 0.9 |
| `tool_chest` (#756) | A coral roller cabinet on four castors: five drawers with steel pulls, a brass lock, a push bar, a steel top with a rubber mat, a hammer, a tin, a roll of tape, a mug and a spanner | 1,352 | 1.0 x 1.0 x 0.5 |
| Round 9's kinds (#856), in a sixth file `hs_public_props_6.glb` (`tools/blender/build_hs_public_props_6.py` on `hs_props_parts.py`, source `art/high_street/hs_public_props_6.blend`; drawn by `HSHallArt`, `HSDoors.transoms()`, `HSSecurityArt`, `HSMineBreachArt` and `HSDepositArt`). Hall: `hall_column` (540), `stair_base_side` / `_back` / `_top` (201, 522, 4), `mezz_fascia` / `_wall` / `_corner` (224, 136, 106). Doors: `door_transom` (700), `door_transom_steel` (332). Security: `blind_window` (508), `cam_mount` (168), `cam_head` (334). Under the vault, on the cellar and mine's sheet: `vault_soffit` / `_spalled` / `_plate` (180, 352, 416), `vault_girder` (600), `vault_corbel` (88), `breach_shaft` (876), `breach_rim_top` (1,296), `hoist_panel` (447), `hoist_post` (196), `crate_step` (520). Deposit hall: `dep_pillar` (540), `wall_bench` (1,000), `queue_rail` (954), `booth_partition` (532), `booth_header` (924), `booth_curtain` (644), `booth_table` (578), `booth_chair` (428), `box_tray` (132), `day_grille` (864), `guard_lectern` (634), `box_bank` (980 a metre), `box_bank_low` (672 a metre) | The hall's green-and-gold columns, panelled stair base and balcony fascia; glazed and louvred door overpanels; a camera housing on a bracket and a blind window; the vault's concrete underside with girders, the broken shaft and rim of the 1.6 m hole, the coal hoist's lever box and post; the deposit hall's pillars, booths, benches, grille, lectern and walls of deposit boxes | 17,628 in all | each kind's box is in `BOXES` in the build script |
| Round 8's scripted props, in a fifth file `hs_public_props_5.glb` (`tools/blender/build_hs_public_props_5.py`, source `art/high_street/hs_public_props_5.blend`; drawn by `HSVaultArt` over the obstacles' boxes): `staff_door` (#749, 2,104), `side_door` (#750, 1,988), `key_hook` (#773, 458), `digit_spot` (#721, 1,262), `safe_book` (#746, 776), `security_console` (#720, 1,716), `timelock_gate` (#767, 1,778), `day_gate` and `lobby_door` (#768, 2,044 and 1,588), `bullion_cage` and `cage_bars` (#769, 900 and 232 a metre), `deposit_box` (#771, 363), `breaker` (#748, 938), `fire_alarm` (#725, 392) | A pair of jade panelled leaves with round windows and a badge reader; a pair of riveted dark green steel leaves with coral push bars; a walnut key board with a key on a coral fob; a walnut writing table with a card index, minutes and a guest book; an iron cupboard with a sloped top and an open oxblood ledger; a dark green console with coloured keys, a keypad and two monitors; a wall of steel bars with a brass time lock and its clock; dark green grilles with brass collars, rosettes and finials; square steel bars with a hazard band and a brass padlock; a brushed steel box door with a number plate and two keyholes; a louvred cabinet with a gauge and a coral knife switch; a coral call point with a glass pane, a hammer on a chain and a brass bell | 16,539 | Each inside its obstacle's box (the collider), a handle or a flange a few centimetres proud; a door is stretched to its doorway if the layout changes its width |
| `canteen_set` (#757) | A cream-topped table with a steel edge on two trestle legs and a stretcher, four tube chairs (two coral, two jade), a tray with a plate, a sandwich and a mug, two sauce bottles, a napkin box, salt and pepper, a bowl | 1,590 | 1.8 x 0.95 x 1.9 |
| Round 8's twelve kinds, in a fourth file `hs_public_props_4.glb` (`tools/blender/build_hs_public_props_4.py` on `hs_props_parts.py`, source `art/high_street/hs_public_props_4.blend`): `desk_drawers` (#706, 1,912), `plant_fern` (#705, 1,512), `filing_cabinet` (#731, 680), `records_shelf` (#719, 1,970), `parcel_cage` (#761, 1,188), `serving_counter` (#758, 1,856), and the ceiling's `ovh_pendant` (#784, 494), `ovh_lantern` (#783, 318), `ovh_vent` (#782, 174), `ovh_bulkhead` (#781, 452), `ovh_sprinkler` (#780, 164), `ovh_cable_tray` (#779, 566) | A walnut partners' desk with a lit banker's lamp, a coral telephone and a ledger; a Boston fern in a coral pot; a green four-drawer cabinet with one drawer open; a walnut bay of box files, ledgers and archive boxes; a roll cage of tied parcels and a mail sack; a cream and jade servery with a tray slide, three wells, heat lamps (lit) and a till; a jade schoolhouse pendant, a brass lantern, a cream diffuser, a caged bulkhead lamp, a brass sprinkler head and a ladder tray of coloured cables (the lamps lit) | 11,286 | The floor kinds their stand-ins' footprints (the desk's lamp to 1.25 m, the fern's fronds to 0.46 m out); the ceiling kinds inside `HSOverheads.KINDS`' boxes |

Still needed:

| Need | Stand-in today | Wanted |
|---|---|---|
| The props kit's four other kinds: desk with drawers (#706), fern (#705), filing cabinet (#731), records shelf (#719) | **Done 2026-12-06** (`hs_public_props_4.glb`, the row above); `hs_room_props.glb` stays as the stand-in | None |
| Crates (#759), pallet stack (#760) | the dressing kit's flat pieces, in the café's cellar only (the serving counter #758 and the parcel cage #761 are **done 2026-12-06**, the row above) | Art-bar builds with the cellar's own pass |
| Coat hooks (#795), meeting table (#742), pair of desks (#744), supervisor desk (#743), sorting table (#762) | in the dressing kit, but `HSDressing` places none of them on High Street (seed 0's plan) | Nothing until a room lists them; the issues could be closed as not on the map |
| Light from the floor lamp | the shade glows (emissive); the room's light is the level's | A small light if the lounge wants it |

## High Street wall pieces, drum and water cooler (#785 to #789, #791, #792, #794, #755, #737, 2026-12-06; built in Blender, the props' sheet and a sheet of pictures)

Built headless by `tools/blender/build_hs_public_props_2.py` (`D:/blender/blender.exe -b --python ...`, `-- --preview=PREFIX` for Workbench stills) on `tools/blender/hs_props_kit.py`. A second props file, `assets/models/high_street/hs_public_props_2.glb` (source `art/high_street/hs_public_props_2.blend`), 7,310 triangles: `hs_public_props.glb` has its own triangle guide (`test_asset_budgets`) and is not grown. Objects `kit__<kind>__<key>`: `paint` on the props' swatch sheet `hs_props_paint.png` (read only: this script does not repaint it), `art` on the new `assets/textures/high_street/hs_wall_art.png` (1024 x 1024, painted from shapes by `tools/blender/hs_wall_art.py`; no lettering, a poster's words are bars), `lamp` the sconce's globe (the wall lamps' glow material, no picture). A kind with more than one look has variants `kit__<kind>_v1__...`; `HSArtProps.variant` picks one by where the piece stands.

A wall piece's origin is on the floor at the wall's face (z = 0 the plaster, +z the room). `HSWallHang` finds that face for each planned piece (the plan puts it on the grid line, inside the wall) and does not draw a piece with no wall behind it, across a pilaster or wall lamp of the wall kit, behind a tall piece of furniture, or (the sconce) in a room whose walls carry the kit's own lamps. Not solid, no shadow, as before.

| Kind | What | Triangles | Looks | Fits |
|---|---|---|---|---|
| `poster` (#789) | A print in a hanger: a rail top and bottom (walnut or steel), brass clips | 190 | 4: a piggy bank under a coin, a brass key, a holiday sun, the employee of the month | 0.6 x 0.8 at 1.1 m, 3 cm deep |
| `extinguisher` (#788) | A coral extinguisher on a steel bracket and shelf: a brass head with a lever and a gauge, a rubber hose clipped down its side, a cream band; its flame sign above | 710 | 1 | 0.24 wide, 0.45 to 1.4 m, 0.2 deep |
| `switch_box` (#791) | A green iron cabinet: a raised door on brass hinges with a warning plate and three lamps, a lever with a coral knob, a steel conduit up the wall on two saddles | 820 | 1 | 0.5 wide, 1.1 to 3.2 m, 0.14 deep |
| `sconce` (#787) | A brass wall light: an oval back plate, a swan-neck arm with a bead, a cup, a lit globe | 368 | 1 | 0.3 wide, 2.04 to 2.4 m, 0.24 deep |
| `picture` (#785) | An oil painting in a deep moulding with a gilt slip, corner bosses and a brass plate | 174 | 3: a sunset sail, the branch on its hill, a still life with a stack of coins (frames gilt, walnut, dark walnut) | 0.9 x 0.7 at 1.25 m, 6 cm deep |
| `picture_tall` (#786) | A portrait in the same moulding | 174 | 3: the founder (top hat, moustache, monocle), the dowager (pearls, lorgnette), the prize pig | 0.7 x 1.0 at 1.25 m, 6 cm deep |
| `conduit` (#792) | Three pipes (steel, green, steel) on four strapped brackets, couplings, a junction box, a coral hand wheel | 1,050 | 1 | 4.0 long, 3.07 to 3.37 m, 0.13 deep |
| `chart` (#794) | A board in a steel frame, a pen tray with two pens and a rubber | 246 | 2: a rising line over bars, a pie and bars with a sticky note | 1.2 x 0.8 at 1.15 m, 8 cm deep |
| `drum` (#755) | A steel drum with rolling hoops, a sunk lid with two brass bungs, a band and a label | 562 | 2: green with a cream band, coral with an amber band | 0.6 x 0.9 x 0.6 (its collider) |
| `water_cooler` (#737) | A cream cooler: a bottle upside down in a steel collar, a coral and a jade tap over a drip tray, a slatted vent, a tube of paper cups | 942 | 1 | 0.4 x 1.35 x 0.4 (its collider) |

Still needed:

| Need | Stand-in today | Wanted |
|---|---|---|
| The notice board and the remaining placeholder kinds of the dressing kit | **The board and nine kinds done 2026-12-06** (`hs_public_props_3.glb`, see above); the rest are listed there | Their own art-bar builds |
| Light from the dressing's sconces | the globe glows (emissive); the room's light is the level's | A small light per sconce if the offices want it |
| A sconce matching the wall kit's in the public rooms | the wall kit's own lamps (#684); the dressing's sconce is left out there | One design for both, if the two are ever seen together |

## High Street office and back-room props (#722 to #724, #730, #732 to #734, #718, #726, 2026-12-06; built in Blender, the same sheet)

Built headless by `tools/blender/build_hs_public_props.py` from `tools/blender/hs_back_room_props.py` (one function per piece, on `hs_props_kit.py`; `-- --preview=PREFIX --preview-rows=back` for Workbench stills of this row). They share the public-room props' file (`assets/models/high_street/hs_public_props.glb`, now 17 kinds and 19,616 triangles; source `art/high_street/hs_public_props.blend`) and their painted sheet, `hs_props_paint.png`, with four swatches appended (cardboard, banknote green, pale glass, amber); the cells that were there are painted as they were. One material, so a room's props are still one draw. `HSDressing` places the seven dressing kinds (same kinds, footprints and colliders as `GBPolishKit.KINDS`); `HSArtProps.dress` draws the last two on their obstacles' own boxes.

| Kind | What | Triangles | Footprint |
|---|---|---|---|
| `drinks_cabinet` (#722) | A walnut cocktail cabinet on brass feet: panelled doors, a green marble top with a tray of tumblers, an ice bucket and bottles, a mirrored back with a shelf of more, a brass cornice | 1,484 | 1.3 x 1.7 x 0.5 |
| `trophy_case` (#723) | A walnut base with four drawers; above it a plum velvet back, brass posts, glass cheeks and a glass shelf: a big two-handled cup, a shield, a silver bowl, three cups and a rosette | 1,358 | 1.4 x 1.9 x 0.5 |
| `count_table` (#724) | A baize top in a walnut rim on steel legs: two note counters, banded stacks of notes, a tray of rolled coins; coin sacks on the shelf underneath | 1,488 | 2.0 x 1.0 x 1.0 |
| `box_stack` (#730) | Three archive boxes a little askew: lipped lids, hand holes, labels with a coral stripe; the top lid ajar on a sheaf of papers | 420 | 0.7 x 0.95 x 0.5 |
| `cash_trolley` (#732) | Two steel decks on four posts and rubber castors, a brass push handle, bricks of notes and a jade cash box above, coin sacks below | 1,286 | 1.1 x 1.15 x 0.65 |
| `coat_stand` (#733) | A turned walnut post on a weighted base, brass hooks and a finial; a cream mackintosh, a plum scarf and a bowler | 1,000 | 0.5 x 1.85 x 0.5 |
| `money_pallet` (#734) | A wooden pallet of banded bricks of notes three layers deep, strapped, with a coral tally tag; the top layer a brick short | 1,352 | 1.2 x 1.05 x 1.0 |
| `deposit_desk` (#718) | The deposit hall clerk's desk: a walnut counter with three panels in brass rules and a foot rail on the customers' side, a kneehole and drawers on the clerk's, a green marble top; a banker's lamp, the open register, a bell, a pen stand | 1,328 | the obstacle's collider, 2.4 x 1.0 x 0.8 (the lamp rises 0.38 above it) |
| `teller_gate` (#726) | The tellers' gate: a wide walnut gate, the same on both faces: panelled lower halves with a brass kick plate, frosted panes behind a brass grille, a middle post, a push plate and pull on its free edge, hinge knuckles | 1,020 | the obstacle's collider, 2.0 x 2.4 x 0.15 |

| What | Where | Needed |
|---|---|---|
| The coat stand in a room | The office mood lists it third among its corner pieces and no room of the current plan reaches it: it is in the kit, unplaced | A placement (a level-design change), if it is wanted |
| The note counters' screens, the labels' writing | flat swatches, no lettering | A small picture, as the vault's details have, if they are ever read up close |
| The mirror in the drinks cabinet | a pale glass swatch | A reflection is not worth a probe here |
| Sounds (the gate's swing, the desk's bell) | as before (the shared door sounds; no bell) | A `sfx_desk_bell` if booking a viewing gets a sound |

## High Street public-room props (#707 to #713, #717, 2026-12-06; built in Blender, one painted sheet)

Built headless by `tools/blender/build_hs_public_props.py` (`D:/blender/blender.exe -b --python ...`, `-- --preview=PREFIX` for Workbench stills) on `tools/blender/hs_props_kit.py` (rounded boxes, lathes, tubes and blades with area-weighted normals; every face takes a swatch of the sheet). One file, `assets/models/high_street/hs_public_props.glb` (source `art/high_street/hs_public_props.blend`), one mesh per kind (`kit__<kind>__paint`, and `kit__vending__glow`), 8,880 triangles. They replace the placeholder blocks of the same kinds in `hs_dressing_kit.glb` (which stay as the stand-in when this file is missing); `HSDressing` places and collides them as before and `HSArtProps` draws them, one mesh per room.

| Kind | What | Triangles | Footprint (m) |
|---|---|---|---|
| `lounge_set` (#707) | Two facing sofas (oxblood leather and plum velvet: rolled arms, seat and back cushions, a scatter cushion each, brass ball feet) over a walnut coffee table with a brass tray, a jade teapot and cups, a paper and a little plant | 1,946 | 2.0 x 0.9 x 2.2 |
| `plant_tall` (#708) | A palm in a jade glazed pot with a brass band: a ringed trunk and three tiers of fronds | 1,108 | 0.6 x 1.6 x 0.6 |
| `cafe_set` (#709) | A marble-topped bistro table on a jade pedestal with a brass collar, a cup, a pot and a menu, and two bentwood chairs with coral seats | 1,286 | 1.8 x 0.78 x 0.9 |
| `leather_chair` (#710) | A club armchair in oxblood leather: rolled arms with brass studs, a jade cushion, brass ball feet | 1,244 | 0.85 x 1.0 x 0.85 |
| `display_plinth` (#711) | A green marble plinth with brass bands, a cream panel and a brass plate; on a jade cushion on top, the branch's brass piggy bank | 668 | 0.7 x 1.3 x 0.7 |
| `bust` (#712) | A founder's bust in cream marble (a moustache, a brass monocle) on a green marble pedestal with brass bands and a plate | 1,004 | 0.5 x 1.75 x 0.5 |
| `vending` (#713) | A chunky coral-enamel machine with a cream top and header, side grilles, a coin panel and a tray; its brass-framed front is a lit picture | 888 + 6 | 0.9 x 1.9 x 0.8 |
| `umbrella_stand` (#717) | A brass stand with a jade ceramic band and three furled umbrellas (coral, plum, jade) with walnut crook handles | 730 | 0.36 x 0.95 x 0.36 |

| Texture | What |
|---|---|
| `assets/textures/high_street/hs_props_paint.png` | The swatch sheet: 8 x 4 swatches (leathers, cloth, walnut, brass, marble, jade, enamel, leaf greens), each a painted gradient from shade to light |
| `assets/textures/high_street/hs_props_paint_orm.png` | Its roughness (green) and metal (blue) picture |
| `assets/textures/high_street/hs_vending_panel.png` | The vending machine's lit front: shelves of bottles and cans, a header with a cup, a small screen (no wording) |

| What | Where | Needed |
|---|---|---|
| The other 100-odd dressing kinds (desks, cabinets, count tables, ...) | `hs_dressing_kit.glb`, placeholder blocks | The same treatment, kind by kind (they can join this sheet) |
| Knock-over versions | none | These eight are fixed dressing; a throwable umbrella or cushion would be a separate prop |

## High Street wine cellar and forgotten coal workings (#823's art pass, 2026-12-06; built in Blender, their own sheets)

**The story the art tells (owner's direction):** an old coal mine that was forgotten about when the bank was built. The mine is older than the bank and the bank went up on top of it without anyone knowing it was there. So the workings are an earlier era than the wine cellar (hewn rock, rough timber, oil lamps, nothing electric, nothing of the bank's), the boarded doorway in the cellar is where a builder walled them off and forgot, and where the bank meets the mine its structure intrudes (a foundation wall across a gallery, a brick pier set down on the old rail, the vault's steel and concrete underside showing through the rock). The closure board says 1931; no sign on High Street gives the bank a founding date, and any that is added must be later.

Built headless by `tools/blender/build_hs_cellar_mine.py` (`D:/blender/blender.exe -b --python ...`, `-- --preview=PREFIX` for EEVEE stills, `--sheets=DIR` for the sheets' previews) on `tools/blender/hs_props_kit.py`, the sheets painted by `tools/blender/hs_cellar_sheets.py`. One file, `assets/models/high_street/hs_cellar_mine.glb` (source `art/high_street/hs_cellar_mine.blend`), 48 kinds, 30,223 triangles, meshes `kit__<kind>__<key>` on three keys: `cellar` (the kit's own swatch atlas `hs_cellar_paint.png` + `_orm`), `decal` (`hs_cellar_decals.png`, alpha: cobwebs, coal dust, scrapes, stains, shards) and `flame` (a lit glass). Also three wall pieces (`wall__seg_cellar`, `wall__seg_mine`, `wall__seg_tunnel`, read by `HSWalls`). Read by `HSArtProps` (`KITS`), laid by `HSCellarArt` (`scripts/levels/high_street/hs_cellar_art.gd`): the pieces are merged into one mesh per room (cellar, workings, tunnel) and key, no shadow. Every greybox body keeps its collider, name and script; only its box mesh goes. Without the file the greybox below stands as before.

**Surfaces** (no lettering on any): `hs_wall_cellar.png` (old brick over a stone plinth, flaking limewash, damp), `hs_wall_mine.png` (rock beds and a thick coal seam, pick marks; the tunnel uses its foot up to the 1.3 m roof), `hs_floor_flagstone.png`, `hs_floor_coal.png`, `hs_ceiling_cellar.png` (boards over the joists), `hs_ceiling_mine.png` (rock plates), each plan sheet with a `_normal` twin. `HSWalls` styles `cellar`, `mine`, `tunnel`; `HSSurfaces` finishes `flagstone`, `coal_floor`, `cellar_boards`, `coal_roof` by room (`OLD_ROOMS`). The street's ground is 0.5 m thick over these rooms, so `HSCellarArt` hangs each room's ceiling as a thin panel under it (y -0.55) and the joists and timber sets under that.

| Kind | What | Triangles | Where |
|---|---|---|---|
| `wine_rack`, `barrel` | The movable rack (1.5 x 1.6 x 0.45) and barrel (0.6 x 0.9 x 0.6): named as `HSCafeCrate`'s furniture, drawn by the crate itself | 1,048 / 646 | In front of the boards (the crate's hook lands with the café back's art pass; boxes until then) |
| `wine_rack_wall`, `wine_rack_long` | Timber racks, diamond bins, dusty bottles foot out, a cobweb | 1,394 / 1,624 | `WineRackWest1/2`, `WineRackEast` |
| `barrel` (fitted), `barrel_toppled`, `wine_crate`, `broken_bottles`, `bottle_cluster` | The cellar's clutter | 646 / 736 / 998 / 156 / 415 | `CellarBarrel1..3`, `CellarBarrelToppled`, `CellarCrate`, `BrokenBottles`; two clusters in the south corners |
| `dead_bulb`, `dim_bulb`, `cellar_joist`, `cobweb_corner`, `damp_patch` | A dead bulb in its web, one that still glows, six joists (two trim the hatch), a web in every corner, damp on the flags | 189 / 185 / 144 / 4 / 2 | Under the ceiling panel; the floor |
| `coal_trail`, `rack_scrapes` | The tells: coal dust running out from under the rack, scrape marks where it was dragged | 2 / 2 | `CoalDustTrail`, `ScrapeMarks1/2` |
| `cellar_arch`, `cellar_boards`, `board_stubs`, `loose_boards`, `cobweb_sheet` | The bricked arch; ten rough planks nailed over it (on the boards' own `Mesh`); once pulled, the planks on the floor and the splintered ends left on the arch (under `LooseBoards`); the draught's web (`Cobweb`, it still sways) | 992 / 1,570 / 1,292 / 515 / 4 | The CEL-MIN doorway (-28, -26) |
| `hatch_ladder`, `hatch_collar` | The ladder from below (flat iron stiles, round rungs, stand-offs) and the hatch's opening: a header between two trimmers, board linings, frost creeping down | 856 / 344 | The freezer hatch, cellar side (the lid and the freezer's floor are the café back's) |
| `mine_post`, `mine_cap`, `tunnel_post`, `tunnel_cap` | Pit props with foot blocks and wedges; sagging cap beams | 204 / 223 / 116 / 176 | Wherever `HSMine` stands a `MinePost` / `TunnelPost` and lays a cap beam |
| `mine_track`, `coal_cart` | Rusted rail on rotten sleepers, one rail parted; the coal tub, loaded | 1,766 / 2,180 | Along `MineRailWest/East`; `CoalCart` |
| `gallery_set`, `gallery_rubble` | The caved-in gallery's leaning set with its snapped lintel; the fall that chokes it | 382 / 921 | `GalleryPost*`, `GalleryLintel`, `GalleryRubble1..3` |
| `coal_heap`, `coal_spill`, `tunnel_lump`, `pickaxe`, `miner_helmet`, `timber_stack`, `mine_bucket` | Heaps and spilt coal, rock bulges on the tunnel's walls (fitted to each lump's collider, turned to its nearest wall), what was left behind | 406 / 329 / 309 / 226 / 296 / 232 / 285 | `CoalHeap*`, `TunnelCoalSpill`, every `TunnelLump*`, `Pickaxe`, `MinerHelmet`; the stack and the bucket are extras by the chamber's east wall |
| `mine_lamp`, `mine_notice`, `tunnel_mouth` | An oil safety lamp on an iron bracket (its glass is `flame`), the closure notice's board (the lettering is the game's own sign), dry-stone packing over a lintel down to the crawl's height | 388 / 401 / 2,144 | Every `MineLamp*Cage` (turned to its nearest wall); `MineNoticeBoard`; every doorway from the workings into the tunnel |
| `bank_footing` | The bank intrudes: a board-marked concrete foundation wall on a spread footing, tie bars left sticking out, the old rock broken back round it | 846 | Across the caved-in gallery's far end, over the fall |
| `bank_pier` | A brick pier of the bank's on a concrete pad poured over the sleepers, the rail kicked up either side | 1,200 | **Not placed** (it would need a collider): for the layout pass |
| `vault_underside`, `drill_target`, `crate_platform`, `breach_rim`, `breach_rubble`, `rope_ladder` | For the chamber under the vault the tunnel is to reach: a 2 x 2 m bay of the vault's floor from below (concrete between steel joists, a spall with the bars showing), a chalked ring and cross on the ceiling, crates under a plank deck to stand on, the broken lip of the hole with its bent bars, what came down, a rope ladder | 968 / 364 / 1,262 / 630 / 353 / 456 | **Not placed**: models only, first pass, for the tunnel's new end |

**Follows the greybox, not its own table:** the timber sets, the rail, the lumps, the lamps, the mouth's packing and the tunnel's fill lights are placed from `HSMine`'s own nodes and `HSRooms`' cells for `TUN`, so they move with the tunnel when its route changes. **Light:** the lamps `HSCafeBack` and `HSMine` hang are kept; `HSCellarArt` adds dim fills with no shadow (one in the workings, one about every 11 m of tunnel) so the way through never crushes to black. **Still to do:** the walk-in freezer, the kitchen and the bin yard (the café back's own pass); the under-vault pieces want a second look once the chamber exists.

## Café kitchen, freezer and the forgotten mine: art needed (#823, 2026-12-06; greybox placeholders today)

The café's back rooms, rebuilt for layout and gameplay (#823): a smaller working kitchen, a walk-in freezer with a floor hatch under a stack of boxes, an old abandoned wine cellar under them with a boarded-up doorway hidden behind a wine rack, and the forgotten coal workings and old tunnel beyond. Everything is a named greybox box today, built in code: `scripts/levels/high_street/hs_cafe_back.gd` (tables `KITCHEN`, `FREEZER`, `CELLAR`, `BIN_YARD`, `HATCH_BOXES`, `CELLAR_MOVABLES`), `hs_cafe_crate.gd` (the movables), `hs_freezer_hatch.gd`, `hs_cellar_boards.gd` and `hs_mine.gd` (`PIECES`, `LAMPS`, the timber sets). Positions are plan space (unmirrored metres: `x` across, `z` north is negative, `y` the piece's centre height; the ground floor is 0, the cellar and the mine B1 = -3.7). A model must fit the box it replaces (same footprint and height; a **solid** piece keeps its box as the collider and the navmesh's obstacle) and stay out of the walk lines below. Odd layout seeds mirror x.

**Rooms** (HSRooms): kitchen `CAK` x -32..-22, z -22..-14, plus its back passage x -32..-25, z -26..-22; walk-in freezer `FRZ` x -25..-22, z -26..-22; bin yard `BIN` (open air) x -32..-22, z -34..-26; wine cellar `CEL` (B1) x -30..-22, z -26..-19; coal workings `MIN` (B1) x -29..-22, z -34..-26, plus the caved-in side gallery x -32..-29, z -31..-29; the old tunnel `TUN` (B1, a crawl: 1.3 m ceiling) x -27..-13, z -38..-34 (#830: it ends at the first incline now); the mine under the vault (#830, below). **Walk lines to keep clear:** the café door (-27, -14) to the freezer door (-24, -22); the freezer from its door to the hatch (x -24..-23); the cellar from the ladder's foot (-23.5, -24.4) west to the boards (-28, -24.4); the workings from the boards (-28, -26.8) by (-27, -30) to the tunnel's mouth (-25, -34); the tunnel along z -36.

**Kitchen, freezer and bin yard: done 2026-12-06 (the art bar).** `tools/blender/build_hs_cafe_back.py` (on `hs_cafe_kit.py`; `D:/blender/blender.exe -b --python ...`, `-- --preview=DIR` for stills) writes `assets/models/high_street/hs_cafe_back.glb` (40 kinds, 30,626 triangles; source `art/high_street/hs_cafe_back.blend`) and its own sheet `assets/textures/high_street/hs_cafe_back_paint.png` + `_orm.png` (24 swatches and eight printed pictures: the pea carton's faces, the hatch's chequer plate and chevrons, a snowflake, tin and jar labels; no lettering). `HSCafeBackArt` (`scripts/levels/high_street/hs_cafe_back_art.gd`) draws every row of the three tables below by a kind of the same name in snake case, adds what had no box (a wall shelf of pans, a specials board, a clock with a first-aid box and towel dispenser, an apron rail, the back door pinned open, the freezer's strip curtain and insulated wall panels, the hatch's rim, the yard's drain; and along the walls, without colliders, a clearing trolley, the cleaner's mop corner and dry-goods sacks in the kitchen, bin bags, pallets and a stack of milk crates in the yard), lays the yard's wall as `yard_fence` bays, and swaps the hatch leaf's and the pea boxes' own meshes; colliders, ids and behaviour are `HSCafeBack`'s. Biggest kinds: `dry_store_shelving` 2,389, `prep_island` 2,232, `sink_run` 1,604, `kitchen_range` 1,468; a pea box is 45. Still needed here: mist in the freezer (a particle or a scrolling card), the pass window in the café's wall, lit burners and a heat-lamp glow at night, the hatch's ladder (with the cellar), sounds as below. The wine cellar and the mine are a separate pass (`hs_cellar_mine.glb`).

### Kitchen kit

| Node / kind | What it should be | Size (x, y, z m) | Position rule |
|---|---|---|---|
| `KitchenRange` (solid) | A six-burner range with an oven below, steel, knobs | 0.8 x 0.9 x 1.2 | Against the kitchen's west wall, centre (-31.55, 0.45, -19.0) |
| `KitchenHobTop` | The range's black cast-iron hob top (pan supports) | 0.7 x 0.04 x 1.1 | On the range, y 0.92 |
| `KitchenFryer` (solid) | A twin-basket deep fryer | 0.8 x 0.9 x 0.6 | West wall, (-31.55, 0.45, -17.8), south of the range |
| `KitchenLineCounter` (solid) | A steel counter with a chopping board, north of the range | 0.8 x 0.9 x 1.3 | West wall, (-31.55, 0.45, -20.65) |
| `ExtractorHood` | A steel canopy hood with filters and a duct up into the ceiling | 0.9 x 0.5 x 3.5 | Over the cooking line, (-31.5, 2.35, -19.1); bottom edge 2.1 m |
| `PrepIsland` (solid) | A steel prep table with an undershelf of pots and a cutting board | 2.0 x 0.9 x 1.0 | Mid-kitchen, (-27.5, 0.45, -18.5) |
| `PansRack`, `PanHanging1..3` | A ceiling pot rack with hanging pans and a ladle | rack 1.8 x 0.06 x 0.5; pans about 0.3 across | Over the island, y 2.3 (pans hang down to 1.85) |
| `SinkRun`, `SinkBasin1..2` (solid run) | A double-bowl steel sink run with a pre-rinse spray arm and a drainer | 0.7 x 0.9 x 2.4 | Against the east (bank) wall, (-22.45, 0.45, -19.5) |
| `KitchenFridge` (solid) | An upright two-door steel fridge | 0.8 x 2.0 x 0.9 | East wall by the café's wall, (-22.5, 1.0, -15.25) |
| `ServingPass`, `PassHeatLamp` (solid pass) | The serving pass to the café: a counter with a heat-lamp gantry and a ticket rail (the wall above may later get a pass window) | counter 1.6 x 1.0 x 0.6; lamp 1.4 x 0.08 x 0.3 | Kitchen side of the café's wall, (-30.2, 0.5, -14.4); lamp y 1.75 |
| `KitchenSwingDoor` | The café-kitchen swing door with a porthole, pinned open flat against the wall | 1.0 x 2.1 x 0.06 | (-25.45, 1.05, -14.22), beside the doorway x -28..-26 |
| `DryStoreShelving` (solid) | Wire shelving with sacks of flour, tins and jars | 0.5 x 1.8 x 1.6 | Back passage, west wall, (-31.7, 0.9, -24.0) |
| `EmptyCrates` (solid) | A stack of empty vegetable crates | 0.6 x 0.6 x 0.5 | Back passage by the freezer's wall, (-26.0, 0.3, -25.45) |
| `KitchenSign` | "STAFF ONLY / Kitchen" plate (translated text, WorldSign) | board | Café side of the café-kitchen wall, (-28.6, 2.2, -13.85) |

### Walk-in freezer

| Node / kind | What it should be | Size | Position rule |
|---|---|---|---|
| `FreezerDoor` (solid) | A heavy insulated cold-room door: white steel, a big lever latch, a heater strip; swung open on its east hinge into the kitchen | 0.14 x 2.1 x 1.6 | (-23.0, 1.05, -21.2): hinge at (-23, -22), the leaf along x -23 |
| `FreezerStripCurtain` (to add with the art) | A hanging PVC strip curtain in the doorway | 2.0 x 2.1, strips 0.3 wide | The doorway x -25..-23 on z -22.05; see-through, no collision |
| `FreezerShelvingEast`, `FreezerShelvingWest` (solid) | Steel cold-room shelving with frosted boxes and bags | 0.45 x 1.8 x 1.5 and 0.45 x 1.8 x 1.2 | East wall (-22.4, 0.9, -23.35); west wall behind the hatch (-24.6, 0.9, -25.25) |
| `FreezerFrostNorth`, `FreezerFrostFloor` | Frost: rime on the back wall and the ceiling's edge, a frosted patch of floor | 2.8 x 0.5 x 0.04; 0.6 x 0.02 x 1.6 | The back (north) wall at y 3.2; the floor by the west wall |
| `FreezerLamp` + `FreezerLight` | A caged bulkhead lamp; cold blue light (an OmniLight, colour (0.62, 0.8, 1.0)) | 0.4 x 0.06 x 0.4 | Ceiling, (-23.5, 3.42, -23.2) |
| `FreezerHatch` (interactable `freezer_hatch`) | A steel floor hatch, chequer plate, a recessed ring pull; its leaf swings up 105 degrees on its east hinge, clear of the back wall (code animates the leaf) | 1.4 x 0.12 x 1.4 | In the floor, centre (-23.5, -0.06, -25.2); the hole x -24.2..-22.8, z -25.9..-24.5 |
| `freezer_box` (HSCafeCrate, movable, x5) | Frosted cardboard boxes of frozen peas, a cartoon pea on the side | 0.6 x 0.4 x 0.5 | Stacked on the hatch: four on the leaf, one across the top (`HATCH_BOXES`); then wherever the crew puts them |
| `FreezerSign` | "WALK-IN FREEZER / Shut the door!" plate (translated) | board | Kitchen side of the freezer's wall, (-22.5, 2.3, -21.85) |
| `FreezerHatchLadder` | A steel ladder down the hatch (rungs are code boxes today) | 1.2 wide, B1 to 0.7 | Against the north wall under the hatch, x -24.1..-22.9 |

### The old wine cellar

| Node / kind | What it should be | Size | Position rule |
|---|---|---|---|
| `WineRackWest1`, `WineRackWest2`, `WineRackEast` (solid) | Old timber wine racks: diamond bins, dusty bottles, gaps | 0.4 x 2.0 x 2.0 (east 2.6 long) | West wall (x -29.75, z -23.4 and -20.8); east wall (-22.25, -21.5) |
| `wine_rack` (HSCafeCrate, movable) | A free-standing wine rack with bottles in it that hides the boarded doorway | 1.5 x 1.6 x 0.45 (its physics box is capped at 1.6) | In front of the boards, (-28.0, B1 + 0.8, -25.55) |
| `barrel` (HSCafeCrate, movable, x2) | Hooped oak wine barrels | 0.6 x 0.9 x 0.6 | Either side of the rack, (-29.45, -25.4) and (-26.5, -25.35) |
| `CellarBarrel1..3` (solid) | A stack of barrels: two on the floor, one on top | 0.7 x 0.9 x 0.7; top 0.7 | South wall, x -28.6..-27.8, z -19.45 |
| `CellarBarrelToppled` (solid) | A barrel on its side, a dried stain | 0.9 x 0.6 x 0.6 | (-25.6, B1 + 0.3, -20.4) |
| `CellarCrate` (solid) | A stencilled wooden wine crate | 0.6 cube | (-24.0, B1 + 0.3, -19.5) |
| `BrokenBottles` | Broken green bottles and a dried puddle | 0.6 x 0.04 x 0.4 | Floor, (-26.6, B1, -21.6) |
| `DeadBulb`, `DeadBulbCord` | One bare dead bulb on a cord, a cobweb on it | bulb 0.1; cord 0.4 | From the ceiling at (-26.0, B1 + 3.05, -22.5) |
| `CellarCobweb0..2` | Cobwebs in the corners (see-through) | 0.7 x 0.6 | Corners, y B1 + 3.0 |
| `CellarBoards` (interactable `cellar_boards`) | Old planks nailed across a doorway in the brick, no casing: at a glance it reads as wall behind a rack | 2.0 x 3.5 x 0.24 | The CEL-MIN doorway, centre (-28, B1 + 1.75, -26) |
| `LooseBoards` | The planks pulled off, lying on the floor, bent nails | 3 planks 1.9 x 0.04 x 0.22 | In front of the doorway, cellar side (shown once open) |
| `Cobweb` (a tell) | A cobweb across the top of the boarded gap, swaying in the draught (code sways it) | 0.8 x 0.5 | The top of the boards, cellar face |
| `CoalDustTrail`, `ScrapeMarks1..2` (tells) | Coal dust blown out under the rack; pale scrape arcs where the rack was dragged before | 1.1 x 2.0; strips 1.6 x 0.04 | Floor in front of the boards, (-28.0, -24.9); z -24.55 and -24.25 |
| `CellarGloom`, `CellarHatchSpill` | Light: a very dim warm fill, and the freezer's cold light falling through the hatch | lights | (-26.5, B1 + 2.6, -22.5); under the hatch |

### The mineshaft (#863, second pass #870, third pass #872)

**Done 2026-12-07, in the game's own style, from `tools/blender/build_hs_mineshaft.py`** (`D:/blender/blender.exe -b --python ... -- [--preview=PREFIX] [--only=a,b]`): `assets/models/high_street/hs_mineshaft.glb` (83 kinds, 37,948 triangles), its sheet `hs_mineshaft_paint.png` (+ `_orm`), source `art/high_street/hs_mineshaft.blend`. Laid by `HSMineshaft` (`scripts/levels/high_street/hs_mineshaft.gd`); it replaces the workings' and the tunnel's rows in the table below (`mine_post`, `mine_cap`, `tunnel_*`, `mine_lamp`, the cart, the rubble), which are no longer placed, and since #870 the chamber's `bank_footing`.

| Kinds | What |
|---|---|
| `ms_wall_a..f`, `ms_wall_cut_a/b` | Rock for a deep lining (2 m x 2.7 m, up to 0.5 m proud): separate faceted boulders in front of a dark back (one tone a boulder, no sliver faces), a ledge, fallen pieces. `_cut_*`: the seam worked back (an undercut on a sprag, cut coal heaped under it) |
| `ms_seam`, `ms_seam_thin` | The coal seam (#872), its own strip 2 m long standing proud of all the rock at 0.76-1.36 m: blue-black coal with a metal-like sheen in broad facets, a thin pale parting above and below. Sheared by `HSMineshaft` to dip with the two inclines |
| `ms_wall_bulge_a..c`, `ms_wall_bulge_cut` | The chamber under the vault's deep rock (2.05 m high, 0.55 m proud), between its props |
| `ms_wall_thin_a..d`, `ms_wall_low_a..c`, `ms_wall_top_a..c`, `ms_wall_top_thin`, `_b` | Thin walls (0.13 m) as coursed, bedded blocks; the squeeze's low walls; the tops of a tall wall |
| `ms_roof_a..e`, `ms_roof_seat`, `_b`, `ms_roof_sag`, `ms_roof_slab_a/b`, `ms_roof_lagging`, `ms_roof_lip` | Roof blocks hanging up to 0.85 m, each a different depth; flat-bedded bays that sit on a set's cap; a bay come down onto its lagging boards; loose slabs; boards from cap to cap between two sets; a ledge of old roof left along a wall, for a prop to carry |
| `ms_skirt_a/b`, `ms_skirt_thin_a/b` | Rubble along a wall's foot (0.5 m out; 0.3 m for a thin wall) |
| `ms_concrete_wall`, `_b`, `_brick`, `ms_footing`, `ms_crushed_set` | The bank's foundation: shuttered concrete in three lifts (board marks, day joints, tie holes weeping rust, a damp tide, a bar end), a brick and timber length; the footing in the drift (2.05 x 3.4 x 2.0: twelve board courses, fins, bar ends, the grid mark `A8A` stencilled on two faces (the same mirrored), a red level line); an old set crushed against it (a snapped post, the cap's split end, splinters; 0.8 x 2.08 x 0.3) |
| `ms_frame_a`, `ms_frame_b`, `ms_frame_low`, `ms_frame_low_broken`, `ms_post`, `ms_stub_cap`, `ms_lagging`, `ms_crib_tall`, `ms_crib_low`, `ms_chock_pile`, `ms_pole`, `ms_lamp_arm` | The timbering: braced sets whose cap is wedged under the roof at 2.94 m (posts on foot blocks, lids, braces to a bolster) and square sets, the squeeze's low sets (one snapped), props, the stubs the bank's builders sawed off, lagging boards, crib packs wedged at the head; a pile of spare chocks, a plain pole and a lantern arm for it (lamp standards and barrier posts, which hold no roof) |
| `ms_track`, `_1m`, `_curve`, `_buckled`, `ms_buffer`, `ms_rope`, `ms_incline_floor`, `ms_trestle_deck`, `ms_trestle_bent`, `_short`, `ms_handrail`, `_slope` | Narrow-gauge rail on sleepers, a buffer stop, the incline's haulage rope and road, the trestle and its guard |
| `ms_shaft_collar`, `ms_tub`, `ms_tub_tipped`, `ms_coal_pile`, `ms_roof_fall`, `ms_cavein`, `ms_tools`, `ms_tally_board`, `ms_canary_cage`, `ms_lantern`, `ms_safety_lamp`, `ms_puddle` | The winding shaft's timber collar (a patch of cold daylight up it), coal tubs, heaps, the roof fall and the cave-in, a pick and shovel, the tally board, the canary's cage, lanterns, a blue-flamed safety lamp, puddles |

**Still wanted (placeholders or nothing today):**

| What | Today | Needed |
|---|---|---|
| The mine's air | silence | A low draught loop that swells at the winding shaft; slow drips with a long tail; timber creaking now and then, more in the squeeze |
| Footsteps in the mine | the bank's | Grit and coal underfoot; hollow boards on the trestle; a splash in a puddle |
| The lanterns | silent | A soft hiss, a flutter on the ones that flicker |
| The squeeze | silent | Cloth scraping rock, a pebble or two falling as someone crawls through |
| The roof fall and the cave-in | static | A dust trickle (particles) from the broken set now and then |
| The winding shaft | a flat patch of cold light | A shaft of dusty daylight (a light cone with motes) and the hoist's chain swaying |
| The footing's grid mark | block letters built from the kit's swatches (`A8A`, which reads the same mirrored) | A painted stencil decal with worn edges, and a decal set for other builders' marks |
| The seam's glint | the coal swatch's own sheen (metallic 0.7, roughness 0.4) under two low lights | A sparkle that moves with the lantern (a small specular flake texture or shader) |

### The forgotten coal workings and the old tunnel

| Node / kind | What it should be | Size | Position rule |
|---|---|---|---|
| `MinePost`, `MineCapBeam` (posts solid) | Timber sets: two props and a cap beam (lintel), split and sagging | posts 0.22 x 3.2; cap 6.8 long | The chamber at z -27.5 and -32.5, posts against the west (x -28.75) and east (x -22.25) walls |
| `TunnelPost`, `TunnelCapBeam` (posts solid) | Low timber sets in the crawl | posts 0.18 x 1.3; cap across 3.7 | Along the tunnel at x -26, -22.5, -19 (#830: the crawl ends at x -18, the incline's head); posts on z -37.75 and -34.25 |
| `MineRailWest`, `MineRailEast`, `MineSleeper` | A short run of rusted narrow-gauge rail on rotten sleepers | rails 6.6 m; gauge 0.7 | Down the chamber on x -25, z -33.8..-27.2 |
| `CoalCart`, `CoalCartLoad` (cart solid) | A rusted coal tub on the rails, half full of coal | 0.9 x 0.8 x 1.3 | On the rails, (-25.0, B1 + 0.55, -29.6) |
| `GalleryRubble1..3` (1 and 2 solid), `GalleryBrokenTimber`, `GalleryPostLeft/Right`, `GalleryLintel` | The collapsed side gallery: a timber-framed mouth, a broken prop askew, a rubble pile choking its far end | rubble up to 1.2 x 1.4 x 2.0 | The side gallery x -32..-29, z -31..-29 (a dead end) |
| `CoalHeapNE`, `CoalHeapSW` (solid) | Coal heaps | 1.2 x 0.5 x 1.2 | Chamber corners (-22.9, -26.9) and (-28.3, -33.3) |
| `Pickaxe`, `MinerHelmet` | A pick leaning on the wall and an old miner's helmet with its lamp | pick 1.0 tall; helmet 0.3 | By the cart, (-23.9, -30.5) and (-23.6, -31.4) |
| `TunnelLumpN1`, `TunnelLumpN3`, `TunnelLumpS1` (solid) | Rock bulges that make the tunnel's width uneven | up to 2.0 x 1.2 x 0.7 | Against the tunnel's wall faces (not into them) at (-21.3, -37.5), (-26.45, -37.55), (-19.9, -34.45), clear of the timber posts, never more than 0.7 m in (the crawl line z -36 keeps 2.6 m) |
| `TunnelCoalSpill` | Spilt coal on the tunnel's floor | 2.0 x 0.02 x 0.9 | (-21.0, -35.2) |
| `MineLamp1..7` (+ `Cage`) | Old caged miners' lamps on the timbers, dim warm light; 2, 4 and 7 flicker (code) | cage 0.16 x 0.24 | 1-2 the workings' walls at y B1 + 2.4; 3 the tunnel at y B1 + 1.05; 4 the landing gallery (-9, B2 + 2.4, -37.55); 5 the drift (2.4, B3 + 2.4, -37.55); 6-7 the chamber under the vault (-6, B3 + 2.2, -26.45), (-14.55, B3 + 2.2, -28). Each 0.3 m off its wall's face, so the kit's `mine_lamp` (its bracket 0.32 deep) meets the wall; drawn from the kit since the #830 merge, turned to its own storey's wall |
| `MineNoticeBoard`, `MineNotice` | A boarded, weathered notice: "KEEP OUT / WORKINGS CLOSED 1931 / BY ORDER" (translated text, WorldSign) | 1.3 x 0.75 | Hung from the first cap beam facing the boards, (-25.5, B1 + 2.7, -27.36) |
| `MineDust` | Drifting coal-dust motes (CPU particles today) | box 6.4 x 2.8 x 7.2 | The chamber |
| Mine walls | Rough rock with coal seams (the shell's walls stay bare greybox there: `HSWalls.ROUGH`) | per wall | MIN's, TUN's, INC's, DRF's and UVL's faces |

### The mine under the vault (#830)

**In the kit since #833; drawn by `hs_mine_breach_art.gd` (HSMineBreachArt) after the merge:** `crate_platform`, `bank_pier`, `bank_footing`, `mine_track`, `coal_trail` and `coal_heap` fitted onto their stand-ins' boxes (bodies and colliders kept); `drill_target`, `rope_ladder` and the crates' `breach_rubble` as meshes of their own that show and hide with the hole; `mine_lamp` on every lamp, turned to its own storey's wall. **Since #856 (round 9, `hs_public_props_6.glb`):** the chamber's roof is `vault_soffit` bays (three looks) cut round the hole and the pier, with `vault_girder` x4 and a `vault_corbel` along the wall; the hole has `breach_shaft` and `breach_rim_top` (1.6 m); the hoist's panels are `hoist_panel` and its yard post `hoist_post`; `CratePlatformStep` is `crate_step`; the floor's rubble is the kit's `breach_rubble`. **Still greybox:** the B2 and B3 rooms' timbering (posts and caps) as the workings have.

An old coal mine, forgotten when the bank was built on top of it: its galleries keep their own lines, the bank's concrete foundations cut across them, and the chamber at the end is an old working right under the vault, the vault's underside in its roof. Built in code by `scripts/levels/high_street/hs_mine_breach.gd` (`INCLINES`, `PIECES`, `_underside`, `_plug`, `_platform`, `_ladder`, `_hoist`) and `hs_vault_floor.gd` (the drill job). Node names follow the art kit's kinds (`hs_cellar_mine.glb`). Rooms: the landing gallery `INC` (B2) x -19..-2, z -38..-34; the drift `DRF` (B3) x -9..3, z -38..-34 plus x -1..3, z -34..-28; the chamber `UVL` (B3) x -15..-1, z -32..-26. B3 = -11.1, B2 = -7.4. **Walk lines to keep clear:** z -36 down both inclines (x -18..0); the drift's turn (x -1..0.8, z -35..-30) west of the footing; the chamber from its door (-1, -30) to the crate step (-9.2, -29); the platform's top and the hole over it.

| Node / kind | What it should be | Size (x, y, z m) | Pivot and position |
|---|---|---|---|
| `MineInclineUpper`, `MineInclineLower` (solid, the stairs' ramp and collider) | Old mine inclines: a rough rock floor sloping down, timber sleepers across it every metre, a worn rope or chain hand-line on one wall | 8 long x 3.6 wide, 3.7 m drop each | Built as `Level._add_stairs`: upper from (-18, B1, -36) down to (-10, B2, -36); lower from (-8, B2, -36) to (0, B3, -36). A kit piece pivots at the high end's floor centre, sloping toward +x |
| `vault_underside` (`VaultUnderside`, solid) | The vault's underside: board-marked concrete, a rusted rebar grid showing where it spalled, damp stains; reads as the bank's, not the mine's | the chamber's full rect less the hole, 0.8 thick (y -8.4..-7.6) | Pivot at its top face's centre (y -7.6); split round the hole into four slabs today |
| `drill_target` (`DrillTarget` x2 under `VaultFloor/Mesh`) | A sprayed red X on the underside, someone's chalk measurements, a couple of test holes | 1.1 x 0.02 x 0.14 per bar | On the plug's underside at (-11, -8.415, -29), the bars at +-45 degrees; hidden once through |
| `VaultFloor` (interactable `vault_floor`, the plug) | The vault's floor patch over the mark: concrete from below, the vault's tiles from above | 1.6 x 1.0 x 1.6 | Centre (-11, -7.9, -29), fills the hole x -11.8..-10.2, z -29.8..-28.2; collision off and hidden once through |
| `breach_rim` (`BreachRim` x4, shown through) | The broken edge of the hole on the vault's floor: cracked tiles, bent rebar, dust | the four sides: 2.0 x 0.08 x 0.3 and 0.3 x 0.08 x 1.6 | On the vault's floor (y -7.36 centre) round the hole; pivot at floor level |
| `breach_rubble` (`BreachRubble` x3, shown through) | Concrete chunks and dust that fell through | up to 0.6 x 0.24 x 0.5 | Two on the platform's top, one on the chamber's floor west of it ((-12.8, B3 + 0.1, -29)); pivot at the base |
| `crate_platform` (`CratePlatform`, `CratePlatformStep`, solid) | Old pit-prop crates and a pallet stacked into a working platform; the step a single crate | platform 2.4 x 0.7 x 2.4; step 0.8 x 0.3 x 1.0 | Platform centre (-11, B3 + 0.35, -29); step (-9.2, B3 + 0.15, -29) on its east side; pivot at the base |
| `rope_ladder` (`RopeLadder`: the climb volume plus rung and rope boxes, shown through) | A rope ladder with wooden rungs hanging from the hole's north rim to the crates | 0.6 wide, from B3 + 0.7 to the vault's floor | Along z -29.69 at x -11; the climb volume x -11.6..-10.4, z -29.75..-28.95, its exit north (-z). Pivot at the top (hooked over the rim) |
| `bank_footing` (`BankFooting`, solid) | The bank's concrete footing under the gate hall's wall, poured straight through the old drift: shuttering marks, a date stamped in it | 2.05 x 3.4 x 2.0 | Centre (1.825, B3 + 1.7, -31.5), against the drift's east wall; squeeze round its west side. Pivot at the base centre |
| `bank_pier` (`BankPier`, solid: needs a collider) | A concrete pier of the bank's, set down across the old rail | 1.1 x 2.7 x 2.0 (the kit's proportions, long across the rail) | Centre (-4, B3 + 1.35, -27.5); pivot at the base centre |
| `mine_track` (`ChamberRailA/B`) | The old rail along the chamber (the pier stands on it): the workings' track | 0.06 x 0.06 section, gauge 0.7; the track 1.0 wide | z -27.6 and -26.9; x -14.6..-4.6 and -3.4..-1.4 (cut either side of the pier) |
| `coal_trail` (`CoalTrail` x2) | Coal dust trodden along the drift | 2.6 x 0.01 x 1.2 and 0.9 x 0.01 x 5.3 | (1.4, B3, -36) off the lower incline's foot; (0, B3, -31.15) down the drift's turn, west of the footing |
| `CoalHeapChamber` (solid) | A heap where the old working stopped | 1.4 x 0.5 x 1.4 | (-14, B3 + 0.25, -31) |
| `CoalHoist`, `CoalHoistPanel` x2 (interactable `coal_hoist_0/1`) | The old coal shaft's hoist: a hand-cranked tub on a chain in a timber-lined shaft, a lever box at each end (G and B1) | shaft 0.7 x 0.7; panel 0.1 x 0.5 x 0.6 | Shaft centre (-23, -29.5) from the workings up to the bin yard (railed round in the yard); panels at (-22.25, B1 + 1.1, -30.5) on the bank's wall in the workings and in the yard on a post (`CoalHoistPost`, 0.12 x 0.86 x 0.12, pivot at its foot) at (-24.3, 1.1, -29.5); bags come out at (-23, stop + 0.25, -28.5) |

### Bin yard

| Node / kind | What it should be | Size | Position rule |
|---|---|---|---|
| `BinYardFence` (solid) | A brick or close-boarded wall to the café's side passage | 0.12 x 2.4 x 8 | x -32, z -34..-26 |
| `WheelieBin1..3` (solid) | Wheelie bins, two green and one grey | 0.7 x 1.1 x 0.75 | Against the bank's wall, x -22.6, z -32.6 / -31.7 / -30.8 |
| `GreaseDrum` (solid) | A used-cooking-oil drum | 0.6 x 0.9 x 0.6 | (-23.0, 0.45, -27.9) |
| `BinYardCrates` (solid) | Stacked empty crates and flattened boxes | 0.8 x 1.0 x 0.8 | (-31.3, 0.5, -27.0) |

| Sound | Today | Needed |
|---|---|---|
| The freezer's hatch heaved open (`freezer_hatch_opened`) | the shared `gate_force` | A heavy hatch on a cold hinge, a thump as it lands open |
| The cellar's boards pulled off (`cellar_boards_pulled`) | the shared `door_force` | Planks squealing off old nails, a clatter on the floor |
| The mine | silence | A low draught loop, a drip, the flickering lamps' buzz |
| The drill up through the vault's floor (#830) | the shared drill loop and `wall_drilled` | A muffled grind heard from the vault above; concrete giving way and a rattle of rubble on the crates |
| The coal hoist (`lift_sent`, `lift_arrived`) | the dumbwaiter's | A chain clanking over an old wheel, a tub bumping in a timber shaft, a hand bell at the top |

## Deposit hall: art needed (#836, 2026-12-06; greybox placeholders today)

**Since #856 (round 9, `hs_public_props_6.glb`, drawn by `HSDepositArt`):** the pillars, the queue rails, the booths (partitions, header, curtains, tables with their lamps, chairs, the deposit box on booth 2's table), the folding grille, the guard's lectern, both benches and every wall and island of deposit boxes are the kit's (`HSDepositArt.covers()` lists the plan rows no longer drawn as boxes; every collider is as before), and the three rooms have a plaster ceiling. **Still greybox:** the rugs, `IslandTop`, `GuardPointInlay`, `BoothCurtainRod`, the lettered signs (WorldSigns) and `FilingCabinet` (#731).

The deposit hall on B1 was rebuilt for size and zoning (#836): the hall `DEP` is 24 x 12 m (x -12..12, z -18..-6), the strongroom `SDR` beside it 10 x 12 m (x -22..-12) behind an open barred grille at the end of the hall's aisle. Everything is placed by `scripts/levels/high_street/hs_deposit_hall.gd` (`plan()`): the pieces below are named greybox boxes built in code (node names under `DepositHall`; colliders under `DepositHallSolids` keep the names). Plan space: unmirrored metres, `x` across, `z` north is negative, B1's floor at y -3.7; odd layout seeds mirror x. A model must fit the box it replaces (same footprint and height; a **solid** piece keeps its box as the collider and the navmesh's obstacle) and keep off the walk lines: the aisle z -11.75..-9.25 from the stair's door (x 12) to the grille (x -12), the way from the aisle's west end north to the staff door (x -10.4..-9.6), the queue lane between the rails, the guard's round point in the strongroom (-15, -10). The art bar's kinds already used here (lounge set, armchair, floor lamp, bust, tall palm, umbrella stand, coat stand, display plinth, water cooler, pictures, sconces, notice board, the clerk's desk) need nothing.

| Node / kind | What it should be | Size (x, y, z) | Position rule |
|---|---|---|---|
| `BankWest`, `BankNorth`, `BankSouth`, `BankEastN`, `BankEastS` (solid) with `BoxDoor`, `BoxKeyhole` | Walls of safe-deposit boxes: a steel carcass, brass doors in rows (two big rows at the bottom, then smaller), two keyholes and a number plate each, a plinth and a cornice. One module a metre wide, tiled | depth 0.45, height 2.1, length per wall (11.6, 9.0, 9.0, 4.4, 1.8) | Backs 5 cm off the strongroom's walls, every wall, clear of the grille's opening by 0.4 m |
| `IslandWest`, `IslandEast` (solid), `IslandTop` | A double-sided island of deposit boxes, waist height, a walnut top to set a box down on | 1.0 x 1.45 x 4.1 | Centre (-17.5, -12), its long side along z |
| `DayGrille` (solid), `DayGrilleBar`, `DayGrilleRail` | A folding (concertina) barred gate, folded open in each jamb's reveal; the same family as the checkpoint's day gate (#768) | 0.2 x 2.3 x 0.3 a side | In the strongroom doorway's reveal (x -12), z -11.98..-11.68 and -9.32..-9.02; leaves 2.36 m open |
| `GuardLectern` (solid), `GuardLecternTop`, `GuardPointInlay` | A guard's standing lectern with a sign-in book, and a brass floor plate where he stands | 0.44 x 1.14 x 0.54; plate 0.8 x 0.8 | On the hall's west wall north of the grille, centre (-11.45, -13.6); the plate at (-10.9, -13.6) |
| `Pillar0..4` (solid), `...Base`, `...Capital` | Marble pillars, floor to ceiling, with a moulded base and capital in the hall's cream and brass | 0.6 square shaft, 0.8 square base and capital, 3.5 tall | (-6, -13.2), (0, -13.2), (5, -13.2), (0, -7.9), (5, -7.9): either side of the aisle |
| `BoothPartition` (solid), `BoothHeader` | Viewing-booth partitions: walnut panelling, open above 2.3 m, a header with the booth's number | 0.08 x 2.3 x 2.2; header 7.1 x 0.25 x 0.1 | South wall, x -11.85..-4.8, partitions at x -9.5, -7.15, -4.84 |
| `BoothCurtain` (solid), `BoothCurtainRod` | A heavy velvet curtain drawn to one side on a brass rod | 0.7 x 1.95 x 0.05 | Each booth's front (z -8.29), against its west side |
| `BoothTable` (solid), `BoothTableTop`, `BoothTableBody`, `BoothLamp`, `BoothLampShade`, `BoothDepositBox` | A small writing table with a green-shaded brass lamp; in booth 2 a deposit box out on it | 1.1 x 0.75 x 0.55 | Against each booth's back wall, centred |
| `BoothChair` (solid), `...Seat`, `...Legs`, `...Back` | An upright leather-seated chair | 0.45 x 1.0 x 0.45 | At the table, its back to the booth's opening |
| `QueueRail` (solid), `QueuePost`, `QueuePostFoot`, `QueueRope` | Brass queue posts with a red rope | posts 0.07 x 0.96, feet 0.3 round; run 2.1 m | Two lines (x 6.8 and 9.2), z -14.65..-12.55, in front of the clerk's desk |
| `BenchEast`, `BenchSouth` (solid), `...Seat`, `...Plinth`, `...Back` | Wall benches: walnut frame, buttoned leather seat, a panelled back | 3.0 x 0.97 x 0.55 | East wall z -16.6..-13.6; south wall x -3.9..-0.9 |
| `FilingCabinet` (solid; a stand-in until #731's model lands) | A four-drawer filing cabinet | 0.5 x 1.3 x 0.6 | Behind the desk's west end, its back to the north wall, x 5.85 |
| `RugAisle`, `RugQueue`, `RugWaiting`, `RugSeating`, `RugBooth1..3` (each with a `...Border`) | Rugs: a long red runner with a gold border down the aisle; green under the queue and the wall seating; blue under the lounge sets; small red ones in the booths | 1 cm thick; as their plan rects | Flat on the floor (+2 cm), never under a door's swing |
| Signs (`SafeDepositBoard`, `ViewingRoomsBoard`, `EnquiriesBoard`, `StrongroomBoard`, `Plate_DEP`, `BoothNumber`) | Painted or brass lettering boards (translated text, WorldSign today) | per text | Flat on their walls: over the grille, over the booths, over the east bench, over the north boxes, on the north wall, on the booths' header |

## High Street layout pass 2: the hall's new pieces and the doors' panels (#847, 2026-12-06; greybox placeholders today)

**Since #856 (round 9, `hs_public_props_6.glb`):** all four rows below are drawn by the kit: `HallStairBase` (`stair_base_side`, `_back`, `_top`, merged by `HSHallArt`), `HallColumn` (`hall_column`), `DoorTransom` (`door_transom`; `door_transom_steel` on the dock and side doors) and the security room's light-well face (the staff corridor's sheet and a `blind_window`). The mezzanine's balcony edge also has a fascia and coping (`mezz_fascia` and its two companions). Nothing here is greybox any more.

Layout pass 2 moved the tellers' counter to z -14 and turned the grand stair to run along the hall's west side (`HSLinks.STAIRS` "GrandStair": its foot at (-8, 0, -8), its top at (-19, 3.7, -8)). Three new kinds of piece are plain boxes built in code; the doors themselves wear the art bar's existing `staff_door` and `day_gate` kinds (`HSVaultArt.DOORS`), so they need nothing new. Plan space: unmirrored metres, north is -z; odd seeds mirror x.

| Node | What it should be | Size (x, y, z) | Position rule |
|---|---|---|---|
| `HallStairBase` (collider `StairBaseSolid`, under `_nav`) | The closed underside of the grand stair: panelled stone (the hall's cream, a brass-capped plinth, a small service door optional), a wedge that rises with the flight | 3.0 wide, from 0 at the foot to about 3.45 at the top, 11 long | Under the flight, 0.1 m below the model's underside everywhere (`HSHall.base_points()`); nothing may poke through the treads |
| `HallColumn` x6 (collider `HallColumnSolid`) | Square stone columns with a moulded base and capital, carrying the mezzanine's walks | 0.5 x 3.5 x 0.5 | `HSHall.COLUMNS`: (-16.25, -3.75), (-10.5, -3.75), (0.5, -3.75), (6.25, -3.75), (6.25, -9), (6.25, -14.25) |
| `DoorTransom` x7 | A fixed panel over a staff door's leaves: the casing's wood or the wall's paint, a small vent grille optional | the doorway's width (1.6 m at the security room) x 0.31 x 0.2 | In the wall's thickness, from 2.42 to 2.73 m, under HSWalls' doorway head (`HSDoors.transoms()`) |
| (no node: the light-well's side of the security room's wall) | The wall `HSShell.WALLED_VOIDS` adds between the security room and the light-well shows its plain greybox face to the gallery | 4 m x 3.5 m | HSWalls paints room faces only; the void's face needs the corridor's sheet |

## High Street idle rooms, furnished by hand (#855, 2026-12-07; existing kit pieces)

`HSRoomLayouts` furnishes ten rooms from kinds already in `hs_dressing_kit.glb` and the public props kits; nothing new was modelled. What the pass had to work round:

| What | Where (stand-in) | Needed |
|---|---|---|
| A boiler that fits the boiler room under the yard (B1: 3.2 m to the ceiling, the overheads hang to 2.7 m) | the kit's `boiler` (3.55 m tall) placed at 0.73 scale, 2.6 m | A boiler about 1.8 x 2.5 x 1.8 m (a cast-iron sectional boiler with its flue and gauges), the same name, or `boiler_low` |
| The staff rota as a clipboard on the café table | a paper-coloured box 0.45 x 0.1 x 0.35 (`StaffRota`, `HSRouteProps.STAFF_ROTA_SIZE`) | A clipboard with a rota sheet, at that size |
| The meeting room's board table | two `meeting_table`s end to end (each a table with four chairs) | One 3.2 m board table with eight chairs, if the seam shows |
