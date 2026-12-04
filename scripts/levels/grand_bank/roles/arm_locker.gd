class_name GBArmLocker
extends RefCounted
## The armoury (vault routes, #508; spec section 3c, ARM): the cuff keys on a
## hook by the key cabinet (key `cuff_keys`: GBKeyLocks opens the Clink's door
## with them, quietly), and the spare radio on the bench: a tool-like item
## (GBSiteTool, one hand) whose carrier hears the guards' callouts as captions
## with the guard's room, "Guard, Server room: checking a noise". Only the
## carrier: the host sends each line to that peer.

## The hook and the radio (unmirrored).
const HOOK := Vector3(21.6, 3.7 + 1.4, -37.7)
const RADIO := Vector3(21.3, 3.7, -35.8)
const BENCH_H := 0.0
## Where a guard off the plan is (the street, the lanes).
const OUTSIDE_TEXT := "the street"
## Host: how often the guards are checked for a new callout (s).
const POLL := 0.25
## Callouts (translation keys), by what a guard just started doing.
const NOISE_TEXT := "checking a noise"
const SPOTTED_TEXT := "I've got eyes on someone!"
const SEARCH_TEXT := "lost them, searching the area"
const WARN_TEXT := "warning someone off"
const LINE_TEXT := "Guard, %s: %s"


static func build(lvl: GrandBankLevel) -> void:
	var k := KeyHook.new()
	k.key_id = "cuff_keys"
	k.keyring = lvl.keyring
	lvl._add_scripted_obstacle(k, "key_cuffs", "KeyHook", HOOK, Vector3(0.3, 0.3, 0.3), Color(0.85, 0.75, 0.3))
	var radio := Radio.new()
	GBSiteTool.place(lvl, "spare_radio", "SpareRadio", RADIO, BENCH_H, GBSiteTool.PICKUP_TIME, radio)
	radio.lvl = lvl


## The caption line for guard `g` (level space) and callout `call`, packed for I18n.show.
static func line_for(lvl: Level, g: Node3D, call: String) -> String:
	var p := lvl._m(lvl.to_local(g.global_position))
	var k := GBDistricts.storey_of(p.y)
	var code := GrandBankRooms.room_at(k, p.x, p.z)
	var room := OUTSIDE_TEXT
	for r in GrandBankRooms.rooms_on(k):
		if r.code == code:
			room = r.name
	return I18n.pack(LINE_TEXT, [room, call])


## The radio: a site tool that relays the guards' callouts to its carrier.
class Radio extends GBSiteTool:
	var lvl: GrandBankLevel
	var _was := {}  # guard -> [investigating, alerted, searching]
	var _acc := 0.0
	var _hooked := false
	## For tests: the last line the host relayed.
	var last_relayed := ""

	func display_name() -> String:
		return I18n.t("Spare radio")

	func reset() -> void:
		super.reset()
		_was.clear()

	func _physics_process(delta: float) -> void:
		super._physics_process(delta)
		if heist == null or lvl == null or not multiplayer.is_server():
			return
		if not _hooked:
			_hooked = true
			heist.heist_event.connect(_on_event)
		_acc += delta
		if _acc < POLL:
			return
		_acc = 0.0
		for g in lvl.guards:
			if not is_instance_valid(g):
				continue
			var now := [g.get("_investigate_point") != null, g.get("alerted") == true, g.get("searching") == true]
			var was: Array = _was.get(g, [false, false, false])
			_was[g] = now
			if carried_by == 0:
				continue
			if now[1] and not was[1]:
				relay(GBArmLocker.line_for(lvl, g, SPOTTED_TEXT))
			elif now[2] and not was[2]:
				relay(GBArmLocker.line_for(lvl, g, SEARCH_TEXT))
			elif now[0] and not was[0]:
				relay(GBArmLocker.line_for(lvl, g, NOISE_TEXT))

	func _on_event(kind: String, data: Dictionary) -> void:
		if kind != "guard_warning" or carried_by == 0 or lvl == null:
			return
		var g = lvl.get_node_or_null(NodePath(str(data.get("guard", ""))))
		if g == null:
			for n in lvl.guards:
				if is_instance_valid(n) and str(n.name) == str(data.get("guard", "")):
					g = n
		if g != null:
			relay(GBArmLocker.line_for(lvl, g, WARN_TEXT))

	## Host: send packed line `packed` to whoever carries the radio.
	func relay(packed: String) -> void:
		last_relayed = packed
		if carried_by == multiplayer.get_unique_id():
			_hear(packed)
		elif multiplayer.multiplayer_peer != null and carried_by in multiplayer.get_peers():
			_hear.rpc_id(carried_by, packed)


	@rpc("authority", "call_remote", "reliable")
	func _hear(packed: String) -> void:
		var c := get_tree().get_first_node_in_group("captions") if is_inside_tree() else null
		if c != null:
			c.add_line(I18n.show(packed))
