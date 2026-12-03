# Talk to anyone: offline AI conversation with bank NPCs

> Design spec, 2026-12-01. Owner requests (three, same session): free-form conversation with every human NPC in the bank, reacting to witnessed actions; host-resolved and identical for everyone; then: everything local and free (whisper.cpp on the speaker's PC, one llama.cpp + Qwen3-4B on the host, Kokoro voices on each client), shipped inside the Windows build with no account, no Python, no first-run download. First test: the concierge, teller, janitor and a customer around the Founder's Statue.
>
> Reverses #340's "loudness only, never content" for NPCs that are spoken *to* (owner's call in these requests). Guards' shout-hearing (#340) is unchanged.

## 1. Why

Players said the game felt stale and repetitive. Scripted chat (`npc_talk.gd`, hold E) gives the same lines every heist. The fun we want is the friendslop moment: you invent a ridiculous excuse the designer never wrote ("I'm from the statue polishing union"), one NPC goes along with it, another misreads it, and a third notices your friend told a different story a minute ago. Every claim is also evidence, which fits pillar 1 (trust no one) and pillar 3 (readable systems, emergent stories).

## 2. Goals, non-goals, anti-goals

**Goals**
- Any human NPC can take free-form input, typed or spoken, either directly ("to you") or as a call-out to a nearby group.
- Each NPC knows only what it could see or hear. It keeps firsthand sightings, player claims (and who made them), and hearsay from other NPCs apart.
- The host decides; every peer sees the same line and the same action.
- Zero paid services, no keys, no network beyond the game's own connection. Runs offline.
- Roles are data: a new role (manager, guard) is a table entry, not new code.

**Non-goals (this spec)**
- Guards in chase or alarm states taking orders by voice. Talking happens in calm moments: casing, hostages, negotiation.
- Translation and non-English speech. `base.en` and the English Kokoro voices come first.
- The Grand Bank. The first encounter is the small bank lobby (the statue lives there). Roles carry over later.

**Anti-goals (failure even if it "works")**
- The model controls gameplay directly. It only picks from a validated menu; Godot executes.
- A clap, scream or reply sets off a chain of model calls.
- Players wait in silence. Every input is acknowledged at once (a glance or a canned "Hm?"), even if the real reply takes seconds.
- Different players see different outcomes.
- The frame rate drops noticeably while NPCs think or speak.
- Real-world criminal procedure leaks into NPC lines (caper tone; the system prompt forbids it).

## 3. What exists and is reused (inspected 2026-12-01)

| Need | Existing system | Where |
|---|---|---|
| "Could this NPC see P?" | `Civilian.can_see_point`, `Guard.sees`, `can_spot` (deterministic on every peer) | civilian.gd, guard.gd |
| "Could this NPC hear P?" | the checks inside `heist.make_noise` (`Storey.hears` + wall ray) | heist.gd, storey.gd |
| Event feed | `heist.heist_event(kind, data)` bus; statue `report_bump`/crash | heist.gd, founder_statue.gd |
| Speech bubbles and captions | `NpcTalk.say` → `_show` RPC → `I18n.show`, Label3D bubble, `captions.add_line` within 14 m | npc_talk.gd |
| Facing the speaker | `start_chat(face, secs)` on Civilian and Guard, synced `look_yaw` | civilian.gd, guard.gd |
| Poses | `NpcBody.set_pose`: talk, yes, no, shocked, arms_folded, phone, interact, work… | npc_body.gd |
| Client → host requests | `@rpc("any_peer") request_*` + `_sender()`; validation via `can_act`, token buckets (K15) | heist.gd, docs/qa/rpc-audit.md |
| NPC simulation | host-only, `NetUtil.add_sync` | net_util.gd |
| Voice PCM on the host | VoiceChat `_measure_shout` (#340). Not used for STT: STT runs on the speaker's own PC (owner's request), so audio never needs to cross the network | voice.gd |
| Two-peer headless runs | `session_check.sh` E pattern: host dev flag + client `--scenario` | tools/session_check.sh |
| Statue + everyone in the hall | `--one-more-thing` | network.gd, dev_statue_run.gd |

Missing today: concierge and janitor NPCs, a text box, a head-turn API (the whole body rotates), any external process or HTTP use.

## 4. Approaches considered

| | Approach | Trade-off | Verdict |
|---|---|---|---|
| A | Cloud LLM on the host (Claude API) | Best reasoning; costs money, needs a key and a server for release | Rejected by the owner (zero paid APIs) |
| B | **Local stack, as requested:** whisper.cpp on the speaker, one llama-server (Qwen3-4B Q4_K_M) on the host, Kokoro via best-tts-godot on each listener | Free, offline, private; ~2.9 GB bigger download; slower and weaker reasoning on low-end hosts | **Chosen** (owner's spec) |
| C | Local LLM on every client, each decides | No host bottleneck; breaks "same result for everyone" | Rejected |

TTS integration: the project is Godot 4.7 on **Forward+**, which best-tts-godot supports (Forward+/Mobile, pure GDScript + compute shaders, no native binary, Apache-2.0). godot-kokoro (GDExtension, Sherpa-ONNX) is the fallback only for Compatibility or older Godot, so it isn't needed. Risk: best-tts-godot is two commits old with no releases; we pin commit `47dee58` and keep TTS optional.

## 5. Architecture

```
Speaker's PC                     Host                                   Every client near the NPC
hold T (voice) / T (type)        TalkDirector                           NpcVoice
 └ whisper-cli (local) ──text──▶  ├ listeners = who can hear            ├ subtitle at once
                                  ├ NPC minds: memory, goal, role       ├ glance/pose at once
                                  ├ one batched request ──▶ llama-server│ Kokoro synth (local GPU)
                                  ├ validate actions + lines            └ play from the NPC, unless superseded
                                  └ broadcast {utt, npc, voice, text, action} ─────────▶
```

New scripts, each one job (all under `scripts/talk/`, hooked into heist/level with a few lines):

| Script | Runs on | Job |
|---|---|---|
| `npc_roles.gd` | all | Data table: role → goal, personality, allowed actions, voice, salience keywords. Concierge, teller, janitor, customer, manager, guard. |
| `npc_mind.gd` | host | Per NPC: role, current goal, mood, suspicion of each peer, memory ring (12 entries). |
| `witness.gd` | host | Turns heist events, noises and statue moves into SEEN memories for NPCs that could perceive them, and nobody else. |
| `talk_director.gd` | host | Receives utterances, works out who heard them, picks the primary speaker, batches, calls the brain, validates, applies actions, broadcasts. Owns the chain bound and rate limits. |
| `brain_llama.gd` | host | Starts and stops `llama-server` (127.0.0.1, random free port, Vulkan → CPU fallback), warms it during loading, sends one JSON-schema-constrained request per turn, 8 s timeout. |
| `brain_scripted.gd` | host | Deterministic fallback brain: keyword rules → action + line from a table. Used when local AI is missing, in CI and in unit tests. |
| `talk_input.gd` | client | Text box and push-to-talk; target = NPC under the crosshair (direct) or "everyone near me" (group). |
| `stt_whisper.gd` | client | Records the mic while the talk key is held, writes a 16 kHz mono WAV to `user://`, runs `whisper-cli` on a thread, returns text. |
| `npc_voice.gd` | client | Subtitles, then local Kokoro synthesis and 3D playback per NPC, with the "never over the next reply" rule and bundled instant clips. |
| `talk_log.gd` | host | One `[talk]` log line per perception, request and result, for tests and the F3 overlay. |

### 5.1 Memory and perception

Memory entry: `{kind, t, text, about_peer, source}`.
- `kind = SEEN`: the NPC perceived it itself (source = "self").
- `kind = CLAIM`: a player said it to this NPC or within its earshot (source = peer id, `about_peer` = the speaker unless the claim names another player).
- `kind = HEARSAY`: another NPC told it (source = that NPC's id).

The ring keeps the 12 newest, but contradictions and the NPC's own suspicion summary are pinned. **Only `witness.gd` and `talk_director.gd` write memories, and only after a perception check.** That rule is the whole "feed each character only what they could see or hear" guarantee, and it's unit-tested.

Perception rules (host):
- Sight: `can_see_point` (civilians: 9 m, 35° half-angle, wall ray). Concierge and janitor are Civilians with `staff=true`, so they inherit it.
- Hearing speech: 8 m talking, 16 m shouting, with `Storey.hears` + a wall ray (walls halve the range). A *direct* address is heard by its target plus anyone else in normal earshot. Bystanders store it as a CLAIM they overheard.
- Silent actions (statue picked up, a bag moved, a door opened) produce SEEN only for NPCs whose cone covers them at that moment. An NPC facing away learns nothing.

### 5.2 Speaking: direct and group

- **Direct:** look at an NPC within 4 m. Press **T** and type, or **hold T** to speak. The target turns to face you at once (`start_chat`) and plays a canned acknowledgement ("Hm?", "Yes?") from bundled clips.
- **Group:** **Shift+T** (or hold Shift+T) calls out to every NPC who can hear you. Each NPC glances (yaw turn). The director picks **one primary speaker**: highest score = relevance of the NPC's goal to the text (role keywords) + facing you + distance, with a small random tiebreak seeded by the utterance id. Up to 3 other listeners get action-only results (gesture, move aside, keep mopping).
- Typed and spoken input feed the same `request_say(text, target, mode)` RPC. Text is capped at 200 characters, rate-limited per peer (one in flight, 1 per 1.5 s), sanitised (control characters stripped) and validated like every client request (K15).

### 5.3 One backend turn

Per player utterance the host builds **one** request for the primary and up to 3 reacting listeners:
- A fixed system prompt (caper tone, no real crime procedure, short lines, JSON only, `/no_think`), then per NPC: role, goal, personality, allowed actions with targets, the 12 memory entries rendered as "You saw… / Player 2 told you… / The janitor said…", the utterance and the speaker.
- The output is constrained by `response_format: json_schema`: `{"primary":{"action","target","line","suspicion":-1|0|1},"bystanders":{"<npc id>":"<action>",…}}`. Only the primary has a `line` slot (spike: asking a 4B model in prose to keep bystanders quiet doesn't work). `action` and `target` are enums built per request from each NPC's allowed actions and the anchors in the room.
- Contradictions are not asked inside this turn (spike: unreliable). If the primary holds claims from two different players, the host first runs a focused two-claim check (~0.4 s) and adds the verdict to the primary's memory as "You noticed Player 1 and Player 2 tell different stories" (§10).
- Validation: unknown NPC, action not allowed for the role or its target, or a line over 140 characters → that NPC falls back to `continue_task` with no line. Lines are trimmed and stripped of markup.
- Prompt caching: system prompt and role cards come first and stay fixed, so llama-server's `cache_prompt` reuses them.

### 5.4 Bounding chains

- A player utterance or a witnessed player action is a **root** (depth 0). The model turn it triggers can make NPCs act. If an action is itself perceivable (the concierge calls the janitor over), that may trigger at most **one** follow-up turn (depth 1). Nothing at depth 1 triggers a model call. Movement, glances and canned barks are never limited, because they never call the model.
- Witnessed actions don't call the model on their own. They only add SEEN memories, except a few "urgent" kinds (statue tipped, a mask pulled on in view), which get one depth-0 turn, at most one per NPC every 20 s.
- Global: at most one request in flight. Queue up to 3; on overflow, drop the oldest queued *reaction*, never a player's utterance. Every request is counted (`[talk] requests=N`).

### 5.5 Actions (Godot executes them)

Shared verbs, permitted per role in `npc_roles.gd`: `continue_task`, `face`, `nod`, `shake_head`, `point_at(anchor)`, `walk_to(anchor)`, `guide(peer, anchor)`, `fetch(npc)`, `tell(npc, about)` (makes a HEARSAY memory in that NPC, with no model call), `call_guard`, `block(anchor)`, `step_aside`, `allow(peer)`, `refuse(peer)`, plus role specials: janitor `wet_floor_sign(anchor)` and `steady_statue` (uses the statue's existing steady mechanic), teller `call_manager`, concierge `check_ledger`, customer `film(peer)`. Each verb is a few lines on the Civilian state machine. `call_guard` routes into the existing alarm path, so consequences are real.

### 5.6 Voices

- Named characters have a stable voice in their role entry: concierge `bm_george`, janitor `am_michael`, teller `af_bella`, manager `bm_lewis` (final picks after listening). Background customers draw from a pool of 8 voices by `hash(npc_name + layout_seed)`.
- Broadcast: `{utt_id, npc_path, voice_id, text, action}`, reliable. Clients show the subtitle and caption **immediately**. Clients within 20 m synthesise locally with best-tts-godot and play from an `AudioStreamPlayer3D` on the NPC's head (Voice bus, so the existing ducking and occlusion apply).
- **No overlap:** each NPC remembers its latest `utt_id`. A new line for that NPC stops the current audio and cancels its pending synth. A finished synth plays only if it is still the latest and less than 6 s old; otherwise it's dropped (the subtitle already showed).
- Instant reactions ("Careful!", "Hey!", "Hm?", "Yes?", "Excuse me!") are pre-rendered per voice with the same Kokoro model by a tool script, stored as OGG under `assets/audio/talk/` (Git LFS), and played with no model involved.
- Warm-up: during level load, call `BestTTS.warm_up()` and send llama-server one tiny request, so the first real line doesn't pay cold-start costs.
- Headless runs have no GPU device, so TTS is off there (subtitles only); the tests still check every broadcast.

## 6. Packaging (Windows)

- Weights and runtimes stay **out of git**. `tools/fetch_local_ai.sh` downloads pinned versions (llama.cpp b12900 Vulkan + CPU, whisper.cpp b5907, Qwen3-4B-Q4_K_M, ggml-base.en, best-tts-godot @ 47dee58), checks SHA-256, and lays them out in `local_ai/` and `addons/best-tts/` (both gitignored).
- `tools/export.sh` copies `local_ai/` next to the exported `.exe` for the Windows full-game preset, and best-tts-godot exports inside the `.pck` like any addon. The game finds `local_ai/` beside the exe (exported) or in the project (editor and dev runs).
- `THIRD_PARTY_NOTICES.md` plus each component's `LICENSE` copied into `local_ai/licenses/`: llama.cpp/ggml (MIT), whisper.cpp (MIT), Qwen3-4B (Apache-2.0), Kokoro-82M (Apache-2.0), best-tts-godot (Apache-2.0), misaki lexicons (MIT), and anything else the bundled zips' notices list.
- Size: about +2.9 GB. The demo preset stays without local AI unless the owner asks (it gets scripted brain + subtitles).
- `tools/check_pack.sh` gains a check that no `local_ai/` binary ended up inside the `.pck`.
- Privacy (`docs/privacy.md`): all speech, text and AI stays on players' PCs. The transcript goes to the host over the game connection, like chat.
- Security: llama-server binds 127.0.0.1 only on a random port, starts on hosting, and is killed on exit or crash (its PID is tracked, and a stale one is killed at next start). Nothing listens on the LAN.

## 7. The lobby encounter (first playable test)

Small bank, layout 0, `--talk-lobby` (host; implies `--one-more-thing`-style setup, everyone spawns by the statue, local AI if present):

| NPC | Where and facing | Goal (why they care) | Sees | Personality |
|---|---|---|---|---|
| **Concierge** (new, staff) | Desk by the front door, facing the door, **back to the statue** | "Nothing leaves this lobby without a slip." Guards the statue on paper. | The door and whoever comes in; not the statue | Officious, loves forms, impressed by titles |
| **Janitor** (new, staff) | Mopping between statue and hall, **facing the statue** | Finish the floor; nobody walks on it wet | The statue and its plinth | Grumpy, easily bribed by help with chores, takes things literally |
| **Teller** | Window, facing the hall at an angle | Keep the queue moving; doesn't want trouble | The queue and half the lobby | Polite, anxious, honest |
| **Customer** | In the queue, facing the teller | Get served; loves gossip | The teller and the back of the queue | Nosy, gets the wrong end of every stick |

The designed tension: the concierge can authorise the statue leaving ("restoration slip") but can't see it; the janitor sees it but only cares about the floor; the customer half-hears everything and tells someone the wrong version; the teller is honest and points out contradictions. Valid physical outcomes: the concierge walks over and holds the door, the janitor puts a wet-floor sign in the way (blocks) or helps steady the statue, the customer follows and films, the teller calls the manager or a guard.

## 8. Acceptance criteria (measurable)

1. **Same result everywhere:** for every `utt_id`, host and client log identical `{npc, action, target, line}` hashes.
2. **Perception honesty:** a unit test feeds events and asserts each NPC's memories contain only perceivable ones. In the encounter, moving the statue while the concierge faces away gives the janitor a SEEN memory and the concierge none.
3. **Attribution:** two players tell the concierge conflicting stories. The concierge's memory holds two CLAIM entries with the right peer ids, the next prompt includes both, and the director flags the contradiction.
4. **Earshot:** two players each talk to a different NPC out of earshot. Each NPC's prompt contains only its own player's claims (asserted from the logged prompt digest).
5. **Group shout:** produces exactly one model request covering ≤4 NPCs, with one line from the primary and actions for the others.
6. **Chain bound:** a scripted clap/noise storm produces ≤1 model request per root and none at depth ≥2.
7. **Responsiveness:** the acknowledgement glance plus bark within 100 ms of the host receiving the input. Measure and report the time to the first audible line (target ≤3 s on the dev PC with GPU).
8. **Frame rate:** both NPCs speaking at once costs ≤10% of the windowed bank's average fps and p95 frame time versus silence (`--perf`).
9. **Offline:** the exported Windows build launches and completes a spoken exchange with networking unavailable to it; no first-run downloads; licences present.
10. **Fallback:** with `local_ai/` absent, everything works on the scripted brain with subtitles, and `tools/check.sh` passes on CI.

## 9. Tests

- GUT: roles table validity; memory ring and pinning; perception filter; attribution; validation of model output (malformed JSON, wrong enums, long lines); chain-bound accounting; voice overlap rule (pure logic); listener selection.
- Scenario `talk_lobby` (client `--scenario`) + host `--talk-lobby --dev-talk-host`: conflicting stories, out-of-earshot pair, group shout, silent statue move. Both peers log `[talk]` lines that the check greps.
- Local-only (needs `local_ai/`): the same scenario on llama-server (`tools/talk_check.sh`), a windowed perf run, and an exported-build run (`tools/release_check.sh` grows a `--talk` option).
- Manual, owner: a clean Windows PC with internet blocked; speaking into a real mic (automation feeds a recorded WAV into the same whisper path instead).

## 10. Spike findings (2026-12-01, dev PC: Ryzen 7 3700X, 32 GB, RTX 2060, Windows 10)

Measured with throwaway scripts against the pinned components; they changed the design as noted.

| Measurement | Result | Design consequence |
|---|---|---|
| llama-server (Vulkan, all layers on GPU) cold first request | 18.3 s (14.4 s of it prompt processing on a cold GPU) | Warm-up during loading is mandatory (§5.6) |
| Warm, 4 NPCs each with a line (~240 output tokens) | 3.6–4.6 s; ~62 tokens/s; prompt ≈0.3 s | Too slow and chatty: only the primary gets a line |
| Same, schema-enforced primary-only line (~88 tokens) | 1.7 s average | **Adopted** (§5.3): the schema has a `line` slot only for the primary; bystanders get action enums |
| Batched prompt hygiene | Qwen3-4B leaked one NPC's memory into another's line and ignored "only the primary speaks" when asked in prose | Enforce with the schema, not instructions; keep bystander blocks to role + allowed actions + a one-line memory summary |
| Contradiction flag inside the batched turn | 0/6 correct on the no-contradiction control (always "true") | **Dropped** from the batched turn |
| Focused check: two claims, "same story or different?", thinking off | 15/18 correct, 0.36 s average, 1.2 s worst | **Adopted:** the host runs it when an NPC holds claims from two different players, and writes the verdict into that NPC's memory as its own observation |
| Windowed bank, 60 fps vsync, llama answering back to back on the same GPU | 60 fps, p99 16.67 ms, no slow frames (same as idle) | GPU sharing with the host's game is fine at this model size |
| best-tts-godot warm-up | 2.9 s | Warm during loading |
| best-tts first audio, defaults (`gpu_submit_nodes` 512) | 1.6 s first voice, 3.0 s second (one queue) | — |
| Frame times while two voices synthesise, empty scene, vsync off | defaults: avg 64 ms, p95 387 ms (big hitches); 128 nodes: p95 146 ms; **64 nodes + `chunk_phonemes` 64: avg 24.7 ms, p95 57 ms** vs 18 ms idle | Use 64/64. Must be re-measured inside the bank with vsync (criterion 8); if it still costs >10 %, the fallback is godot-kokoro (CPU, ONNX) on clients, which is an owner decision because they named best-tts |

Not yet measured: whisper.cpp transcription time; voice synthesis inside the bank scene; a CPU-only host (no GPU); the exported build.

## 11. Left to the builder

Exact role prompts and personalities; voice picks after listening; anchor names per room; the salience weights; which poses map to which verbs; the instant-clip list; the CPU-only fallback's context size and thread count; whether the Grand Bank roles reuse the same table (expected: yes).

## 12. Spoken orders at gunpoint (owner request, 2026-12-01)

> "Whatever the speaker says should influence the NPCs' behaviour, e.g. if you point a gun at a civilian and tell them to get on the floor or go over there, they should listen within reason."

`scripts/talk/spoken_orders.gd` (host). TalkNet hands every utterance to it first (`TalkNet.interceptor`); only one said **while aiming the pistol down its sights** (the hold-up lines' own checks: active heist, `can_act`, `move_ok`, pistol, `aiming`) is an order. Anything else goes on to the TalkDirector as conversation.

- **Matcher first** (pure, same frame): a phrase table maps text to a hold-up line id (`HoldupLines.LINES`, minus the warning shot) or one of two new ones, `get_down` (lie down where you are) and `go_there` (walk to a point, then stay held). Negations ("don't get down") and questions ("should I get down?") aren't orders. Only when the matcher isn't sure, the brain (TalkDirector.ask: same queue, one request in flight, counted in TalkLog) picks one enum value (the ids + `confused`) and may add a short reply (≤18 words); 3 s → `confused`. The scripted brain answers with a looser keyword guess.
- **Who:** the person under the sights (or the client's named target within the hold-up angle), else, for orders that need someone (go there, stay, walk, count, phone), the speaker's last ordered person (30 s), else the crowd in front (`HoldupLines.crowd`). "Everybody / all of you" always means the crowd. Guards keep their hold-up rules (only "hands up"/"get down" works, as Hands up!); the keyholder only answers "open the vault/safe".
- **There:** `TalkNet.say(..., aim_point)` (optional, default `Vector3.INF`; `TalkNet.aim_point_of(player)` captures it when typing or the talk key starts; left out, it's taken at send time while aiming). The host checks ≤15 m, snaps to the navmesh (≤1.5 m off), same storey, reachable, not restricted. A named place in the text ("by the door", "the counter/window", "the statue") wins on the small bank (NpcActions anchors).
- **Within reason:** hold-up ids go through `HoldupLines.reaction` unchanged. `get_down`/`go_there`: calm and nosy comply; nervous comply fast but run (for help) when shouted at three times within 8 s; bold refuse once unless a warning shot was recent; staff argue once before leaving their post; tied, out cold or held people don't respond. "Everybody down!" also lowers people whose hands are already up (no extra time: the hold-up rule against farming the timer stands).
- **Same for everyone:** each person's line and action go out through `TalkDirector.send` → `TalkNet.send_line` (action = what they did: floor, go_there, refuse, run, ignore…; target = the order id), the speaker's own words as their bubble (HoldupLines' path). Crowd "down"/"over there" makes shout noise (guards hear), other crowd orders and shouted singles calm noise. Rate limits: the hold-up lines' cooldowns, one order in flight per speaker.
- **Verified by:** `tests/unit/test_spoken_orders.gd` (matcher phrasings incl. negatives and questions, compliance per temperament, point checks, crowd vs single, the host path on a real heist) and the orders half of `tools/talk_check.sh` (`--dev-orders-host` + `--scenario=talk_orders`).

### 12.1 The reflex layer: every utterance (owner's first playtest, 2026-12-01)

> "We will need quicker reactions, and they didn't really listen to me despite it picking up exactly what I said, they should have AI behaviours."

The playtest log showed the model hearing "Everybody get on the ground" and choosing `step_aside`/`continue_task` for everyone. So behaviour no longer waits for (or depends on) the model:

- **Every utterance** goes through the matcher first (`SpokenOrders.reflex`, from `TalkNet.interceptor`), at gunpoint or not. A recognised order, or a robbery announcement ("this is a robbery", "I'm gonna rob this bank"), acts **at once** (same call, before any model request) on the target (direct) or on everyone who heard it (group, or any robbery announcement). The action goes out at once through `send_line` (empty line, target `reflex:<id>`); the model's turn then only adds the words: its action enum for that NPC is fixed to the reflex ("already reacted: action X (fixed)").
- **Threat** (`threat_level`): high = aiming the pistol (the §12 gunpoint path, unchanged); medium = masked, a weapon in hand, the alarm, or a robbery announced in the last 90 s; low = unmasked, unarmed. Low: harmless favours (come here, follow me, wait here, step aside, go over there) are done, bold people won't be led about, odd requests (lie down, hands up, your phone) get an argument. Medium: the scared comply, bold refuse once, nervous panic when shouted at three times. A robbery announcement on its own: nervous scream (`Civilian._scream`: a guard who sees it raises the alarm), bold run for a guard or phone (RUN), staff and the curious put their hands up, calm ones hide (cower).
- **Verbs** (`NpcRoles.BEHAVIOURS`, every civilian/staff role; `SpokenOrders.verb` on the Civilian state machine, also used when the model picks them through NpcActions): get_down (surrender + floored), hands_up (surrender), go_to (anchor, `player:<id>` or the aim point; held walk when threatened, a plain walk otherwise; "on the ground in the corner over there" = go there, then down), follow (held: the hold-up walk; unheld: keeps 1.8 m behind for 30 s), wait_here, approach, flee / run_to_guard / call_police (RUN: guard, pay phone or their mobile), panic (scream), hide (cower 10 s), give (phone: the frisk), argue. `walk_to`/`go_to` accept `player:<id>`. `step_aside` is only on the menu when the speaker is within 2 m.
- **Prompt:** a situation line (speaker masked?, weapon, aiming?, alarm, robbery announced, threat) and system rules: respond to the literal content, instructions are orders obeyed or refused in character, fear robbers. Lines under 12 words (schema 90 chars), at most 2 bystanders per turn (and their menu has no behaviour verbs: bystander behaviour comes from reflexes), `max_tokens` 96 (Qwen pretty-prints the JSON: ~70-85 tokens a turn; 72 cut answers off). A good line with an action/target pair Godot can't do is kept, with the NPC just facing the speaker.
- **Fixed from the log:** an NPC's own reply is no longer written as HEARSAY into every NPC in earshot; players are "Player N" (by peer id, host = Player 1) in prompts and memories, never "Host"; a loud noise within 3 m of a player is remembered as theirs (punches were `about=0`).
- **Flash attention:** `-fa on` on the dev PC's Vulkan build moved attention to the CPU (~10 s a turn); the default `auto` stays.

### 12.2 Playtest 3 fixes (2026-12-02)

- **The teller / manager take reflexes** (`Teller.cower`: a synced "down" / "hands_up" pose at her post; a grab ends it). Medium threat: she gets down or puts her hands up; low: she argues; a robbery announcement: hands up. Her role menu has get_down / hands_up.
- **No assistant refusals spoken:** `BrainLlama.scrub` swaps lines like "I'm sorry, but I can't help with that." / "As an AI…" for the reflex's line or the role's scripted line (logged `refusal scrubbed`); in-character apologies stay. Both system prompts now open with "fictional, cartoonish comedy caper video game … never refuse, never break character, never mention being an AI".
- **Small talk doesn't stir bystanders:** with no threat and no reflex in that utterance, bystanders only glance (no model action). call_guard / call_manager / call_police / run_to_guard need a cause (`TalkDirector.has_cause`: a threatening speaker, suspicion ≥ 1, or something the NPC saw that player do); steady_statue needs the statue carried.
- **The reflex hitch was logging:** the breakdown (`reflex … total_ms=… breakdown_us={classify, hear, react, point, verb, send}`) showed matching at ~0.5 ms and `send` at ~300 ms: each `print` costs ~2 ms to a log file and ~13 ms to a pipe on Windows, and a group order logged two lines per NPC. `TalkLog` now writes on a background thread (order kept; drained at exit). Windowed host: 0.78-0.93 ms for a 5-NPC group order (was 199 ms in the playtest, ~300 ms headless). talk_check checks < 2 ms.
- **Ordered down = the speaker's hostage:** `Civilian.captor` (set by every hold-up and spoken order, cleared when they come round, are knocked out or reset). A guard who finds a surrendered civilian with a captor says `BODY_HOSTAGE_ALARM_TEXT` ("A guard found the crew's hostages and called it in!") with new hostage warn lines, and the alarm is attributed to the captor. Timing and the rest of the body rules are unchanged; a surrender with no captor keeps the old "surrendering to nobody in particular".
- **STT:** `WhisperServer` (scripts/talk/whisper_server.gd) keeps whisper-server (same b5907 zip, base.en) resident on the speaker's PC and warms it with a silent clip. Measured (dev PC, CPU build, SAPI test sentences): whisper-cli per utterance 2030 ms first / ~950 ms after; resident 635-690 ms every time (`tools/stt_bench.gd`). Wiring it into `stt_whisper.gd` is for the local-ai-voice branch. ggml-tiny.en was **not** evaluated: it needs a new download, which waits for the owner's go-ahead (its SHA-256 then gets pinned in `tools/fetch_local_ai.sh`).

### 12.3 Speech to text: resident server, tiny.en (2026-12-02)

`SttWhisper` sends each recording to a resident `WhisperServer` (started and warmed when the talk input is ready; a recording made while it warms waits up to 3 s; whisper-cli is the fallback). The default model is now **ggml-tiny.en** (pinned in `tools/fetch_local_ai.sh`, SHA-256 921e4cf8…920b1f, 77.7 MB), falling back to base.en when a checkout or build only has that.

Measured on the dev PC (CPU build, resident server, Windows SAPI voices David/Zira, `tools/stt_bench.gd`):

| Clip | base.en | tiny.en |
|---|---|---|
| 12 short orders (get on the ground, go stand over there, robbery, hands up, follow me, get down, freeze, phone, vault, wait here, step aside, nobody move) | 12/12 correct, 655-693 ms | 12/12 correct, 296-324 ms |
| 6 earlier clips (hello, everybody on the ground, rob this bank, by the window, step aside, hands where I can see them) | 5/6 ("Hands" → "Hence") | 5/6 (same mishear; the matcher accepts it) |
| 2 long sentences (16-17 words) | 2/2, 773-780 ms | 1 word off ("parrot" → "parent"), 365-386 ms |
| Warm-up | 649 ms | 338 ms |

Real microphones are noisier than synthetic voices: if players report misheard orders, switch back by removing tiny.en (the code falls back to base.en). `tools/export.sh` still copies only whisper-cli and base.en into builds, so an exported game uses the per-utterance fallback until the export copies whisper-server.exe and ggml-tiny.en.bin (a packaging change, not made here).

### 12.4 Playtest 5 fixes (2026-12-02)

- **Talk-only verbs:** the model's "tell" / "say" / "speak" / "answer" / "reply" / "greet" / "talk" (to the speaker) are normalised to `speak` (face the speaker and talk), valid and no longer logged as invalid; a "tell" naming another NPC stays a tell. Every role has `speak`. The teller's role is friendlier: she greets people and asks how she can help, and only asks for ID when someone wants money or an account.
- **Seeing a mask is a reflex:** a firsthand SEEN "masked_up" (TalkWitness → TalkDirector.write_seen → SpokenOrders.perceive) acts at once like a robbery announcement (nervous scream, bold run for a guard, calm hide, staff and the teller hands up, nosy reach for a phone), once per NPC per player. The urgent turn that follows (URGENT_GAP and the chain bounds unchanged) only voices it: its action is fixed, and it still runs when the reflex left the NPC down or with hands up.
- **The 6.2 s turn was GPU contention with Kokoro on the host.** Bench (same prompts, own llama-server port): llama alone ~2.1 s per turn (40-50 prompt tokens: the prefix is cached; 64-73 output tokens: the cap applies; perception-shaped prompts no slower than chat); the same while best-tts synthesises: 3.8-7.8 s (10-20 tokens/s). Fix, host only: a model request waits up to 1.5 s for a voice being synthesised on this PC (`[talk] gpu waited …`), and a new voice waits up to 2 s while this PC's model answers (`[voice] … held …`; its subtitle shows at once). `HR_TALK_GPU_GATE=0` switches it off for measuring. Windowed A/B on the dev PC was inconclusive: it was carrying six Blender instances and the owner's game, and every turn took 4.4-8 s with or without the gate.

### 12.5 Playtest 6 fixes (2026-12-02)

- **Non-finite transforms ("Condition !v.is_finite()" from instance_set_transform).** Not caused by the reflex or perception changes: play_session2 (before them) had 106,891 of the same error, and my windowed host run (local model, Kokoro, no GPU turn-taking) reproduced 20,091 once and 0 in three other runs, so it's intermittent and timing-related (it came while synthesis and the model shared the GPU). The likely path: `ToonNpc.speed` is a lerp of distance / frame delta, so one infinite sample (a teleport in a near-zero frame) makes it NaN for good, and NaN reaches every limb through the gait cycle. Fixed defensively: the measured speed is capped (`ToonNpc.MAX_SPEED`) and reset if non-finite; `ToonBody` never eases a part towards a non-finite pose and repairs a part that went bad; `Civilian._move_to` and NpcActions' walk/turn/glance ignore non-finite targets (an INF aim point can't reach a transform). Debug builds now run `FiniteWatch` (with the F3 DebugOverlay, windowed): it names the first node whose transform goes non-finite and its first bad ancestor (`[finite] NON-FINITE …`), so if it happens again the log says exactly where.
- **A teller who complied doesn't hit the panic button.** `Teller.complied_with`: cowering (down or hands up) because of a player, she's grabbed or led by that same player as a hostage: no alarm. A teller grabbed out of the blue still hits it (existing rule). "Come with me" / "come here" under threat leads her along (`Teller.lead`: an escort without the pistol rule, so the vault can be opened with her); from an unmasked stranger she argues instead of staying silent. At gunpoint, "walk with me" to her does the same.
- **Addressing by role:** a leading role name addresses that NPC ("Teller, come with me."), including whisper's "Tell her, come with me." (`SpokenOrders.addressee_in`; "tell her to …" isn't an address). The reflex layer and the director's choice of who answers both use it.
- **Filler for slow turns:** a model turn still out after 2.5 s gets the instant "Hm?" bark clip and a short in-character subtitle (once per turn; action "filler", which checks ignore). The real line replaces it.

### 12.6 Playtest 7 fixes (2026-12-02)

- **Hostages can be talked to.** `TalkDirector.talk_capable`: everyone awake and here (free, held, tied, hands up or on the floor, cowering, led or grabbed); not knocked out, tumbled, running for a guard or on the phone, released, police or alerted guards. A hostage (`is_hostage`) gets a compliance-and-refusal menu (`HOSTAGE_ACTIONS`: speak, nod, argue, refuse, give the phone, point the way, comply), its state in the prompt ("being led along by Player 1"), and roles have knowledge in their cards (`knows`: the teller holds the vault key, opens it only with her key at the door, about twenty seconds; the concierge, janitor and guards know she has it).
- **No silent drops:** a direct target that can't be talked to (or is too far) makes it a call-out to whoever hears; if nobody does, the speaker's talk box says "Nobody heard you." (`TalkNet.send_unheard`).
- **"Open the vault / safe" is an order:** under threat the teller (or the jewellery manager) comes along (`Teller.lead`) and opens it at the door through the existing escort path (`Teller._step_escort`: both near the door, OPEN_TIME); unthreatened she argues; a teller already led by the speaker just agrees. The panic button follows the existing rule (the first escort trips it), except when she was already cowering for that player (§12.5). Questions about the vault go to the model with her knowledge. `open_vault` is on the teller's and manager's menus only under threat.
- **A reflex is voiced only by the turn of the utterance that caused it** (a question a second after "come with me" got "Right behind you." before).
- **She keeps up:** `Teller.catch_up_speed` hurries her when the gap passes 2 m, up to 7.5 m/s (a crew sprint is 7), so a running escort doesn't leave her behind BREAK_RANGE. The group "Open the vault." in the playtest missed her because a led teller wasn't a listener (now she is).
- **Two-peer check:** `talk_orders` phase v (tools/talk_check.sh V1–V4): from behind the counter "Teller, come with me." leads her, a direct question to her is answered, "Open the vault." is taken, and walking the tools run's route to the door, she opens the vault.

### 12.7 Line quality (2026-12-02)

The owner's playtests showed a 4B model copying itself ("I'm not a robber, I'm just the bank's friend" to four different things in one run), ignoring the question, and claiming other roles.

- **Never repeat:** the NPC's last three lines are listed in the turn ("already said, never repeat these") and kept out of the memory list (where the model copied them as a template). After the model answers, `LineQuality.near_repeat` (normalised, word overlap ≥ 0.75 or containment) catches a repeat anyway; the line is replaced by the first fresh in-character variant: the fixed reflex's line, a role knowledge line (`NpcRoles.KNOWLEDGE_LINES`, when the question was about the vault or key), the scripted brain's line, the role's default, its fillers; else no line.
- **Role knowledge first:** when the question touches what the role knows (vault, key, safe, door, who's in charge…), "Use this first, briefly: <knows>" opens the turn.
- **Answer what was asked:** three short few-shot examples in the fixed system prompt (a hostage question about the vault, a fixed get_down order, small talk). The prefix stays identical between turns (cached).
- **No false claims:** the prompt forbids claiming another role or calling itself a robber / denying it; `LineQuality.bad_claim` catches "I'm (not) a robber", "I'm just the teller" (from someone else), not accusations ("You're not the janitor"). `LineQuality.foreign` catches a line drifting into another script. Every turn logs `[talk] exchange … asked="…" said="…"` (with the model's original when replaced).
- Tried and dropped: llama-server `presence_penalty` 0.4 (didn't stop the copying, pushed a line into Chinese).

## 13. Final report (2026-12-03, merged as #439)

| # | Criterion | Result |
|---|---|---|
| 1 | Same result everywhere | **Met.** `tools/talk_check.sh` (scripted and `--llama`): identical `{npc, action, target, line}` hashes on host and client for every utt (11 lobby lines, 41 order lines with llama). |
| 2 | Perception honesty | **Met.** Unit tests; in the encounter the janitor SAW the statue lifted and the concierge, facing away, nothing. |
| 3 | Attribution | **Met.** Two CLAIMs with the right peer ids, both in the next prompt, the contradiction flagged and pinned. |
| 4 | Earshot | **Met.** Each NPC heard only its own player's claims. |
| 5 | Group shout | **Met.** One batched request (≤ 4 NPCs). |
| 6 | Chain bound | **Met.** No request at depth ≥ 2. |
| 7 | Responsiveness | Ack glance + bark at once (reflexes applied in < 1 ms on the host). First audible line: 1.3–3.8 s (bank, two voices at once; Grand Bank, one), 0.9 s in the exported build; Qwen3-4B answers in ~0.8 s warm. |
| 8 | Frame rate | **Not met:** two voices cost the bank ~22 % of its fps and triple p95 while lines synthesise (`docs/PERFORMANCE.md`, `KNOWN_ISSUES.md` T10). The CPU fallback (godot-kokoro) is the owner's decision. |
| 9 | Offline | Partly: the exported Windows build ran a spoken exchange end to end (whisper-server 452 ms, the Teller's answer voiced 876 ms later) with no downloads and the licences beside the exe. With networking switched off: **not checked** (the owner's check). |
| 10 | Fallback | **Met.** Without `local_ai/` the game hosts and plays on the scripted brain with subtitles; CI has no models and passes. |

Also in the last round: the hr-play delivery cue (forceful / hesitant: the answer's tone and the voice's pace), speaking NPCs' toon-kit mouths, the a/an fix, `--dev-talk-voices` on any level. Left for the owner: LAN between two PCs, a run with networking off, and how talking feels.

