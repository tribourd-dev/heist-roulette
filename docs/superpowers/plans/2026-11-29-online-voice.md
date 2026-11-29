# Online & Voice Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
>
> **Team note:** each task is one GitHub issue (milestone *M6 Online & voice*). Claim it, then follow `CLAUDE.md`: branch, GUT tests, `tools/check.sh` → `CHECK PASSED`, a PR with `Closes #N`, and self-merge when it's green and up to date. **Depends on** says what must be merged first. "Stub OK" means you can start against the stated interface.

**Goal:** Play over the internet with friends through Steam lobbies and invites, on our own relayed Steam transport, with proximity-only Steam Voice, spectators for late joiners, clean host-leave rules, and Steam names.

**Architecture:**
- **Steam layer:** a `SteamService` autoload is the only code that touches GodotSteam.
- **Transport:** our own `SteamPeer` (GDScript `MultiplayerPeerExtension`) carries the existing RPCs and synchronizers over Steam Networking Messages, behind `Network`.
- **Session rules:** a `Session` node owns spectators.
- **Voice:** a `Voice` node owns capture, routing and 3D playback.
- **ENet** stays for LAN, CI and the smoke test.

**Tech Stack:** Godot 4.7.2, GDScript (typed), GodotSteam GDExtension (the 4.22 line, for Godot 4.7.2), Steamworks app 480, GUT 9.7.1.

**Spec:** `docs/superpowers/specs/2026-11-29-online-voice-design.md`. The rules and numbers live there.

## Global Constraints

- **No script references `Steam` by name.** Only `SteamService` touches it, via `Engine.has_singleton("Steam")` / `Engine.get_singleton("Steam")`, through a swappable `_steam` reference. The project must parse and pass CI with no GodotSteam loaded.
- **Steam app id is `480`**, held in one constant: `SteamService.APP_ID`. Lobby data: `game = heist_roulette`, `version = Network.PROTOCOL_VERSION`.
- **Relay only:** never a direct IP connection over Steam.
- **Lobbies:** friends-only, 4 members, spectators included.
- **Voice:**
  - proximity only, with no team channel ever;
  - full volume ≤ 3 m, silent at 20 m;
  - walls give a cutoff of ~1200 Hz and −6 dB;
  - a jitter buffer of ~80 ms;
  - push-to-talk on `V` (`voice_talk`);
  - mouth-to-ear target ≤ 250 ms.
- **Spectators:** a peer that connects while the heist is CASING or ALARM. No body, no role, excluded from every rule, promoted to a player at the next STAGING. Players **never** play spectator voice.
- **Host leaving:** a BYE or ENet `server_disconnected` shows "The host ended the game."; a 10 s silence timeout shows "Lost connection to the host."
- **Names:** Steam persona names in Steam games, cut to 16 characters with an ellipsis; "Host" / "Crew N" on LAN.
- New dev flags (`--steam`, `--join-lobby=<id>`, `--open-mic`) go in `Network.parse_dev_args()` with tests, plus the CLAUDE.md and README tables.
- GodotSteam binaries live in `addons/godotsteam/` through Git LFS. `tools/setup.sh` writes `steam_appid.txt` (`480`).

## Review Focus

1. **A packet from a peer the host never welcomed** (not a lobby member, wrong version, or before WELCOME): dropped, never handed to Godot. *Task 2*
2. **A client joins in the same tick the heist starts.** Exactly one outcome: a player in the deal, or a spectator with no body, never both. *Task 4*
3. **A spectator's voice on a player's machine.** Never played, even if the host relays it by mistake. *Task 5b*
4. **The host times out while a client is mid-hold** (grab or teller). The client lands in the menu with "Lost connection to the host." and no stuck input state. *Task 4*
5. **A name with emoji or longer than 16 characters, or a name for a peer who left.** Truncated with an ellipsis, never empty, never a crash. *Task 6*

---

### Task 1: GodotSteam + `SteamService` + `FakeSteam` (#125)

**Depends on:** nothing.

