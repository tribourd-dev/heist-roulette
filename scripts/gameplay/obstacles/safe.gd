class_name Safe
extends Obstacle
## A safe (the bank manager's, the jewellers'...). It is cracked by ear, with
## no tool: hold E to listen to the dial and catch its tumblers on the timing
## gauge, while the rest of the crew keeps quiet (SafeEar has the rules). The
## drill doesn't touch it: too thick. The dirty way in is the manager (a
## keyholder, teller.gd), who opens it when escorted here: open_by_keyholder().

## What a keyholder's prompts call it ("bring them to the safe").
var lock_name := "safe"


func _offer(peer: int) -> Dictionary:
	var ear := _ear()
	return ear.offer(self, peer) if ear else {}


## Host: scripted actors only (dev runs, tutorial bots: nobody at a screen to
## catch the clicks). Players crack it through SafeEar's host-timed hold.
func _use(peer: int) -> void:
	var heat = heist.get_drill_heat() if heist.has_method("get_drill_heat") else null
	if heat and heat.scripted(peer):
		cracked(peer)


## Host (SafeEar): the last tumbler dropped.
func cracked(by: int) -> void:
	if open:
		return
	print("[heist] safe cracked by ear")
	how = "safe_cracked"
	heist.heist_event.emit("safe_cracked", {"by": by})
	_open()


## Host: the keyholder opened it for `by`.
func open_by_keyholder(by: int) -> void:
	if not multiplayer.is_server() or open or not heist.is_active():
		return
	print("[heist] the manager opened the safe")
	how = "safe_keyholder"
	heist.heist_event.emit("safe_opened_by_keyholder", {"by": by})
	_open()


## Host: can someone standing at `pos` reach the dial?
func in_reach(pos: Vector3) -> bool:
	return _in_range(pos)


# --- The host-timed hold, passed on to SafeEar --------------------------------------

@rpc("any_peer", "call_local", "reliable")
func request_action_start(kind: String, _target_id: int) -> void:
	var ear := _ear()
	if multiplayer.is_server() and ear and kind.get_slice(":", 1) == interact_id:
		ear.start(_sender(), kind)


@rpc("any_peer", "call_local", "reliable")
func request_action_end() -> void:
	var ear := _ear()
	if multiplayer.is_server() and ear:
		ear.stop(_sender())


## The listener turns the dial by hand (#637): sent once as the listening starts.
@rpc("any_peer", "call_local", "reliable")
func request_dial_by_hand() -> void:
	var ear := _ear()
	if multiplayer.is_server() and ear:
		ear.by_hand(_sender())


## The listener is turning the dial `dir` (1 right, -1 left), a few times a second.
@rpc("any_peer", "call_local", "unreliable_ordered")
func request_dial_turn(dir: int) -> void:
	var ear := _ear()
	if multiplayer.is_server() and ear:
		ear.turn(_sender(), dir)


## The listener pressed at a click (`hit`: in the gold on their screen).
@rpc("any_peer", "call_local", "reliable")
func request_knot(hit: bool) -> void:
	var ear := _ear()
	if multiplayer.is_server() and ear:
		ear.press(_sender(), hit)


func hold_status(peer: int) -> Dictionary:
	var ear := _ear()
	return ear.hold_status(peer) if ear else {}


func _ear() -> SafeEar:
	return heist.get_safe_ear() if heist != null and heist.has_method("get_safe_ear") else null


## Every peer: open, it stands with its door swung wide instead of vanishing
## (ObstacleLooks, #118).
func _process(delta: float) -> void:
	super(delta)
	if not open and not has_node("Looks"):  # i18n-ignore (a node name)
		return  # shut and never opened: nothing to draw
	ObstacleLooks.update(self, how, open, ObstacleLooks.box_size(self, Vector3(1.6, 1.2, 1.0)))
