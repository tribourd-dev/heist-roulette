class_name GBSdrDesk
extends RefCounted
## SDR, safe-deposit reception (vault routes #499; spec section 3c): the
## appointment desk. Book a box viewing here, unmasked, while the vault clerk
## is at work (hold E BOOK_TIME). Then find her in the deposit hall downstairs:
## once the booker is within ESCORT_NEAR of her she walks them to the day gate
## (layer 2) and opens it for them, like the manager's keyholder walk. She
## waits whenever the booker lags more than ESCORT_NEAR behind.
##
## It ends (she goes back to her desk) if the booker masks up, strays more than
## STRAY m from her, or the alarm goes. Grabbing or tying her while she expects
## the booker hits her panic button: the alarm, as with the head teller.
## Masking back off and booking again is allowed (the comedy of a second try).
##
## Host-authoritative: the desk holds the synced state (stage, booker); the
## clerk walks on the host through GBErrands. Play again puts it all back.

const BOOK_TIME := 6.0
## How close the booker keeps to the clerk to be walked (m, flat, same floor).
const ESCORT_NEAR := 4.0
## Further than this from her and the escort is off (m).
const STRAY := 8.0
## How close to the day gate she must be to open it (m, flat).
const AT_GATE := 1.6
const STEP_HZ := 5.0
## The clerk who keeps the register (GBPopulation's vault clerk).
const CLERK := "VaultClerk"  # i18n-ignore (a node name)
## The appointment book on its lectern by the counters (unmirrored; off GuardFront's beat).
const DESK_AT := Vector3(23, 0.55, -10.8)
const DESK_SIZE := Vector3(0.5, 1.1, 0.5)
## Where the clerk stands to open the day gate (unmirrored, the public side of
## GBLayers.DAY_GATE at (4, B1, -40)).
const GATE_STAND := Vector3(4, GBLayers.B1, -38.6)

enum Stage { IDLE, BOOKED, ESCORT, DONE }

const BOOK_TEXT := "Book a box viewing (the vault clerk will walk you down)"
const MASKED_TEXT := "The appointment desk: customers only"
const AWAY_TEXT := "The appointment desk: the vault clerk isn't at work"
const BOOKED_TEXT := "Booked: find the vault clerk in the deposit hall downstairs"
const ESCORT_TEXT := "The vault clerk is walking a customer to the day gate"
const DONE_TEXT := "The viewing is booked and the day gate is open"
const ALARM_TEXT := "The vault clerk hit the panic button!"


static func build(lvl: GrandBankLevel) -> void:
	var d := Desk.new()
	d.lvl = lvl
	lvl._add_scripted_obstacle(d, "sdr_desk", "SdrDesk", DESK_AT, DESK_SIZE, Color(0.35, 0.22, 0.12))
	WorldSign.standing(d, "Card", I18n.t("APPOINTMENTS"), Vector3(0, DESK_SIZE.y / 2.0 + 0.13, 0), DESK_SIZE.y / 2.0, 0.0, 18)  # a card on the lectern (i18n-ignore: node name)


## The scripted route run (--dev-vault-route-run): unmasked, book at the desk,
## then walk with the clerk (a step behind her) until she opens the day gate.
static func drive(run, _step: Dictionary) -> void:
	var lvl: GrandBankLevel = run._lvl()
	var d := lvl.obstacles.get("sdr_desk") as Desk
	if d == null:
		return
	var me: int = run._p.name.to_int()
	var was_masked: bool = not run._heist.is_unmasked(me)
	if was_masked:
		run._heist.unmasked_ids.append(me)
	await GBRoomSpot.drive_use(run, "sdr_desk", "SDR")
	var clerk := d.clerk()
	var t := 0.0
	while clerk != null and d.stage in [Stage.BOOKED, Stage.ESCORT] and t < 90.0:
		var behind := clerk.global_position - lvl.to_global(lvl._m(GATE_STAND))
		behind.y = 0.0
		run.teleport(lvl.to_local(clerk.global_position) + (behind.normalized() * 1.5 if behind.length() > 0.1 else Vector3.ZERO))
		await run._frames(6)
		t += 0.1
	if was_masked:
		var ids: PackedInt32Array = run._heist.unmasked_ids
		var i := ids.find(me)
		if i >= 0:
			ids.remove_at(i)
		run._heist.unmasked_ids = ids