**Files:**
- Create: `addons/godotsteam/**` (pinned GDExtension, LFS), `addons/godotsteam/VERSION`, `scripts/autoload/steam_service.gd`, `tests/unit/fake_steam.gd`
- Modify: `project.godot` (autoload `SteamService`), `.gitattributes` (LFS for the GodotSteam binaries), `tools/setup.sh` (write `steam_appid.txt`), `scripts/ui/main_menu.gd` (one status line), `docs/DESIGN.md` §7 (pinned version)
- Test: `tests/unit/test_steam_service.gd`

**Interfaces:**
- Produces (`steam_service.gd`, autoload `SteamService`):
  - `const APP_ID := 480`
  - `var available: bool`, `var unavailable_reason: String`
  - `func use_steam(api: Object) -> void`: swaps in a fake for tests.
  - `func my_steam_id() -> int`, `func persona_name(steam_id: int) -> String`
  - Signals: `lobby_created(lobby_id: int)`, `lobby_joined(lobby_id: int, ok: bool, reason: String)`, `join_requested(lobby_id: int)`, `lobby_members_changed(lobby_id: int)`
  - Lobby API (Task 3 fills it in): `func create_lobby() -> void`, `func join_lobby(lobby_id: int) -> void`, `func leave_lobby() -> void`, `func lobby_members() -> Array[int]`, `func friend_lobbies() -> Array[Dictionary]`, `func open_invite_overlay() -> void`
  - Messages (Task 2): `func send_message(steam_id: int, data: PackedByteArray, channel: int, reliable: bool) -> void`, `func receive_messages(channel: int, max_count: int) -> Array[Dictionary]` (each `{steam_id, data}`)
- Produces (`fake_steam.gd`): the same Steam method names `SteamService` calls, backed by in-memory lobbies and per-user message queues. A shared `FakeSteam.Hub` connects several fakes (one per simulated user).

- [ ] **Step 1:** Write the tests:
  - `test_unavailable_without_extension`: no singleton gives `available == false` and a non-empty reason.
  - `test_available_with_fake`
  - `test_persona_name_from_fake`
  - `test_messages_round_trip_between_two_fakes`
- [ ] **Step 2:** Run `tools/test.sh`. Expected: FAIL.
- [ ] **Step 3:** Commit the pinned GodotSteam GDExtension (Windows/Linux/macOS libraries plus the `steam_api` runtimes) under LFS, and implement `SteamService` and `FakeSteam`. The main menu shows "Steam: on" or "Steam: off — <reason>".
- [ ] **Step 4:** Run `tools/check.sh`. Expected: `CHECK PASSED` (CI has no Steam client, so `available == false` there). Locally with Steam running, the menu shows "Steam: on".
- [ ] **Step 5:** Commit and open a PR.

### Task 2: `SteamPeer` transport (#126)

**Depends on:** Task 1 (stub OK against `SteamService.send_message/receive_messages`).

**Files:**
- Create: `scripts/autoload/steam_peer.gd`
- Modify: `scripts/autoload/network.gd` (`const PROTOCOL_VERSION := 1`)
- Test: `tests/unit/test_steam_peer.gd`

**Interfaces:**
- Produces: `class_name SteamPeer extends MultiplayerPeerExtension`
  - `func create_host(lobby_members: Callable) -> Error`: `lobby_members() -> Array[int]` lists the Steam ids allowed to connect.
  - `func create_client(host_steam_id: int) -> Error`
  - `var steam_to_peer: Dictionary` (Steam id → peer id), synced by the host to every client inside WELCOME and on changes.
  - Control messages on Steam channel 0:
    - `HELLO {version}`
    - `WELCOME {peer_id, map}`
    - `REJECT {reason}`
    - `BYE`
    - `PING` every 1 s
  - `signal closed_by_host(reason: String)`: `"bye"` or `"timeout"`, for Task 4's messages.
  - Every Godot packet carries a 4-byte from-peer header. Reliable modes use Steam's reliable send; unreliable modes use "unreliable, no Nagle".

