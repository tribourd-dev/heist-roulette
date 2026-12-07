class_name PuzzleHost
extends Node
## The host's half of the tool puzzles (#628, spec #627), a child of the heist
## on every peer (so its RPCs line up).
##
## - A player opening a puzzle panel reports it (request_open): the host checks
##   the offer really is that puzzle and in reach, notes when and where, and
##   marks them as working there for everyone (`working`, synced). A refused
##   opening is answered (open_refused), so the panel closes at once.
## - The solve (interact_ok -> solve_ok) needs the puzzle open at that target
##   for its minimum (ToolPuzzles.MIN), added up over every opening, judged by
##   the host's clock; and the player still within HoldGate.MOVE_LIMIT of where
##   this opening began. Reopening never resets the sum nor gives the jitter
##   slack again; a solve or Play again clears it. Steps the client reports
##   only animate the worker's mark: the host never trusts a step count.
## - Mistakes (request_mistake) are taken only from a player with an open
##   puzzle at that target, at most MISTAKES_PER_SECOND a second; the target's
##   provider applies the cost (`puzzle_mistake(peer, puzzle, kind)`), and every
##   peer sees the effect at the prop (show_fx).
## - Scripted actors (dev runs, bots, the host's own player) are exempt, as
##   from HoldGate today. A modded client still has to keep a puzzle "open"
##   for its minimum at the prop: the floor is the puzzle's minimum, not the
##   old hold's (accepted for a co-op party game, the spec's trust section).

const PlayerScript := preload("res://scripts/gameplay/player.gd")
const NetUtil := preload("res://scripts/net_util.gd")

var heist: Node

## Synced: peer -> {"target": id, "pos": Vector3 (the prop), "ticks": inputs}.
var working := {}

var _open := {}  # host: peer -> {"target", "puzzle", "t", "pos" (the player's)}
var _spent := {}  # host: "peer|target|puzzle|rev" -> seconds open over earlier openings (#633: the phone's three puzzles apart)
var _mistakes := {}  # host: peer -> [times]
## How often the host drops stale openings (s).
const SWEEP_EVERY := 0.25
var _sweep_t := 0.0
var _marks := {}  # every peer: peer -> [mark node, ticks seen]
## The laptop's sticky notes (#630; every peer builds its own, the same).
var sticky_notes: StickyNotes


func _ready() -> void:
	NetUtil.add_sync(self, [".:working"])
	sticky_notes = StickyNotes.new()  # the laptop's password on a wall nearby (#630)
	sticky_notes.name = "StickyNotes"
	sticky_notes.heist = heist
	add_child(sticky_notes)


func reset() -> void:
	_open.clear()
	_spent.clear()
	_mistakes.clear()
	working = {}


## Host: `peer` left (or Play again): their openings go.
func forget(peer: int) -> void:
	_close(peer)
	for k in _spent.keys():
		if str(k).begins_with("%d|" % peer):
			_spent.erase(k)


## Host: seconds `peer` has had `target`'s puzzle open, this opening included.
func spent(peer: int, target: String) -> float:
	var o: Dictionary = _open.get(peer, {})
	if not o.is_empty() and o.target == target:
		return float(_spent.get(o.key, 0.0)) + _now() - float(o.t)
	var total := 0.0
	for k in _spent:
		if str(k).begins_with("%d|%s|" % [peer, target]):
			total += float(_spent[k])
	return total


static func _key(peer: int, target: String, puzzle: String, rev: int) -> String:
	return "%d|%s|%s|%d" % [peer, target, puzzle, rev]


## Is `peer` playing puzzles as plain holds (public in their profile)?
func hold_instead(peer: int) -> bool:
	var p = heist.get_player(peer) if heist != null else null
	var prof = p.get("public_profile") if p != null else null
	return prof is Dictionary and bool(prof.get("hold_instead", false))


