# Client RPC audit (K15)

> 2026-11-29, issue #253. Every `@rpc("any_peer")` function: what a client sends, and what the host checks before acting. **Update this table when you add a client-callable RPC.**

All of them share these properties:

- **Sender identity comes from the network** (`multiplayer.get_remote_sender_id()`, through each script's `_sender()`). A client can't claim to be someone else. `Network.bot_sender` is only set by the host itself, for tutorial bots.
- **The host re-derives what's allowed from its own state.** It calls `get_interaction`, `get_takedown`, `get_take` or `can_act` again, rather than trusting what the client thought it was offered.
- **Spectators and players who left have no body** (`get_player()` is null), so body-based requests do nothing.

| RPC | Client sends | Host checks |
|---|---|---|
| `heist.request_interact(target)` | a target id | the offer for that sender; flat range ≤ `INTERACT_RANGE` + 1; **a host-timed hold** (`hold_ok`) |
| `heist.request_hold_start(target)` | the target a hold began on (K15) | records sender + time (`HoldGate`); target length ≤ 128 |
| `heist.request_mask_up()` | — | heist active; sender is in `unmasked_ids` |
| `heist.request_drop()` | — | the sender's own carried item or drag only |
| `heist.request_take(from)` / `request_take_target(target)` | a peer id / target | `get_take` offer; both bodies within `INTERACT_RANGE` |
| `heist.request_throw()` | — | heist active; `can_act`; the sender's own carried item |
| `heist._level_built(id)` | a level id | `id == level_id`, so stale acks are ignored |
| `obstacle.request_interact(target)` | a target id | the offer; range ≤ `INTERACT_RANGE` + 1; **host-timed hold** |
| `job.request_interact(target)` | `"job"` | the offer (action jobs, within `ACTION_RANGE`); **host-timed hold** |
| `jammer.request_interact(target)` | `camera:<name>` | the camera exists; eye within range + slack; no wall between; **host-timed hold**; then charge and cooldown in `_jam` |
| `hostages.request_interact(target)` | `civ:<name>` | the clone offer; `CLONE_RANGE`; **host-timed hold** |
| `planning.request_interact(target)` | a sign id | the offer, **and sender is the host** |
| `hostages / teller / restraints .request_action_start(kind, id)` | a hold kind | the kind must match the host's own offer; reach; the action is **timed on the host** and re-checked every tick |
| `takedowns / weapons .request_action_start(target)` | a target | `get_takedown` for that sender; **timed on the host**, re-checked every tick; cooldowns and charges on the host |
| `… .request_action_end()` | — | ends only the sender's own action |
| `restraints.request_struggle_tap()` | — | the sender is held; **at most 15 counted taps per second** (K15) |
| `restraints.request_interact` | — | does nothing |
| `tutorial.request_skip()` | — | `can_skip` (shown after `SKIP_AFTER`) |

## Host-timed holds (K15)

"Hold E" is timed on the player's own machine (`player.gd`), which then sends `request_interact`. Before K15, a modded client could send that at once and crack the vault, pick a lock or cut a gate instantly.

How it works now:
- The client also sends `request_hold_start(target)` the moment a hold begins.
- The host (`HoldGate`, `heist.hold_ok`) only accepts the finished request when at least the hold's `time` has passed since that start, minus `HoldGate.SLACK` (0.35 s) for jitter.
- One start allows one use.
- The host's own player and tutorial bots aren't timed: the host is the authority anyway, and the scripted dev runs rely on it.

**Cost:** jitter worse than 0.35 s between the two messages can refuse an honest hold. The player simply holds again.

**Verified:**
- `test_rpc_validation.gd`;
- a two-instance run (a host plus a joined client). The client's instant `request_interact("office_door")` was refused (the door stayed shut), and a hold reported with `request_hold_start` was accepted after `DOOR_BREAK_TIME` ("office door broken open").

## Not covered (follow-up)

**Movement is owner-authoritative by design** (`player.gd`): each peer sends its own position. Range checks therefore trust the client's reported position, and a modded client could teleport next to its target or move faster than allowed. A host-side speed and teleport sanity check (as `Footsteps.TELEPORT` already does for noise) would close it. That's a separate change to the movement model.