- [ ] **Step 1:** Write the tests: two `SteamPeer`s over two `FakeSteam`s on one hub.
  - `test_handshake_assigns_peer_ids` (host = 1)
  - `test_reliable_and_unreliable_delivery_with_packet_peer`
  - `test_version_mismatch_is_rejected`
  - `test_non_member_hello_is_rejected`. *Review Focus 1.*
  - `test_packets_before_welcome_are_dropped`. *Review Focus 1.*
  - `test_bye_disconnects_with_reason_bye`
  - `test_silence_10s_disconnects_with_reason_timeout`
- [ ] **Step 2:** Run `tools/test.sh`. Expected: FAIL.
- [ ] **Step 3:** Implement the `MultiplayerPeerExtension` virtuals (`_poll`, `_put_packet_script`, `_get_packet_script`, `_get_available_packet_count`, `_get_packet_peer`, `_set_target_peer`, `_get_unique_id`, `_get_connection_status`, `_close`, `_disconnect_peer`, `_is_server`, transfer mode and channel), plus the handshake and keep-alive.
- [ ] **Step 4:** Run `tools/check.sh` (`CHECK PASSED`).
- [ ] **Step 5:** Commit and open a PR.

### Task 3: Lobbies, invites and `Network` Steam hosting (#61)

**Depends on:** Tasks 1 and 2.

