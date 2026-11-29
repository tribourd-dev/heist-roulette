# Online & voice: Steam lobbies, our own Steam peer, proximity voice, spectators — design

> Date: 2026-11-29 · Status: draft for approval · Issue: #59 · Milestone: M6 Online & voice

## Intent

Heist Roulette is played by 3–4 friends, and its hook (one secret saboteur) runs on **talking**: accusing, whispering, lying. Today it only works on a LAN with typed IP addresses and no voice. M6 makes it **playable over the internet with friends**: find each other through Steam, connect without port forwarding, and hear crewmates **near you** in the game world.

The roadmap rates both halves as high risk: P2P over the internet (NAT, host quality) and voice chat (latency, echo). This spec picks the lowest-risk way to build each one, keeps the existing LAN/ENet path for development and CI, and settles the session rules: host leaving, late joining, spectators.

## Goals

- **Steam lobbies and invites**: the host creates a friends-only lobby; friends join from the Steam overlay ("Join game" or an invite) or from an in-game list of friends' lobbies. No port forwarding, and no one's IP address is exposed.
- **All traffic over Steam Datagram Relay** through a small transport of our own, behind the existing `Network` autoload, so gameplay code doesn't change.
- **Proximity-only voice**: you hear a crewmate only when near them, as 3D sound from their head, fading with distance and muffled by walls.
- **Spectators**: a friend who joins mid-heist watches until the heist ends, then plays the next one.
- **Predictable session ends**: the host leaving ends the session for everyone, with a message. A client dropping mid-heist uses the existing rules.
- **ENet stays** for LAN play, development, the smoke test and CI.
- CI keeps passing **without Steam**, and our Steam logic is unit-tested against a fake.

## Non-goals

- Matchmaking or a public lobby browser ("friends-first", per `docs/DESIGN.md`).
- Host migration (a host-authoritative heist moving to another machine mid-game).
- A real Steamworks App ID, store integration, achievements or Steam Cloud. Those are M8/M10. This milestone uses Valve's shared test app **480 ("Spacewar")**.
- Text chat.
- Voice on LAN/ENet sessions. Steam Voice needs Steam; LAN voice is a possible follow-up.
- A settings menu. That's M11. Voice options are a key binding and dev flags until then.

## Anti-goals (failure even if it "works")

- **Any team-wide voice channel**: no radio, no "everyone hears everyone", not even during the alarm. Distance is the game: slipping away from the group must be suspicious.
- **Leaking secrets through voice or spectating**:
  - Spectators are heard by **other spectators only**.
  - A speaking indicator is visible only to players **within hearing range**.
  - Nothing reveals a talker through walls beyond what the audio itself carries.
- **A second native dependency we don't control.** GodotSteam is the only new native library.
- **Breaking the project when GodotSteam isn't loaded.** CI, LAN-only contributors and headless runs must keep working. No script may reference the `Steam` singleton by name. Always use `Engine.has_singleton("Steam")` / `Engine.get_singleton("Steam")`.
- **Exposing home IP addresses.** Steam connections always go through the relay. Never connect directly to an IP over Steam.

## Decisions (made by the owner in conversation)

- **Proximity only.** No radio, no team channel.
- **Steam App ID 480 (Spacewar)** for now. The App ID is one constant, and lobbies carry a tag so we only see our own.
- **Late joiners spectate**: a friend who joins mid-heist becomes a spectator until the heist ends.
- **Spectators are muted to players.** Players never hear spectators; spectators can talk to each other.
- **Approach B**: GodotSteam (pinned) plus **our own GDScript `MultiplayerPeerExtension`** over Steam Networking Messages, with **Steam Voice**.
- **Steam Voice has no fallback.** A prototype comes first; if it falls short, keep fixing Steam Voice until it's good enough, even if M6 slips.
- **Steam names**: in Steam games, show each friend's Steam persona name everywhere. LAN/dev games keep "Host" / "Crew N".

## Approaches considered