## Host: may `peer`'s solve of `target` stand? Open there now, long enough in
## all, not walked off. A passing check ends the puzzle (its time is used up).
func solve_ok(peer: int, target: String) -> bool:
	var o: Dictionary = _open.get(peer, {})
	if o.is_empty() or o.target != target or not _can_work(peer):
		return false
	if not ToolPuzzles.solve_ok(str(o.puzzle), spent(peer, target)):
		return false
	var p = heist.get_player(peer)
	if p == null:
		return false
	var from: Vector3 = o.pos
	if Vector2(p.global_position.x - from.x, p.global_position.z - from.z).length() > HoldGate.MOVE_LIMIT:
		return false
	_spent.erase(o.key)
	_close(peer, false)
	return true


# --- Requests (any peer -> host) ------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func request_open(target: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := _sender()
	if not open_for(sender, target) and sender != multiplayer.get_unique_id():
		open_refused.rpc_id(sender, target)


@rpc("any_peer", "call_local", "reliable")
func request_step(target: String, _steps: int) -> void:
	if multiplayer.is_server():
		step_for(_sender(), target)


## Host: `sender` reports a step at `target`: a pop on the worker's mark (never
## believed as progress), and the pump's first squeeze for a lemon (#632).
func step_for(sender: int, target: String) -> void:
	if _open.get(sender, {}).get("target", "") != target:
		return
	_tick(sender)
	_first_squeeze(sender, target)


## Host: the cutters' lemon squeaks on the first squeeze of each opening (a
## bite or a squeak reported; the phone's first snip, #633), not on opening the
## panel (#632 review).
func _first_squeeze(sender: int, target: String) -> void:
	var o: Dictionary = _open.get(sender, {})
	if o.get("lemon_wait", false):
		o.lemon_wait = false
		if heist.get("_lemons") != null:
			heist._lemons.on_hold_start(sender, target)


@rpc("any_peer", "call_local", "reliable")
func request_mistake(target: String, kind: String) -> void:
	if multiplayer.is_server():
		mistake_for(_sender(), target, kind)


@rpc("any_peer", "call_local", "reliable")
func request_close(target: String) -> void:
	if multiplayer.is_server():
		close_for(_sender(), target)


## Host -> a client: your opening of `target` was refused (out of reach,
## nothing there to puzzle over any more, a spectator...).
@rpc("authority", "call_remote", "reliable")
func open_refused(target: String) -> void:
	for panel in get_tree().get_nodes_in_group("puzzle_panels"):
		if panel.has_method("refused"):
			panel.refused(target)


## Host -> a client: your solve of `target` was accepted: close the panel
## (the target may still offer the same puzzle, like the panel's cameras back
## on, #630).
@rpc("authority", "call_remote", "reliable")
func solve_accepted(target: String) -> void:
	for panel in get_tree().get_nodes_in_group("puzzle_panels"):
		if panel.has_method("accepted"):
			panel.accepted(target)


## Host -> a client: someone else solved `target` (#630 review: two players
## at the panel would switch the cameras off and straight back on).
@rpc("authority", "call_remote", "reliable")
func solved_by_other(target: String) -> void:
	for panel in get_tree().get_nodes_in_group("puzzle_panels"):
		if panel.has_method("taken"):
			panel.taken(target)


## Host: tell `peer` their solve of `target` went through, and end everyone
## else's opening there (their time and progress were for what it was before).
func tell_solved(peer: int, target: String) -> void:
	_say(peer, target, true)
	for other in _open.keys():
		if other != peer and str(_open[other].target) == target:
			_spent.erase(_open[other].key)
			_close(other, false)
			_say(other, target, false)


func _say(peer: int, target: String, mine: bool) -> void:
	if peer == multiplayer.get_unique_id():
		if mine:
			solve_accepted(target)
		else:
			solved_by_other(target)
	elif is_inside_tree() and peer in multiplayer.get_peers():
		if mine:
			solve_accepted.rpc_id(peer, target)
		else:
			solved_by_other.rpc_id(peer, target)


