class_name LootLift
extends Node3D
## A lift that carries loot, never people (Grand Bank stage 2, #352; spec
## section 8, "_add_hoist"): the cash hoist (B2 bullion passage, B1 counting
## room, G car bay: 12 s a storey, the cart and its bars ride it) and the
## dumbwaiter (B1 cold store, the kitchen, the first floor, executive dining:
## 8 s a storey, one bag at a time).
##
## Its panels (LiftPanel) at each stop: call it here, put a bag in, send it
## on. It goes without you. A bell where it arrives (BELL_RADIUS: anyone can
## hear it, and anyone on any storey can call it away). The hoist's car is a
## real platform (`physical`): with it away, the shaft's rungs are a climb; it
## won't leave with a player standing on it.
##
## Host-authoritative and host-moved: `car_y` and `target` are synced, and the
## loot it carries is moved with it on the host (each bag's position is synced).
## Spec risk 6: loot only, so no moving-platform netcode for players.

const NetUtil := preload("res://scripts/net_util.gd")

const BELL_RADIUS := 9.0
## A loot bag's centre over the floor it lies on (carryable.gd's).
const REST_HEIGHT := 0.25

## Floor heights of the stops, bottom first (level space).
var stops: Array[float] = []
## What the panels call each stop (translated where shown).
var stop_names: Array[String] = []
## Seconds per storey (Storey.HEIGHT).
var per_storey := 12.0
## How many bags (the cart counts as one, with its bars).
var capacity := 6
## A real platform players see and walk onto (the hoist), or a car hidden in
## its column (the dumbwaiter).
var physical := true
## The car's footprint (level space, mirrored) at floor level, and its size.
var center := Vector3.ZERO
var size := Vector2(1.8, 1.8)
## For a hidden car: where a bag comes out at each stop (level space, mirrored).
var out_spots: Array[Vector3] = []
## What it's called in prompts and logs: "hoist" or "dumbwaiter".
var lift_name := "hoist"
## What players call it (translated by the level when it builds it).
var label := "hoist"  # i18n-ignore (always set, translated, by GBLayers)
## The level's bullion cart (it rides the hoist), or null.
var cart: Node3D
var heist: Node
## The stop it waits at when a heist starts.
var home_stop := 0

# Synced
var car_y := 0.0
var target := 0
var moving := false
## Bag names in a hidden car (the dumbwaiter).
var inside := PackedStringArray()

var _platform: StaticBody3D
var _sheave: Node3D
var _deck: MeshInstance3D
var _arrival := 0.0
var _last_moving := false
var _latches: Array[Node3D] = []
var _lamps: Array[StandardMaterial3D] = []
## Host: what rides along this trip (bags and the cart), and their offsets.
var _riders: Array = []


func _ready() -> void:
	car_y = stops[home_stop]
	target = home_stop
	if physical:
		_platform = StaticBody3D.new()
		_platform.name = "Car"
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(size.x, 0.15, size.y)
		shape.shape = box
		shape.position.y = -0.075
		_platform.add_child(shape)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = box.size
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.5, 0.45, 0.3)
		bm.material = mat
		mi.mesh = bm
		mi.position.y = -0.075
		_platform.add_child(mi)
		# Painted on the deck (#574: it used to float over it).
		WorldSign.lying(_platform, "Tag", tr("CASH HOIST\nLOOT ONLY"), Vector3.ZERO, 0.0, 28, Color(0.1, 0.08, 0.02),  # i18n-ignore (node name)
			Color(0.95, 0.78, 0.1))
		add_child(_platform)
		_build_drive(mi)
	_place_car()
	NetUtil.add_sync(self, [".:car_y", ".:target", ".:moving", ".:inside"], NetUtil.SMOOTH_EVERY)


func reset() -> void:
	target = home_stop
	car_y = stops[home_stop]
	moving = false
	inside = PackedStringArray()
	_riders.clear()
	_arrival = 0.0
	_last_moving = false
	_place_car()


# --- Pure rules (unit-tested) -------------------------------------------------------

## Seconds from stop `a` to stop `b` at `per` seconds a storey.
static func travel_time(stop_ys: Array[float], a: int, b: int, per: float) -> float:
	return absf(stop_ys[b] - stop_ys[a]) / Storey.HEIGHT * per


## Where "send" goes from stop `i` of `n`: up to the top (the street's side)
## from anywhere else, and from the top down to `low`.
static func send_to(i: int, n: int, low := 0) -> int:
	return low if i == n - 1 else n - 1


# --- Every peer ---------------------------------------------------------------------------

## The stop it's standing at, or -1 while it moves.
func at_stop() -> int:
	if moving:
		return -1
	for i in stops.size():
		if absf(stops[i] - car_y) < 0.05:
			return i
	return -1


func has_room() -> bool:
	return _load_count() < capacity


func _load_count() -> int:
	if not physical:
		return inside.size()
	return _gather().size()