| | Approach | Trade-off | Decision |
|---|---|---|---|
| A | GodotSteam + the community `SteamMultiplayerPeer` GDExtension + Steam Voice | Least code. But the peer's Godot 4.7.2 support is an **unmerged PR** on a fork: a second native library whose upkeep we don't control, which the roadmap flags as a compatibility risk. | Rejected |
| **B** | GodotSteam + **our own small GDScript peer** over Steam Networking Messages + Steam Voice | About 200 lines we own and unit-test. One native dependency (GodotSteam supports 4.7.2: release 4.22). A GDScript peer is fast enough for 4 players at our packet rates. | **Chosen by the owner** |
| C | Godot mic capture + an Opus GDExtension for voice | Voice would also work on LAN, but it's another native extension, with no built-in noise suppression or echo handling, which is exactly what makes voice hard. | Rejected. Owner: no fallback, fix Steam Voice instead |

## Design

### 1. GodotSteam: version, packaging and start-up

- **Version:** the **GodotSteam GDExtension release that targets Godot 4.7.2**: the 4.22 line, which merged the module and GDExtension code. Pin the exact tag in `docs/DESIGN.md` §7 and in a `GODOTSTEAM_VERSION` note in `addons/godotsteam/VERSION`.
- **Packaging** *(builder's call)*: commit the pinned GDExtension under `addons/godotsteam/` (Windows, Linux, macOS libraries plus the Steam API runtime libraries), with the binaries tracked by **Git LFS**, which is set up since #123. No download step. CI already pulls LFS objects with a cache.
- **`steam_appid.txt`** containing `480` at the project root. It's already gitignored; `tools/setup.sh` writes it, and a dev doesn't need to.
- **`scripts/autoload/steam_service.gd`** (new autoload `SteamService`) owns everything Steam:
  - At start-up: if `Engine.has_singleton("Steam")`, call `steamInitEx(480)`. Record `available: bool` and a reason when unavailable: extension missing, Steam not running, or init failed. Run the Steam callbacks every frame.
  - It's the **only** script that talks to the `Steam` singleton. Gameplay never does.
  - Exposes `available`, `my_steam_id()`, `persona_name(steam_id)`, the lobby functions (§2), voice capture (§6), and signals for lobby events.
  - Every Steam call goes through a small `_steam` object reference, so tests can swap in a **fake** (§7).
- When Steam isn't available, the main menu still shows **LAN Host / Join IP**, plus one line explaining why Steam is off.

### 2. Lobbies and invites

- **Host (Steam):** `createLobby(LOBBY_TYPE_FRIENDS_ONLY, 4)`. Lobby data `game = heist_roulette` and `version = <protocol version>` (§3). Joining is open whenever the lobby isn't full.
- **Join:**
  - From the **Steam overlay** ("Join game" on a friend, or an invite) **while the game is running**: handle `join_requested`. Under app 480, Steam would launch Spacewar rather than our game, so `+connect_lobby` launch handling is coded but can't be tested until a real App ID; testers start the game first.
  - From the **main menu**: friends who are in a Heist Roulette lobby, found by walking the friends list and reading each friend's game-played lobby (`getFriendGamePlayed`), because `requestLobbyList` doesn't return friends-only lobbies. Each lobby's data must match `game = heist_roulette`, and each gets a Join button. *(Builder's call.)*
  - Joining a lobby whose `version` doesn't match ours fails with "Your game version doesn't match the host's".