## Host: `sender` opened the puzzle on `target`. False if refused.
func open_for(sender: int, target: String) -> bool:
	if heist == null or target.length() > 128 or not heist.move_ok(sender) or not _can_work(sender):
		return false
	var found := _offer(target, sender)
	if found.is_empty() or not ToolPuzzles.is_puzzle(found.info):
		return false
	var p = heist.get_player(sender)
	var at = _prop_position(found.provider, target)
	if p == null or at == null:
		return false
	if found.provider.has_method("puzzle_reach_ok"):
		if not found.provider.puzzle_reach_ok(sender, target):
			return false  # its own reach: the jammer's cameras, 8 m off, no wall between (#636)
	elif Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() > heist.INTERACT_RANGE + 1.0:
		return false
	_close(sender)  # one puzzle at a time: an earlier opening's time is banked
	_open[sender] = {"target": target, "puzzle": str(found.info.puzzle), "t": _now(), "pos": p.global_position,
		"key": _key(sender, target, str(found.info.puzzle), int(found.info.get("rev", 0))),
		"lemon_wait": str(found.info.puzzle) in ToolPuzzles.LEMON_ON_STEP}  # the cutters' lemon waits for the first squeeze or snip
	if heist.get("_lemons") != null and str(found.info.puzzle) not in ToolPuzzles.LEMON_ON_STEP:
		heist._lemons.on_hold_start(sender, target)  # a lemon blue-screens or squeaks (#336)
	var w := working.duplicate()
	w[sender] = {"target": target, "pos": at, "ticks": 0}
	working = w
	return true


## Host: `sender` fumbled at `target`. True if the cost was paid.
func mistake_for(sender: int, target: String, kind: String) -> bool:
	if kind.length() > 32:
		return false
	var o: Dictionary = _open.get(sender, {})
	if o.is_empty() or o.target != target:
		return false  # no open puzzle there: nobody makes sparks fly on demand
	if not ToolPuzzles.mistake_ok(_mistakes.get_or_add(sender, []), _now()):
		return false
	var found := _offer(target, sender)
	if found.is_empty() or str(found.info.get("puzzle", "")) != str(o.puzzle):
		return false  # the tool dropped, the target changed: no fumbles from it (#631 review)
	var p = heist.get_player(sender)
	var from: Vector3 = o.pos
	if p == null or Vector2(p.global_position.x - from.x, p.global_position.z - from.z).length() > HoldGate.MOVE_LIMIT:
		return false  # walked off with it "open": no noises on demand from across the room
	_first_squeeze(sender, target)  # a squeak is a squeeze too, a wrong snip a snip
	if str(o.puzzle) == "pins" and kind == "boing":
		_pin_boing(sender)  # the same on every door, whoever offers it (#629)
	elif str(o.puzzle) == "password" and kind == "beep":
		heist.heist_event.emit("laptop_beep", {"by": sender})  # a wrong password: a beep, no noise (#630)
	elif found.provider.has_method("puzzle_mistake"):
		found.provider.puzzle_mistake(sender, str(o.puzzle), kind)
	else:
		return false
	_tick(sender)
	var at = _prop_position(found.provider, target)
	if at != null and is_inside_tree():
		show_fx.rpc(kind, at)
	return true


## Host: a lockpick pin pushed too far (#629): no noise, but it counts as a
## missed pin for a lemon set (it snaps on the third, #336).
func _pin_boing(peer: int) -> void:
	heist.heist_event.emit("pin_boing", {"by": peer})
	var lemons = heist.get_lemons() if heist.has_method("get_lemons") else null
	if lemons != null:
		lemons.miss(peer)


## Host: `sender` closed the panel on `target`.
func close_for(sender: int, target: String) -> void:
	if _open.get(sender, {}).get("target", "") == target:
		_close(sender)


## End `peer`'s opening; its time counts towards the next (`bank`).
func _close(peer: int, bank := true) -> void:
	var o: Dictionary = _open.get(peer, {})
	if not o.is_empty() and bank:
		_spent[o.key] = float(_spent.get(o.key, 0.0)) + _now() - float(o.t)
	_open.erase(peer)  # its mistakes stay counted: reopening is no way round the cap (#638 review)
	if working.has(peer):
		var w := working.duplicate()
		w.erase(peer)
		working = w


## Host clock (tests move openings back in time through `_open[peer].t`).
func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _sender() -> int:
	var s := multiplayer.get_remote_sender_id()
	return s if s != 0 else multiplayer.get_unique_id()


