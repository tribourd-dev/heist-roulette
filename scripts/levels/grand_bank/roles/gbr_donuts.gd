extends RefCounted
## GBR, the guards' break room (vault routes #489; spec section 3b): donut
## time. A box of donuts waits on a shelf in the canteen; carry it (one hand,
## like any item) up to the guards' break room and put it on the table (hold E
## 2 s). The next two guards whose round passes within 12 m stop at the table
## for 30 s each (GBErrands.send_nearest_along); a third walks on. Once a heist;
## no noise. The guards still see while they munch.

## The box's shelf in the canteen (unmirrored floor point), by the lunch bell.
const SHELF := Vector3(-16.7, 0, -43.4)
## The break room's table (unmirrored floor point).
const TABLE := Vector3(17.5, 3.7, -44.5)
## Who stops: guards passing within RADIUS m, COUNT of them, PER_GUARD s each.
const RADIUS := 12.0
const COUNT := 2
const PER_GUARD := 30.0
## A guard sent to the table who still isn't there after this long gives up (s).
const GIVE_UP := 40.0


## The donut box: a light physical item, on the canteen shelf until it's delivered.
class DonutBox:
	extends FurnitureItem
	var lever: GbrDonuts

	func _def() -> Dictionary:
		return {"mass": 1.2, "size": Vector3(0.4, 0.12, 0.4), "color": Color(0.95, 0.55, 0.7)}

	func display_name() -> String:
		return tr("box of donuts")

	func shove_at_home() -> bool:
		return false

	func is_pickable() -> bool:
		return super.is_pickable() and lever != null and lever.used == 0

	func _build_visual() -> void:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.4, 0.12, 0.4)
		b.material = GBSetPiece.material(Color(0.95, 0.55, 0.7))
		mi.mesh = b
		add_child(mi)

	func _process(delta: float) -> void:
		super._process(delta)
		collision_layer = 4 if is_pickable() else 0


class GbrDonuts:
	extends GBLever
	const BANNER_TEXT := "Donut time in the guards' break room"
	const TABLE_TEXT := "Put the donuts on the table"
	var banner_text := BANNER_TEXT
	var box: DonutBox
	## Host: guard -> when (lever clock) he was sent to the table.
	var _sent := {}

	func _init() -> void:
		lever_id = "gbr_donuts"
		use_time = 2.0
		window = PER_GUARD
		cooldown = 0.0
		uses = 1
		noise = 0.0
		checker = ""
		prompt = TABLE_TEXT

	func build_look() -> void:
		# The break room's table spot first (spot()); the canteen's shelf for the box.
		target_body("gbr_table", "DonutTable", Vector3(0, 0.85, 0), Vector3(1.2, 0.3, 1.0))
		var shelf := SHELF - TABLE
		boxes("DonutShelf", [[shelf + Vector3(0, 0.5, 0), Vector3(0.5, 1.0, 0.5)]], Color(0.4, 0.4, 0.42), false, 25.0)  # i18n-ignore (node names)

	func _offer(_target: String, peer: int) -> Dictionary:
		if box == null or box.carried_by != peer:
			return {}
		return lever_offer(peer)

	func _use(_target: String, peer: int) -> void:
		deliver(peer)

	## Host: `by` puts the box on the table: donut time.
	func deliver(by: int) -> bool:
		if box == null or box.carried_by != by or not pull(by):
			return false
		box.carried_by = 0
		box.global_position = spot() + Vector3(0, 0.15, 0)  # on the table (the body follows, parked)
		return true

	func _apply(_by: int) -> void:
		_sent.clear()
		lvl.errands.send_nearest_along(RADIUS, spot() - Vector3(0, 0.85, 0), COUNT, PER_GUARD, "donuts")

	## Host, every tick: a guard who never reaches the table gives up after GIVE_UP s.
	func tick() -> void:
		super.tick()
		if lvl == null or lvl.errands == null or used == 0:
			return
		for who in lvl.errands._jobs.keys():
			var job: Dictionary = lvl.errands._jobs[who]
			if job.why != "donuts":
				continue
			if not _sent.has(who):
				_sent[who] = now()
			elif not job.arrived and now() - float(_sent[who]) > GIVE_UP:
				lvl.errands.end(who)

	func reset() -> void:
		super.reset()
		_sent.clear()


static func build(lvl: GrandBankLevel) -> void:
	var lever := GbrDonuts.new()
	GBLever.add(lvl, lever, "GbrDonuts", TABLE)
	var box := DonutBox.new()
	box.name = "DonutBox"
	box.heist = lvl.heist
	box.lever = lever
	box.furniture = "parcel"
	box.position = lvl._m(SHELF + Vector3(0, 1.06, 0))
	lvl.add_child(box, true)
	lvl.prop_items.append(box)
	lever.box = box