- **Invite:** a button (staging HUD and pause menu) opens the Steam overlay's invite dialog for our lobby (`activateGameOverlayInviteDialog`).
- **Size:** 4 lobby members in total, **spectators included**.
- **Leaving:** `leaveLobby` on leave, quit or disconnect. When the host leaves, Steam promotes someone to lobby owner, but we don't migrate the game (§4).
- Rich presence (status text in the friends list) is nice to have *(builder's call)*: "In staging", "In a heist", "Spectating".

### 3. Transport: `SteamPeer` (our `MultiplayerPeerExtension`)

- **New `scripts/autoload/steam_peer.gd`** (`class_name SteamPeer extends MultiplayerPeerExtension`). It carries Godot's high-level multiplayer (RPCs, `MultiplayerSynchronizer`, `MultiplayerSpawner`) over **Steam Networking Messages** (`sendMessageToUser` / `receiveMessagesOnChannel`), which always route through Steam Datagram Relay.
- **Topology:** star, as today. Clients connect only to the host, and Godot's SceneMultiplayer relays client-to-client RPCs through the host. The host is peer id **1**.
- **Peer ids:** the host assigns each joining Steam user an id in a **handshake**: client `HELLO {protocol_version}`, then host `WELCOME {peer_id}` or `REJECT {reason}`. Ids are random positive 31-bit ints, like ENet's. The host keeps a `steam_id <-> peer_id` map and sends it to everyone, so names and the "who's talking" mapping work everywhere.
- **Relay only:** turn off direct/ICE routing (Steam networking config), so connections never fall back to a direct IP. *(Builder's call; it's what the "no exposed IP" anti-goal requires.)*
- **Membership check:** the host accepts a `HELLO` only from a Steam user who is a member of its lobby.
- **Transfer modes:**
  - `TRANSFER_MODE_RELIABLE` and `RELIABLE_ORDERED` use the Steam "reliable" send flag, on per-channel Steam channels.
  - `UNRELIABLE` and `UNRELIABLE_ORDERED` use the "unreliable, no Nagle" flag.
  - Godot channels map to Steam channels 1–N. Steam channel 0 is reserved for the handshake and control messages.
- **Packets:** a 4-byte header (from-peer id) before Godot's payload. `_get_packet_peer()` returns it. Max packet 512 KB (Steam's limit), but in practice we send far less.
- **Connection life cycle:**
  - `_get_connection_status()`: CONNECTING until WELCOME, then CONNECTED.
  - `_close()` sends `BYE` and leaves the Steam session.
  - A peer that's been silent for **10 s** (no messages, with keep-alives every 1 s) is dropped, so `peer_disconnected` fires.
  - The host rejects new peers only when the lobby is full or the version mismatches.
- **Protocol version:** one integer constant, `Network.PROTOCOL_VERSION`, bumped whenever RPC signatures or synced properties change. It's checked in the handshake and the lobby data.
- **Polling:** `_poll()` drains the Steam channels every frame. Messages are batched up to 64 per channel per poll.

### 4. `Network` API changes and session rules

- **`Network` stays the only entry point.** It gains:
  - `host_steam()`, which creates a lobby and starts a `SteamPeer` server;
  - `join_steam_lobby(lobby_id)`;
  - `transport: String` (`"enet"` or `"steam"`).

  `host_game` and `join_game` stay ENet.