func _tick(peer: int) -> void:
	if working.has(peer):
		var w := working.duplicate(true)
		w[peer].ticks = int(w[peer].ticks) + 1
		working = w


## The provider and offer `peer` gets for `target`, as the player picks it.
func _offer(target: String, peer: int) -> Dictionary:
	var providers := PlayerScript.order_providers(get_tree().get_nodes_in_group("interaction_providers"))
	var answers: Array[Dictionary] = []
	for p in providers:
		answers.append(p.get_interaction(target, peer))
	var i := PlayerScript.pick_provider(answers)
	return {} if i < 0 else {"provider": providers[i], "info": answers[i]}


## Where the puzzle's prop is: an obstacle is its own node; the heist knows the rest.
func _prop_position(provider: Node, target: String):
	if provider.has_method("puzzle_position"):
		return provider.puzzle_position(target)  # the jammer: the camera it's aimed at (#636)
	if provider is Node3D and provider != heist:
		return (provider as Node3D).global_position
	return heist.target_position(target)


# --- Every peer: what the others see ---------------------------------------------

## A fumble's effect at the prop (a spark for now; placeholder drawn in code).
@rpc("authority", "call_local", "reliable")
func show_fx(kind: String, at: Vector3) -> void:
	if not is_inside_tree():
		return
	var flash := OmniLight3D.new()
	flash.light_color = Color(0.6, 0.8, 1.0) if kind == "spark" else Color(1.0, 0.8, 0.4)
	flash.light_energy = 3.0
	flash.omni_range = 2.5
	add_child(flash)
	flash.global_position = at + Vector3(0, 0.2, 0)
	var t := create_tween()
	t.tween_property(flash, "light_energy", 0.0, 0.25)
	t.tween_callback(flash.queue_free)


## May `peer` work at a puzzle: not caught, tied, held, punched or knocked
## flat (a client's panel closes then too; a modded one's might not, #638 review).
func _can_work(peer: int) -> bool:
	return not heist.has_method("can_act_unmasked") or heist.can_act_unmasked(peer)


## Host, a few times a second: openings whose worker was caught, or whose
## target no longer offers that puzzle (opened another way, the cameras back
## on), end without banking their time; their marks go too (#638 review: a
## solve sent just before the door was kicked in left a mark bobbing there).
func _sweep() -> void:
	for peer in _open.keys():
		var o: Dictionary = _open[peer]
		var found := _offer(str(o.target), peer)
		if not _can_work(peer) or found.is_empty() or str(found.info.get("puzzle", "")) != str(o.puzzle):
			_spent.erase(o.key)
			_close(peer, false)


## Every peer: a placeholder at each prop someone is working on, bobbing, with
## a little pop per input (the held tool's "working" pose waits for rigs).
func _process(delta: float) -> void:
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server() and not _open.is_empty() and heist != null:
		_sweep_t -= delta
		if _sweep_t <= 0.0:
			_sweep_t = SWEEP_EVERY
			_sweep()
	for peer in _marks.keys():
		if not working.has(peer):
			(_marks[peer][0] as Node).queue_free()
			_marks.erase(peer)
	for peer in working:
		var w: Dictionary = working[peer]
		if not _marks.has(peer):
			var m := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.08, 0.08, 0.08)
			m.mesh = box
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.95, 0.8, 0.3)
			mat.emission_enabled = true
			mat.emission = Color(0.4, 0.3, 0.05)
			m.material_override = mat
			add_child(m)
			_marks[peer] = [m, int(w.ticks)]
		var mark: MeshInstance3D = _marks[peer][0]
		var t := Time.get_ticks_msec() / 1000.0
		mark.global_position = (w.pos as Vector3) + Vector3(0, 0.15 + 0.03 * sin(t * 9.0), 0)
		if int(w.ticks) != int(_marks[peer][1]):
			_marks[peer][1] = int(w.ticks)
			mark.scale = Vector3.ONE * 1.8
		mark.scale = mark.scale.lerp(Vector3.ONE, 0.2)