## The car's box now (level space).
func car_box() -> AABB:
	return AABB(Vector3(center.x - size.x / 2.0, car_y - 0.2, center.z - size.y / 2.0), Vector3(size.x, 2.2, size.y))


## Bags lying in the car and the cart standing in it (physical car), not carried.
func _gather() -> Array:
	var out: Array = []
	var box := car_box()
	var on_cart: PackedStringArray = cart.get("cargo") if cart != null else PackedStringArray()
	if heist != null:
		for b in heist.level.bags:
			if is_instance_valid(b) and b.carried_by == 0 and not b.secured and not str(b.name) in on_cart \
					and not b.get("bonus") and box.has_point(b.global_position):  # not the Founder's Statue: carry it
				out.append(b)
	if cart != null and cart.get("pushed_by") == 0 and box.has_point(cart.global_position + Vector3(0, 0.3, 0)):
		out.append(cart)
	return out


func _someone_aboard() -> bool:
	var box := car_box()
	for p: Node3D in heist.get_players():
		if box.has_point(p.global_position + Vector3(0, 0.3, 0)):
			return true
	return false


## Is a player in the car's way while it moves: aboard it, or in the shaft
## just under it on the way down? It waits for them (it carries loot, not people).
func _someone_in_the_way() -> bool:
	if not physical:
		return false
	if _someone_aboard():
		return true
	if stops[target] < car_y:
		var under := AABB(Vector3(center.x - size.x / 2.0, car_y - 2.2, center.z - size.y / 2.0), Vector3(size.x, 2.2, size.y))
		for p: Node3D in heist.get_players():
			if under.has_point(p.global_position + Vector3(0, 0.3, 0)):
				return true
	return false


# --- Host -------------------------------------------------------------------------------

## Host: send it to stop `to` (from a panel). Returns "" or why not (shown).
func go(to: int, by := 0) -> String:
	if moving or to < 0 or to >= stops.size():
		return "busy"
	var from := at_stop()
	if from == to:
		return "here"
	if physical and from >= 0 and _someone_aboard():
		return "aboard"
	moving = true
	target = to
	_riders = _gather() if physical else []
	print("[heist] the %s goes from %s to %s with %d aboard" % [lift_name, _stop_label(from), stop_names[to], _riders.size() + inside.size()])
	heist.heist_event.emit("lift_sent", {"by": by, "lift": lift_name, "to": to, "load": _riders.size() + inside.size()})
	if stolen(_riders.size() + inside.size(), _caller_y(by), stops[from] if from >= 0 else NAN):
		print("[setpiece] %d called the %s away, loaded, from another storey" % [by, lift_name])
		heist.heist_event.emit("hoist_stolen", {"by": by, "lift": lift_name, "load": _riders.size() + inside.size()})
	return ""


## Stage 4 (#354, set piece 10): the car left loaded, called from another
## storey than the one it stood at: somebody's loot just went for a ride. Pure.
static func stolen(load: int, caller_y: float, from_y: float) -> bool:
	return load > 0 and not is_nan(caller_y) and not is_nan(from_y) and absf(caller_y - from_y) > Storey.SAME_FLOOR


func _caller_y(by: int) -> float:
	var p: Node3D = heist.get_player(by) if by != 0 else null
	return p.global_position.y if p != null else NAN


## Host: put `bag` in the car (a panel). False if there's no room or it isn't here.
func put_in(bag: Node3D, at: int, by := 0) -> bool:
	if moving or at_stop() != at or not has_room():
		return false
	bag.carried_by = 0
	if physical:
		bag.global_position = Vector3(center.x, car_y + REST_HEIGHT, center.z) + _slot(_gather().size())
	else:
		var n := inside.duplicate()
		n.append(str(bag.name))
		inside = n
		bag.global_position = Vector3(center.x, car_y + 0.6, center.z)  # in the column, out of reach
		bag.locked = true  # and not pickable until it comes out
	heist.heist_event.emit("lift_loaded", {"by": by, "lift": lift_name, "bag": str(bag.name)})
	return true


## A spot on the platform for load number `i` (a 3 x 2 grid). Pure.
static func _slot(i: int) -> Vector3:
	@warning_ignore("integer_division")
	return Vector3(-0.5 + (i % 3) * 0.5, 0, -0.4 + (i / 3 % 2) * 0.8)


func _stop_label(i: int) -> String:
	return stop_names[i] if i >= 0 else "between floors"  # i18n-ignore (log only)


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not moving:
		return
	# A bag taken out of the dumbwaiter's column isn't in it any more.
	if not inside.is_empty():
		var keep := PackedStringArray()
		for n in inside:
			var b = heist.level.get_node_or_null(NodePath(n))
			if b != null and b.carried_by == 0:
				keep.append(n)
		if keep != inside:
			inside = keep
	if _someone_in_the_way():
		return  # it waits: nobody rides it, nobody is squashed by it
	var goal := stops[target]
	var speed := Storey.HEIGHT / per_storey
	var before := car_y
	car_y = move_toward(car_y, goal, speed * delta)
	var dy := car_y - before
	for r in _riders:
		if is_instance_valid(r) and (r == cart or r.carried_by == 0):
			r.global_position.y += dy
	for n in inside:
		var b = heist.level.get_node_or_null(NodePath(n))
		if b != null:
			b.global_position.y += dy
	_place_car()
	if is_equal_approx(car_y, goal):
		_arrive()