- **Host leaves = session over.** On a client:
  - **ENet `server_disconnected`, or a Steam BYE from the host:** leave, return to the main menu, and show **"The host ended the game."**
  - **The 10 s silence timeout** (the host crashed or the network dropped): same, but the message reads **"Lost connection to the host."** *(Builder's call.)*
  - **A client drops mid-heist:** the existing rules apply. Roles flag `saboteur_left`, items are dropped, the teller and grabs are released, and restraints clear. It's tested end to end in §7. The dropped player can rejoin the lobby, and joins **as a spectator** (§5) until the heist ends.
- **Late join rule:**
  - Joining during **STAGING or the results screen** makes you a full player.
  - Joining during **CASING or ALARM** makes you a **spectator** (§5).

### 5. Spectators

- **Who:** anyone whose peer connects while the heist state is CASING or ALARM. The host decides, and records them in a synced `spectators: PackedInt32Array` on a new **`Session`** node (`scripts/gameplay/session.gd`, in `main.tscn`).
- **No body:** the host **doesn't spawn a Player** for a spectator. They're invisible, can't be grabbed or seen by guards, and are left out of everything:
  - the roles deal (the saboteur's 3+ rule counts players only);
  - the objectives;
  - the end conditions;
  - the HUD's crew count;
  - the reveal's player list.
- **Becoming a player:** when the heist state next becomes **STAGING** (Play again), the host spawns each spectator at the van and clears the list.
- **View:**
  - Spectators follow a **live player's first-person view**: the camera copies that player's head camera transform.
  - Click or Space cycles to the next player, in peer-id order. Any spawned Player node can be followed, tied, caught or escaped included. There's **no free camera**.
  - A small HUD reads "SPECTATING Crew 214 — click to switch · you can talk to other spectators".
  - A spectator's machine never gets a role card.
- **Results screen:** spectators see the reveal like everyone else. Roles broadcast it to all peers, and that's unchanged.
- **Roles change:** today `roles.gd` sends mid-heist joiners a crew payload with no objective. That's replaced: spectators get **no** role payload.

### 6. Proximity voice (Steam Voice)

- **Prototype first (owner's decision).** Before the full voice build, a minimal spike: capture, send, decompress, play flat, measured between two homes against the **≤ 250 ms** target and judged for clarity. It's a go/no-go checkpoint for *how* to fix things, not *whether*: there's **no fallback**. If the prototype falls short, M6 doesn't finish until Steam Voice is good enough (buffering, sample rate, packet size), even if the milestone slips.
- **New `scripts/gameplay/voice.gd`** (a `Voice` node in `main.tscn`). It's active only when `Network.transport == "steam"` and `SteamService.available`.
- **Capture:**
  - **Push-to-talk on `V`** by default (new input action `voice_talk`); `--open-mic` switches to always-on until settings exist (M11).
  - While talking: `startVoiceRecording`, then `getVoice` every frame. Steam compresses and applies noise suppression and AGC.
  - Compressed chunks go out as **unreliable** RPC packets.
- **Routing (host-relayed, decided by the receiver):**
  - A player's voice goes to **everyone**, players and spectators. The receiver applies distance and walls (spectators from the followed player's head), so routing never needs to know positions.
  - A spectator's voice goes **only to spectators**.
  - **Players drop any voice packet from a spectator**, which enforces the owner's rule twice: the sender's routing **and** the receiver's check.
  - Spectators hearing the crew is intended (agreed in conversation). They can't talk back in-game, so even a dropped player who rejoins as a spectator can't pass anything on through the game.
- **Playback (players):**
  - Each remote player's Player node gets an `AudioStreamPlayer3D` at head height with an `AudioStreamGenerator` (16-bit mono, at Steam's optimal sample rate).
  - Received chunks go through `decompressVoice`, then a **jitter buffer** that starts playback after **~80 ms** of audio is queued and pads gaps with silence. That fixes the choppy playback GodotSteam's example reports.
- **Distance:**
  - Full volume within **3 m**, linear falloff to silence at **20 m**, using `AudioStreamPlayer3D` `unit_size`, `max_distance` and `attenuation_model`.
  - *(Builder's call:* pick the attenuation model that best matches "clear at 3 m, gone at 20 m", and keep the numbers as named constants.)
- **Walls:**
  - Every 0.1 s, a raycast (mask 1) from the listener's head to the speaker's head.
  - If it's blocked, the player's `attenuation_filter_cutoff_hz` drops to **~1200 Hz** and volume to **−6 dB** (muffled, still audible), smoothed over 0.15 s.
- **Listener:** for a player, their own head camera. For a spectator, the followed player's head, so spectators hear what that player hears.
- **Spectator playback:**
  - Spectators hear **players** through the same 3D players and wall checks, listening from the followed player's head.
  - They hear **other spectators** flat (2D, no proximity).
  - Players never play spectator voice.
- **Speaking indicator:** a small speaker icon (`Sprite3D`/`Label3D`) above a talking player's head, shown only to listeners **within 20 m**. It's hidden through walls *(builder's call: only the audio carries through walls)*.
- **Per-player mute:** a mute toggle per player in the pause menu, local only. It persists for the session.
- **Tied, held and guard-caught players** talk and are heard normally. The saboteur spec relies on this.
- **Voice works in every state** (staging, heist, results), under the same rules.
- **Latency:** with `--log`, print the mouth-to-ear estimate. The sender timestamps each chunk, and the receiver logs `now - timestamp + jitter buffer` against Steam's clock. The PR reports it measured between two homes. **Target ≤ 250 ms.**

### 6b. Names (owner's decision: Steam names)

- In Steam games, every place that names a player shows their **Steam persona name**:
  - nameplates over heads;
  - the HUD crew line and the role card;
  - the results and reveal screen ("The saboteur was: <name>");
  - the spectator HUD ("SPECTATING <name>");
  - the pause-menu mute list.
- LAN/ENet games keep "Host" / "Crew N".
- **One source of truth:** a new `Network.display_name(peer_id) -> String`. It returns the persona name from the host-shared `steam_id <-> peer_id` map when on Steam, and the old "Host" / "Crew N" rule otherwise.
  - `player.gd`'s `display_name()` / `name_for()` and every UI call site switch to it.
  - A peer that left (e.g. a saboteur who left the game) is still named from the map, which the host keeps until the heist ends.
- Names are cut to 16 characters with an ellipsis, so long names don't break layouts. *(Builder's call.)*

### 7. Testing without Steam (CI)

- **`tests/unit/fake_steam.gd`:** an in-memory stand-in for the parts of the `Steam` API we use:
  - lobby create, join and data, and the friends-lobby list;
  - `sendMessageToUser` / `receiveMessagesOnChannel` with per-user queues;
  - voice functions that return canned buffers.

  `SteamService` and `SteamPeer` take it in tests.
- **GUT tests:**
  - **Two `SteamPeer`s over `FakeSteam`:** handshake, peer id assignment, reliable and unreliable delivery, packet peer ids, version-mismatch reject, timeout disconnect, and BYE.
  - **Lobby logic:** the version tag filter, a full lobby, friends-only.
  - **Spectator rules:** who becomes a spectator per heist state; spectators are excluded from the roles deal, end conditions and crew count; they become players at STAGING.
  - **Voice routing rules (pure functions):** player to everyone, spectator to spectators only, players drop spectator voice; gain for distance and occlusion.
  - **Client drop end to end:** a headless ENet run with a dev script (host plus 2 clients, one quits mid-heist), checking that roles, items, the teller and restraints recover.
  - **Host-leave message.**
- **Smoke test** unchanged (ENet).
- **A new headless check of spectators over ENet**, since the spectator logic doesn't depend on the transport: host `--start-heist`, then a client joins and must log `spectating` and have no Player node.
- **Manual "two homes" checklist**, in the PR for the Steam transport. Both testers **run from source**: the repo plus `tools/setup.sh`, with Steam running. Exported builds come with the M10 demo task. *(Builder's call.)*
  1. Host in home A; a friend in home B joins via the overlay.
  2. Play a heist.
  3. Measure ping and voice latency.
  4. Host quits: the friend sees the message.
  5. A third friend joins mid-heist and spectates.

### 8. Dev flags (in `Network.parse_dev_args()` with tests, plus the CLAUDE.md and README tables)

- `--steam`: use the Steam transport for `--host`. Clients use `--join-lobby=<id>`, and the host prints the lobby id.
- `--open-mic`: voice is always on (no push-to-talk).
- The existing `--net-delay=MS` keeps working for movement interpolation tests.

## Suggested task split (for the plan)

| # | Task | Depends on | Existing issue |
|---|---|---|---|
| 1 | GodotSteam pinned in `addons/` via LFS + `SteamService` autoload (init, availability, menu line) + `FakeSteam` | — | part of #61 |
| 2 | `SteamPeer` transport + handshake + tests over `FakeSteam` | 1 (stub OK) | #61 |
| 3 | Lobbies, invites, overlay join, friends-lobby list, `Network.host_steam/join_steam_lobby`, `--steam` | 1, 2 | #61 |
| 4 | Session rules: host-leave message, client-drop end-to-end tests, `Session` node + spectators (no body, follow cam, excluded from rules, promoted at staging), roles change | — (works over ENet) | #63 |
| 5a | Steam Voice prototype: capture, send, play flat, measure latency between two homes (go/no-go for *how*, not whether) | 1, 3 | part of #62 |
| 5b | Proximity voice: PTT, routing, jitter buffer, 3D playback, walls, indicator, mute, latency log | 5a (4 for spectator routing; stub OK) | #62 |
| 6 | Steam names: `Network.display_name()` everywhere a player is named | 3 (stub OK: falls back to "Crew N") | new |
| 7 | Two-homes playtest + docs (DESIGN §7, README, CLAUDE.md flags) | 3, 4, 5, 6 | new |

Tasks 1, 4 can start in parallel. Task 2 can start against `FakeSteam` once task 1's interface is written.

## Left to the builder

- The exact GodotSteam tag and its file list in `addons/godotsteam/`.
- Attenuation model and curve details (within 3 m full, 20 m silent), the occlusion cutoff and smoothing.
- Lobby list and spectator HUD layout, following the `scripts/ui/*.gd` code-built style.
- Rich presence strings.
- Whether `SteamPeer` batches several Godot packets per Steam message (only if profiling shows a need).

## Open questions (not blocking M6)

- A real App ID: owner's call, needed before M10 (store page, demo).
- LAN voice, if playtests show demand. It would need a different capture/codec path; the owner chose no fallback for M6.