**Files:**
- Modify: `scripts/autoload/steam_service.gd` (lobby API, relay-only config, `join_requested`), `scripts/autoload/network.gd` (`host_steam`, `join_steam_lobby`, `transport`, flags), `scripts/ui/main_menu.gd` (Host on Steam, friends' lobbies list with Join, invite button), `tests/unit/test_network.gd`
- Test: `tests/unit/test_steam_lobby.gd`

**Interfaces:**
- Produces (`network.gd`):
  - `var transport: String` (`"enet"` or `"steam"`)
  - `func host_steam() -> Error`, `func join_steam_lobby(lobby_id: int) -> Error`
  - `var host_end_reason: String`: set before `session_ended` when the host left (`"bye"` or `"timeout"`), `""` otherwise.
  - Flags: `--steam` (with `--host`: host on Steam and print `[steam] lobby=<id>`), `--join-lobby=<id>`
- Lobby data: `game`, `version`. `friend_lobbies()` walks the friends list via `getFriendGamePlayed` and keeps lobbies whose `game` data matches.

- [ ] **Step 1:** Write the tests (FakeSteam):
  - `test_host_creates_friends_only_lobby_of_4_with_tags`
  - `test_join_wrong_version_fails_with_message`: "Your game version doesn't match the host's".
  - `test_full_lobby_refuses_fifth`
  - `test_friend_lobbies_filters_on_game_tag`
  - `test_parse_steam_flags` (in `test_network.gd`)
- [ ] **Step 2:** Run `tools/test.sh`. Expected: FAIL.
- [ ] **Step 3:** Implement. Relay only: set the Steam networking config so direct/ICE routing is off. The invite button sits in the staging HUD and the pause menu. Also handle the `+connect_lobby <id>` launch argument (coded now, but untestable under app 480, as the spec says).
- [ ] **Step 4:** Run `tools/check.sh` (`CHECK PASSED`). Then, with Steam on two accounts (two machines, or one plus a friend), host with `--steam --host --log` and join with `--join-lobby`; the smoke-style log must show the join and movement. Notes go in the PR.
- [ ] **Step 5:** Commit and open a PR.

### Task 4: Session rules and spectators (#63)

**Depends on:** nothing. It works over ENet. It reads `Network.host_end_reason` once Task 3 lands (stub OK: treat ENet `server_disconnected` as `"bye"`).

**Files:**
- Create: `scripts/gameplay/session.gd` (a `Session` node in `main.tscn`), `scripts/gameplay/spectator_camera.gd`
- Modify: `scripts/gameplay/game.gd` (don't spawn spectators; promote at STAGING; host-leave message, a few lines), `scripts/gameplay/roles.gd` (no payload for spectators; mid-heist joiners no longer crew), `scripts/ui/main_menu.gd` (shows the end message), `scripts/ui/hud.gd` (spectator line)
- Test: `tests/unit/test_session.gd`; extend `tests/unit/test_roles.gd`
- Headless check: `tools/smoke_test.sh` gains a spectator phase (or a new `tools/spectator_check.sh` that `check.sh` calls)

**Interfaces:**
- Produces (`session.gd`, group `session`):
  - synced `spectators: PackedInt32Array`
  - `func is_spectator(id: int) -> bool`
  - `static func joins_as_spectator(heist_state: int) -> bool`: true for CASING and ALARM.
  - `signal spectators_changed`
  - The host promotes every spectator when the heist state becomes STAGING.
- Produces (`spectator_camera.gd`): `func follow_next() -> void`. It copies the followed player's head camera transform every frame.
- Every player list used by roles, end conditions, the crew count and the reveal skips `Session.is_spectator()`. Simplest: spectators have no Player node.

- [ ] **Step 1:** Write the tests:
  - `test_joins_as_spectator_per_state`
  - `test_spectator_has_no_body_and_no_role`
  - `test_spectators_excluded_from_deal_count`: 2 players + 1 spectator means no saboteur.
  - `test_spectators_promoted_at_staging`
  - `test_join_on_heist_start_tick_is_one_or_the_other`. *Review Focus 2.*
  - `test_host_end_reason_messages`: `"bye"` gives "The host ended the game.", `"timeout"` gives "Lost connection to the host.". *Review Focus 4:* plus no active hold left on the client.
- [ ] **Step 2:** Run `tools/test.sh`. Expected: FAIL.
- [ ] **Step 3:** Implement. Add the headless spectator check: host `--start-heist`, then a client joins and must log `[session] spectating` and have no Player node. Add the client-drop end-to-end check: host plus 2 clients, one quits mid-heist, and roles, items and restraints must recover.
- [ ] **Step 4:** Run `tools/check.sh` (`CHECK PASSED`). Add a `--shot` of the spectator view.
- [ ] **Step 5:** Commit and open a PR.

### Task 5a: Steam Voice prototype (go/no-go for *how*, not whether) (#127)

**Depends on:** Task 3.

**Files:**
- Create: `scripts/gameplay/voice_proto.gd` (temporary, deleted by 5b)
- Modify: `scenes/main.tscn` (temporary node)

- [ ] **Step 1:** Hold `V` to call `startVoiceRecording` and `getVoice` every frame, and send each chunk with a timestamp as an unreliable RPC. The receiver runs `decompressVoice` and plays it flat through an `AudioStreamGenerator`. With `--log`, print the mouth-to-ear estimate.
- [ ] **Step 2:** Test between two homes, then write a PR note with: measured latency (target ≤ 250 ms), clarity, choppiness, and the sample rate and chunk sizes used.
- [ ] **Step 3:** If it falls short, keep iterating on Steam Voice (buffering, sample rate, packet size) **in this task** until it meets the target. There is no fallback (owner's decision). Merge when it does.

### Task 5b: Proximity voice (#62)

**Depends on:** Task 5a. Task 4 for spectator routing (stub OK: `is_spectator` returns false).

**Files:**
- Create: `scripts/gameplay/voice.gd` (a `Voice` node in `main.tscn`), `scripts/gameplay/voice_rules.gd` (pure)
- Modify: `project.godot` (`voice_talk` = V), `scripts/gameplay/player.gd` (an `AudioStreamPlayer3D` and speaker icon per remote player), `scripts/ui/pause_menu.gd` (per-player mute), `scripts/autoload/network.gd` (`--open-mic`)
- Delete: `scripts/gameplay/voice_proto.gd`
- Test: `tests/unit/test_voice_rules.gd`

**Interfaces:**
- Produces (`voice_rules.gd`, `class_name VoiceRules`, static):
  - `func recipients(sender_is_spectator: bool, all_peers: Array[int], spectators: Array[int]) -> Array[int]`: a player goes to everyone, a spectator to spectators only.
  - `func should_play(listener_is_spectator: bool, sender_is_spectator: bool) -> bool`: false when a player hears a spectator.
  - `func gain_db(distance: float, occluded: bool) -> float` and `func cutoff_hz(occluded: bool) -> float`: 0 dB ≤ 3 m, silent at 20 m, −6 dB and ~1200 Hz when occluded.
  - `func indicator_visible(distance: float) -> bool`: ≤ 20 m and line of sight.

- [ ] **Step 1:** Write the tests:
  - `test_player_voice_goes_to_everyone`
  - `test_spectator_voice_goes_to_spectators_only`
  - `test_players_never_play_spectator_voice`. *Review Focus 3:* even when relayed to them.
  - `test_gain_full_within_3m_silent_at_20m`
  - `test_occlusion_muffles_but_keeps_audible`
  - `test_indicator_hidden_beyond_20m_or_through_walls`
- [ ] **Step 2:** Run `tools/test.sh`. Expected: FAIL.
- [ ] **Step 3:** Implement per spec §6:
  - push-to-talk or open mic;
  - an ~80 ms jitter buffer with silence padding;
  - 3D playback at head height;
  - a wall raycast every 0.1 s, smoothed over 0.15 s;
  - the listener is your own head, or the followed player's head for spectators;
  - spectators hear each other flat;
  - tied, held and caught players speak normally;
  - voice works in every state.
- [ ] **Step 4:** Run `tools/check.sh` (`CHECK PASSED`). Test across two homes with 3 people if possible (proximity and walls), and report latency in the PR.
- [ ] **Step 5:** Commit and open a PR.

### Task 6: Steam names everywhere (#128)

**Depends on:** Task 3 (stub OK: without Steam, `display_name` returns "Host" / "Crew N").

**Files:**
- Modify: `scripts/autoload/network.gd` (`display_name`), `scripts/gameplay/player.gd` (`display_name` / `name_for` delegate), `scripts/ui/results_screen.gd`, `scripts/ui/hud.gd`, `scripts/ui/role_card.gd`, `scripts/ui/pause_menu.gd`, the spectator HUD
- Test: `tests/unit/test_display_name.gd`

**Interfaces:**
- Produces: `func Network.display_name(peer_id: int) -> String`. It reads the persona name through `SteamPeer.steam_to_peer` and `SteamService.persona_name` on Steam, and returns "Host" / "Crew N" otherwise. It's cut to 16 characters with "…", and never empty.

- [ ] **Step 1:** Write the tests:
  - `test_lan_names_unchanged`
  - `test_steam_persona_names` (FakeSteam)
  - `test_long_and_emoji_names_truncate_to_16`. *Review Focus 5.*
  - `test_left_peer_still_named`. *Review Focus 5.*
  - `test_empty_persona_falls_back_to_crew_n`
- [ ] **Step 2:** Run `tools/test.sh`. Expected: FAIL.
- [ ] **Step 3:** Implement, and switch every call site (`grep -rn "display_name\|name_for" scripts`).
- [ ] **Step 4:** Run `tools/check.sh` (`CHECK PASSED`). Add a `--shot` of nameplates over Steam.
- [ ] **Step 5:** Commit and open a PR.

### Task 7: Two-homes playtest and docs (#129)

**Depends on:** Tasks 3, 4, 5b and 6.

**Files:**
- Modify: `docs/DESIGN.md` §7, `README.md` (playing online, voice key), `CLAUDE.md` (flags, Steam notes)

- [ ] **Step 1:** Run the spec's two-homes checklist (§7), with both testers running from source and Steam running:
  1. Join via the overlay.
  2. Play a full heist.
  3. Report ping and voice latency.
  4. The host quits, and the friend sees the message.
  5. A third friend joins mid-heist and spectates.

  Notes go in the PR. Tick the M6 epic (#64) exit criteria that now hold.
- [ ] **Step 2:** Update the docs.
- [ ] **Step 3:** Commit and open a PR.

## Parallel work

- **Can start now:** Task 1 and Task 4.
- **After Task 1:** Task 2 (stub OK sooner), then Task 3.
- **After Task 3:** Task 5a, then 5b. Task 6 can also start (stub OK sooner).
- **Last:** Task 7.