func _arrive() -> void:
	moving = false
	_riders.clear()
	if not physical and not inside.is_empty():
		var spot: Vector3 = out_spots[target]
		var k := 0
		for n in inside:
			var b = heist.level.get_node_or_null(NodePath(n))
			if b != null:
				b.global_position = spot + Vector3(0, 0, k * 0.4)
				b.locked = false  # out of the column: free to take (it was carried to get in, so never locked)
				k += 1
		inside = PackedStringArray()
	print("[heist] the %s arrived at %s (ding)" % [lift_name, stop_names[target]])
	var bell := Vector3(center.x, stops[target] + 1.0, center.z)
	heist.make_noise(bell, BELL_RADIUS)
	heist.heist_event.emit("lift_arrived", {"lift": lift_name, "at": target, "spot": bell})  # the bell rings there (#444)


func _process(delta: float) -> void:
	_place_car()
	if not physical or not is_instance_valid(_sheave):
		return
	if _last_moving and not moving:
		_arrival = 0.65
	_last_moving = moving
	_arrival = maxf(0.0, _arrival - delta)
	var phase := (0.65 - _arrival) * 20.0
	_sheave.rotation.z = car_y / 0.14 + sin(phase) * _arrival * 0.26
	_deck.position.y = -0.075 - absf(sin(phase)) * _arrival * 0.019
	var here := at_stop()
	for i in _latches.size():
		var ready := i == here and not moving
		_latches[i].rotation.z = move_toward(_latches[i].rotation.z, -0.85 if ready else 0.0, delta * 4.0)
		var tint := Color("#99d692") if ready else Color("#d49754")
		_lamps[i].albedo_color = tint
		_lamps[i].emission = tint



## Display-only machinery, kept beside the load footprint and access path.
func _build_drive(deck: MeshInstance3D) -> void:
	_deck = deck
	var host := Node3D.new()
	host.position = Vector3(0.55, 0, -0.69)
	_platform.add_child(host)
	_hoist_mesh(host, _drive_box(Vector3(0.11, 2.05, 0.11)), Vector3(0, 1.025, 0), Color("#344344"))
	_sheave = Node3D.new()
	_sheave.position = Vector3(0, 1.91, 0.075)
	host.add_child(_sheave)
	var hub := CylinderMesh.new()
	hub.top_radius = 0.16
	hub.bottom_radius = 0.16
	hub.height = 0.065
	var wheel := _hoist_mesh(_sheave, hub, Vector3.ZERO, Color("#8b6440"))
	wheel.rotation.x = PI / 2.0
	for i in 4:
		var angle := i * PI / 2.0
		var spoke := _hoist_mesh(_sheave, _drive_box(Vector3(0.065, 0.027, 0.015)),
			Vector3(cos(angle), sin(angle), 0) * 0.107 + Vector3.BACK * 0.039, Color("#ead1a6"))
		spoke.rotation.z = angle
	# Keep the car's collision floor exactly where the physics expects it.
	var edge := _drive_box(Vector3(size.x, 0.065, 0.035))
	_hoist_mesh(deck, edge, Vector3(0, 0.014, size.y / 2.0 + 0.02), Color("#b78748"))


func add_landing_indicator(panel: Node3D, normal: Vector3) -> void:
	var mount := Node3D.new()
	mount.position = Vector3.UP * 0.39 + normal * 0.115
	mount.rotation.y = atan2(normal.x, normal.z)
	panel.add_child(mount)
	_hoist_mesh(mount, _drive_box(Vector3(0.19, 0.26, 0.075)), Vector3.ZERO, Color("#343d40"))
	var latch := Node3D.new()
	latch.position = Vector3(0, 0.015, 0.051)
	mount.add_child(latch)
	_latches.append(latch)
	_hoist_mesh(latch, _drive_box(Vector3(0.035, 0.126, 0.023)), Vector3(0, 0.036, 0), Color("#bd8b56"))
	var lamp := _hoist_mesh(mount, _drive_box(Vector3(0.088, 0.037, 0.02)), Vector3(0, -0.074, 0.055), Color("#d49754"))
	var material := lamp.material_override as StandardMaterial3D
	material.emission_enabled = true
	material.emission_energy_multiplier = 0.62
	_lamps.append(material)


func _drive_box(dimensions: Vector3) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = dimensions
	return box


func _hoist_mesh(parent: Node3D, shape: PrimitiveMesh, at: Vector3, tint: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	mesh.position = at
	mesh.material_override = StandardMaterial3D.new()
	mesh.material_override.albedo_color = tint
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh


func _place_car() -> void:
	if _platform != null:
		_platform.global_position = Vector3(center.x, car_y, center.z)