## The desk: the booking and the escort's state live here (synced). Never opens.
class Desk extends Obstacle:
	var lvl: GrandBankLevel
	var stage := Stage.IDLE
	var booker := 0
	var _acc := 0.0
	## Host: the clerk is told to wait (the booker lags behind).
	var _waiting := false

	func _ready() -> void:
		super._ready()
		NetUtil.add_sync(self, [".:stage", ".:booker"])

	func reset() -> void:
		super.reset()
		stage = Stage.IDLE
		booker = 0
		_acc = 0.0
		_waiting = false

	## Customers are the point here: unmasked players may use it (Obstacle's
	## get_interaction refuses anyone casing), masked ones are told it's not for them.
	func get_interaction(target: String, peer: int) -> Dictionary:
		if target != interact_id or heist == null or not heist.is_active():
			return {}
		return _offer(peer)

	func _offer(peer: int) -> Dictionary:
		match stage:
			Stage.BOOKED:
				return {"prompt": BOOKED_TEXT, "time": 0.0, "info_only": true}
			Stage.ESCORT:
				return {"prompt": ESCORT_TEXT, "time": 0.0, "info_only": true}
			Stage.DONE:
				return {"prompt": DONE_TEXT, "time": 0.0, "info_only": true}
		if gate_open():
			return {}
		if not heist.is_unmasked(peer):
			return {"prompt": MASKED_TEXT, "time": 0.0, "info_only": true}
		if not can_book(peer):
			return {"prompt": AWAY_TEXT, "time": 0.0, "info_only": true}
		return {"prompt": BOOK_TEXT, "time": BOOK_TIME}

	func _use(peer: int) -> void:
		book(peer)

	## Can unmasked `peer` book a viewing now?
	func can_book(peer: int) -> bool:
		if stage != Stage.IDLE or gate_open() or heist.is_alarm() or not heist.is_unmasked(peer):
			return false
		if heist.is_cuffed(peer) or heist.is_nabbed(peer) or heist._is_tied(peer) or heist._is_held(peer):
			return false
		var punches = heist.get_punches() if heist.has_method("get_punches") else null
		if punches != null and (punches.is_staggered(peer) or punches.is_knocked_out(peer)):
			return false
		return clerk_at_work()

	## Host: `peer` books a viewing. False if they can't.
	func book(peer: int) -> bool:
		if not can_book(peer):
			return false
		stage = Stage.BOOKED
		booker = peer
		print("[sdr] %d booked a box viewing" % peer)
		heist.heist_event.emit("viewing_booked", {"by": peer})
		return true

	func gate_open() -> bool:
		var g = lvl.obstacles.get("day_gate") if lvl != null else null
		return g != null and g.open

	func clerk() -> Civilian:
		var c := GBLeverRoom.person(lvl, CLERK) if lvl != null else null
		return c as Civilian

	## Is the vault clerk here and calm enough to take a booking?
	func clerk_at_work() -> bool:
		var nights = heist.get_nights() if heist.has_method("get_nights") else null
		if nights != null and nights.is_on("fire_drill"):
			return false  # she's out on the pavement with everyone else
		var c := clerk()
		return c != null and c.cstate in [Civilian.CState.IDLE, Civilian.CState.WITNESS]

	func _physics_process(delta: float) -> void:
		if not multiplayer.is_server() or heist == null or not heist.is_active():
			return
		if stage != Stage.BOOKED and stage != Stage.ESCORT:
			return
		_acc += delta
		if _acc < 1.0 / STEP_HZ:
			return
		tick()
		_acc = 0.0

	## Host: one round of the booking and the escort (tests call it).
	func tick() -> void:
		if stage != Stage.BOOKED and stage != Stage.ESCORT:
			return
		var c := clerk()
		if c == null:
			end_escort("no clerk")  # i18n-ignore (a log reason)
			return
		if c.is_restrained():
			heist.raise_alarm(ALARM_TEXT, c.captor if c.captor != 0 else booker)
			end_escort("grabbed")
			return
		if heist.is_alarm() or c.is_out() or gate_open():
			end_escort("alarm" if heist.is_alarm() else ("out" if c.is_out() else "gate open"))  # i18n-ignore (log reasons)
			return
		var p: Node3D = heist.get_player(booker)
		if p == null or not heist.is_unmasked(booker):
			end_escort("masked")
			return
		var near := Storey.near(p.global_position, c.global_position, ESCORT_NEAR)
		if stage == Stage.BOOKED:
			if near and c.cstate in [Civilian.CState.IDLE, Civilian.CState.WITNESS]:
				_start_escort(c)
			return
		if not Storey.near(p.global_position, c.global_position, STRAY):
			end_escort("strayed")
			return
		var stand := lvl.to_global(lvl._m(GATE_STAND))
		if near and Storey.near(c.global_position, stand, AT_GATE):
			_open_gate(c)
			return
		_walk(c, not near)

	func _start_escort(c: Civilian) -> void:
		if lvl.errands == null or not lvl.errands.send_one(c, lvl._m(GATE_STAND), 600.0, "viewing"):
			return  # not free to go yet: try again next round
		c.set_sleeping(false)
		stage = Stage.ESCORT
		_waiting = false
		print("[sdr] the vault clerk walks %d to the day gate" % booker)
		heist.heist_event.emit("viewing_escort", {"by": booker})

	## Host: on towards the gate, or wait where she is for the booker.
	func _walk(c: Civilian, wait: bool) -> void:
		if wait == _waiting:
			return
		_waiting = wait
		var pts: Array[Vector3] = [lvl.to_local(c.global_position) if wait else lvl._m(GATE_STAND)]
		c.wander = pts
		c._wp = 0

	func _open_gate(c: Civilian) -> void:
		var by := booker
		stage = Stage.DONE
		lvl.errands.end(c)
		print("[sdr] the vault clerk opens the day gate for %d" % by)
		lvl.obstacles["day_gate"].open_by_keyholder(by)

	## Host: the escort is off: she goes back to her desk (her own round).
	func end_escort(why: String) -> void:
		var c := clerk()
		if c != null and lvl.errands != null and lvl.errands.errand_of(c) == "viewing":
			lvl.errands.end(c)
		print("[sdr] the viewing is off (%s)" % why)
		heist.heist_event.emit("viewing_off", {"by": booker, "why": why})
		stage = Stage.IDLE
		booker = 0
		_waiting = false
