extends RefCounted
## The mail room (MAI, ground floor; vault routes #477, spec section 3a): the
## vault clerk's spare cage key comes by registered post. At bank second
## POST_AT a parcel lands on the sorting table for WINDOW seconds before the
## mail clerk sorts it; grab it first (hold E 2 s): key `clerk_key`, which
## opens the bullion cage. Missed, it goes down to the counting room's
## pigeonhole (a second chance, a KeyHook there). The parcel's label gives the
## time on the bank's clocks, so anyone can plan for it.
##
## Grabbing it where the mail clerk can see is a crime he witnessed: he runs
## to report it (the civilian rules).

const POST_AT := 360.0
const WINDOW := 30.0
const GRAB_TIME := 2.0
const CLERK := "MailClerk"  # i18n-ignore (a node name: GBPopulation's roster)
## On the mail room's sorting table (GBDressing), and the counting room's pigeonhole.
const PARCEL := Vector3(-21.0, 1.05, -27.0)
const PARCEL_SIZE := Vector3(0.45, 0.3, 0.35)
const PIGEONHOLE := Vector3(27.85, -3.7 + 1.4, -27.5)
const PIGEONHOLE_SIZE := Vector3(0.25, 0.4, 0.6)


## Is the parcel on the table at bank time `t`? Pure.
static func on_table(t: float) -> bool:
	return Parcel.on_table_at(t)


## Has the clerk sorted it (gone downstairs) by bank time `t`? Pure.
static func sorted(t: float) -> bool:
	return Parcel.sorted_at(t)


## The registered parcel: there only in its window, until someone grabs it.
class Parcel:
	extends GBRoomSpot

	static func on_table_at(t: float) -> bool:
		return t >= POST_AT and t < POST_AT + WINDOW

	static func sorted_at(t: float) -> bool:
		return t >= POST_AT + WINDOW

	func bank_time() -> float:
		return lvl.clock.bank_time() if lvl != null and lvl.clock != null else 0.0

	func here() -> bool:
		return not searched and on_table_at(bank_time())

	func _offer(_peer: int) -> Dictionary:
		return {"prompt": action_text, "time": use_time} if here() else {}

	func _use(peer: int) -> void:
		if not here():
			return
		searched = true
		give(peer)
		_witnessed(peer)

	## Host: the mail clerk saw that.
	func _witnessed(peer: int) -> void:
		if heist.is_alarm():
			return
		for c in lvl.civilians:
			if not is_instance_valid(c) or str(c.name) != CLERK or c.inert or c.is_restrained() or c.is_out():
				continue
			if c.can_see_point(global_position + Vector3.UP * 0.3):
				c.witness = 1.0
				c.reporting_on = peer
				c.cstate = Civilian.CState.RUN
				heist.heist_event.emit("witnessed", {"civilian": str(c.name), "on": peer})

	## Every peer: drawn and solid only while it's on the table.
	func _process(_delta: float) -> void:
		var present := here()
		collision_layer = 1 if present else 0
		var mesh := get_node_or_null("Mesh") as Node3D
		if mesh:
			mesh.visible = present


## The counting room's pigeonhole: the parcel ends up here if nobody grabbed it.
class Pigeonhole:
	extends KeyHook

	var parcel: Parcel

	func _offer(peer: int) -> Dictionary:
		if parcel == null or parcel.searched or not Parcel.sorted_at(parcel.bank_time()):
			return {}
		return super._offer(peer)

	func _use(peer: int) -> void:
		if not _offer(peer).is_empty():
			super._use(peer)


static func build(lvl: GrandBankLevel) -> void:
	var p := GBRoomSpot.add(lvl, Parcel.new(), "mai_parcel", "MAIParcel", PARCEL, PARCEL_SIZE, Color(0.72, 0.55, 0.35)) as Parcel
	p.action_text = I18n.t("Grab the registered parcel")
	p.use_time = GRAB_TIME
	p.key_id = "clerk_key"
	WorldSign.lying(p, "Tag", I18n.t("REGISTERED POST\n%s") % BankClock.face(POST_AT), Vector3(0, PARCEL_SIZE.y / 2.0, 0), 0.0, 14)  # the label on its lid (i18n-ignore: node name)
	var hole := Pigeonhole.new()
	hole.key_id = "clerk_key"
	hole.keyring = lvl.keyring
	hole.parcel = p
	lvl._add_scripted_obstacle(hole, "cnt_pigeonhole", "CNTPigeonhole", PIGEONHOLE, PIGEONHOLE_SIZE, Color(0.5, 0.4, 0.3))


## The scripted route run (--dev-vault-route-run): wait for the post (the bank
## clock pushed on to it: assisted) and grab the parcel, or the pigeonhole if
## it's been sorted.
static func drive(run, _step: Dictionary) -> void:
	var lvl: GrandBankLevel = run._lvl()
	if lvl.clock != null and lvl.clock.bank_time() < POST_AT:
		lvl.clock.offset += POST_AT + 2.0 - lvl.clock.bank_time()
	if Parcel.sorted_at(lvl.clock.bank_time() if lvl.clock != null else 0.0):
		await GBRoomSpot.drive_use(run, "cnt_pigeonhole", "CNT")
	else:
		await GBRoomSpot.drive_use(run, "mai_parcel", "MAI")
