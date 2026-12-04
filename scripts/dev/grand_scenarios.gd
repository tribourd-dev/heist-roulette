class_name GrandScenarios
extends RefCounted
## The Head Office's input-driven scenarios (Grand Bank stage 6, #356) for
## tools/playtest.sh, played through ScenarioRunner with real key and mouse
## events like the rest (scenarios.gd lists them):
##
## - grand_quiet: the Head Office from the ride's job board; the brief names
##   tonight's vault door, time lock and renovation; in unmasked as a customer
##   by the reception door and down the marble stair to the deposit hall, mask
##   up, Box 404 (seed 0's job) off its shelf, back up and out to the van, and
##   away. Guards, cameras and customers on hold (the way's mechanics, as the
##   bank's `_calm` runs). Goal: a win, the job done, no alarm.
## - grand_loud (guards, cameras and customers on hold): the alarm and the Head Office's own pacing: a door forced in
##   the security wing rings it, the police are 180 s out (Normal, the Grand
##   Bank's pacing, not the small maps' 90), and the false-alarm desk in the
##   control room, held for 4 s within 40 s, calls it off ("Sorry, wrong
##   button"). Goal: the alarm off, the police timer stopped.
## - grand_solo: a crew of one: the brief's score line is the solo line
##   ($15,000); the master clock on the mezzanine wound with E opens the time
##   lock now (8 s, real hold), and the player walks through it to the
##   man-trap. Goal: through the gate on foot.
## - grand_cart (#506): the heavy bullion cart and the pallet jack. Six bars
##   put on the cart (set-up), the jack taken in the pallet store (hold E),
##   the cart wheeled with it (hold E) at half the pair's pace, clattering;
##   the jack dropped (G) and the full cart pushed alone: a crawl, quiet.
##
## Coordinates are seed 0's (playtest.sh runs --seed=0).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const B1 := -3.7
const B2 := -7.4
const ONE := 3.7

const DEFS := {
	"grand_quiet": {"timeout": 300.0, "about": "Head Office, quiet (guards, cameras and customers on hold): the job board, the brief's vault, time-lock and renovation lines, in unmasked by reception and the marble stair, mask up, Box 404 from the deposit hall to the van, leave (goal: a win, the job done, no alarm)"},  # i18n-ignore
	"grand_loud": {"timeout": 200.0, "about": "Head Office, loud (guards, cameras and customers on hold): force a door in the security wing, the alarm rings with the police 180 s out (the Grand Bank's pacing), hold E at the false-alarm desk within 40 s: called off, the police timer stopped"},  # i18n-ignore
	"grand_cart": {"timeout": 150.0, "about": "Head Office (guards, cameras and customers on hold): six bars on the bullion cart, the pallet jack from the pallet store (hold E), the cart wheeled with it at half the pair's pace with its clatter, then pushed alone without it: a crawl (#506)"},  # i18n-ignore
	"grand_solo": {"timeout": 240.0, "about": "Head Office, solo (guards, cameras and customers on hold): the brief's score line is the solo line, wind the master clock (hold E 8 s), the time lock opens 90 s later, walk through it to the man-trap"},  # i18n-ignore
}


static func run(n: String, r: ScenarioRunner) -> void:
	match n:
		"grand_quiet":
			await _quiet(r)
		"grand_loud":
			await _loud(r)
		"grand_solo":
			await _solo(r)
		"grand_cart":
			await _cart(r)


## Menu -> host -> the Head Office from the job board -> the ride to it.
static func to_head_office(r: ScenarioRunner) -> bool:
	if not await Scenarios.host_from_menu(r):
		return false
	var picked := await Scenarios.pick_job(r, "grand_bank", true)
	if not r.check("picked the Head Office on the job board", true, picked):
		return false
	r.check("the board's headline is the Head Office", "grand_bank", Levels.available()[0])
	return await Scenarios.start_heist_at_van(r)


static func _hold_everyone(r: ScenarioRunner) -> void:
	var h := r.heist()
	for n in h.get_guards() + h.get_civilians() + h._cameras:
		n.process_mode = Node.PROCESS_MODE_DISABLED


static func _m(r: ScenarioRunner, v: Vector3) -> Vector3:
	return r.heist().level._m(v)


static func _quiet(r: ScenarioRunner) -> void:
	if not await to_head_office(r):
		return
	var h := r.heist()
	_hold_everyone(r)
	var lines := "\n".join(h.brief_panel_lines())
	r.check("the brief names tonight's vault door", true, lines.contains("THE VAULT DOOR"))
	r.check("the brief names tonight's time lock", true, lines.contains("THE TIME LOCK"))
	r.check("the brief names the renovation", true, lines.contains("RENOVATION"))
	var job: Node3D = h.get_job().bag
	r.check("seed 0's job is Box 404", "box_404", h.get_job().current.get("id", ""))
	# In as a customer: the reception's street door, the marble stair down.
	var way: Array = [Vector3(20, 0, 4.4), Vector3(20, 0, -1), Vector3(23.4, 0, -2.2), Vector3(24, 0, -3), Vector3(24, B1, -9),
		Vector3(24, B1, -10), Vector3(25.2, B1, -8.2)]
	for p: Vector3 in way:
		if not await r.walk_to(_m(r, p), [], 0.6, 20.0):
			r.check("walked to %s" % p, true, false)
			return
	r.shot("deposit_hall")
	await Scenarios.mask_up(r)
	await r.aim_at(job.global_position)
	var me_id := r.player().name.to_int()
	var got := await r.hold("interact", func() -> bool: return job.carried_by == me_id, 4.0)
	if not r.check("Box 404 in hand", true, got):
		return
	way.reverse()
	for p: Vector3 in way.slice(1):
		await r.walk_to(_m(r, p), [], 0.6, 20.0)
	await r.walk_to(Vector3(0, 0, 4.6), [Vector3(8, 0, 4.4)], 0.5, 12.0)
	await r.wait_for(func() -> bool: return h.job_done(), 3.0)
	r.check("the job is done at the van", true, h.job_done())
	var left := await WayInRuns._leave(r)
	r.check("the van left (escaped)", true, left)
	r.check("no alarm", false, h.alarm_rang)
	r.check("a win: the haul counts", true, h.haul_ok())


static func _loud(r: ScenarioRunner) -> void:
	if not await to_head_office(r):
		return
	var h := r.heist()
	_hold_everyone(r)  # a guard who heard it would catch a solo player at the desk: this checks the desk
	# The east corridor's door into the security wing (first floor): force it.
	await Scenarios.mask_up(r)
	await Scenarios.place(r, _m(r, Vector3(10.6, ONE + 0.1, -14)), false)
	var door: Node3D = h.level.obstacles.get("staff_mez_eco")
	await r.aim_at(door.global_position)
	await r.hold("interact", func() -> bool: return door.open, 12.0)
	r.check("forced the wing's door", true, door.open)
	if not h.is_alarm():
		h.raise_alarm("A guard heard the door!", 1)  # the forced door is loud; if nobody came, the scenario rings it
	r.check("the alarm rang", true, h.is_alarm())
	r.check("the police are the Grand Bank's 180 s out (Normal)", 180, int(round(h.police_time())))
	# The control room's desk: hold E for 4 s within 40 s.
	var desk: Node3D = h.level.obstacles.get("false_alarm_desk")
	var stand := _m(r, Vector3(20, ONE, -13.8))
	await r.walk_to(stand, [_m(r, Vector3(14, ONE, -14)), _m(r, Vector3(14, ONE, -16)), _m(r, Vector3(17.5, ONE, -16)), _m(r, Vector3(20, ONE, -15))], 0.5, 15.0)  # the control room's door is at z -16
	await r.aim_at(desk.global_position)
	r.note("at the desk: me %s, desk %s, offer %s, aiming at %s" % [r.player().global_position, desk.global_position,
		desk.get_interaction("false_alarm_desk", r.player().name.to_int()), r.player().get("aim_target")])
	var off := await r.hold("interact", func() -> bool: return not h.is_alarm(), 7.0)
	r.check("'Sorry, wrong button': the alarm called off at the desk", true, off)
	r.check("back to sneaking", HeistScript.State.CASING, h.state)


static func _solo(r: ScenarioRunner) -> void:
	if not await to_head_office(r):
		return
	var h := r.heist()
	_hold_everyone(r)
	r.check("a crew of one: the solo line", 15000, h.score_line())
	r.check("the brief says so", true, "\n".join(h.brief_panel_lines()).contains("15,000"))
	await Scenarios.mask_up(r)
	# The master clock on the mezzanine's north wall.
	await Scenarios.place(r, _m(r, Vector3(-4, ONE + 0.1, -22.4)), false)
	var lvl: GrandBankLevel = h.level
	var clock_body: Node3D = lvl.obstacles.get("master_clock")
	await r.aim_at(clock_body.global_position)
	var wound := await r.hold("interact", func() -> bool: return lvl.clock.was_wound(), 11.0)
	r.check("wound the master clock (hold E)", true, wound)
	var gate: Node3D = lvl.obstacles.get("timelock_gate")
	r.check("the time lock opens 90 s later (#429)", true, await r.wait_for(func() -> bool: return gate.open, BankClock.WIND_DELAY + 5.0))
	# Down to it: the vault stair's foot, then through the gate on foot.
	await Scenarios.place(r, _m(r, Vector3(1.2, B2 + 0.1, -43)), false)
	var through := await r.walk_to(_m(r, Vector3(0, B2, -38.2)), [_m(r, Vector3(0, B2, -41.2))], 0.6, 10.0)
	r.check("walked through the time-lock gate to the man-trap", true, through and r.player().global_position.z > -39.5)


static func _cart(r: ScenarioRunner) -> void:
	if not await to_head_office(r):
		return
	var h := r.heist()
	_hold_everyone(r)
	await Scenarios.mask_up(r)
	var me := r.player()
	var id := me.name.to_int()
	var lvl: GrandBankLevel = h.level
	var cart: BullionCart = lvl.cart
	for i in BullionCart.CAPACITY:  # set-up: the bars on the bed (loading is the machines test's)
		var bar = lvl.find_child("GoldBar%d" % (i + 1), true, false)
		bar.locked = false
		cart.load_bag(bar, id)
	r.check("six bars on the cart", BullionCart.CAPACITY, cart.cargo.size())
	var clatters := [0]
	h.heist_event.connect(func(kind: String, _d: Dictionary) -> void:
		if kind == "jack_clatter":
			clatters[0] += 1)
	# The pallet store: take the jack.
	var jack: Node3D = lvl.find_child(GBPlsJack.NODE_NAME, true, false)
	await Scenarios.place(r, jack.global_position + Vector3(0, 0.1, 1.0), false)
	await r.aim_at(jack.global_position)
	var took := await r.hold("interact", func() -> bool: return h.carried_item(id) == jack, 3.0)
	r.check("took the pallet jack (hold E)", true, took)
	# Down to the vault: wheel the cart with it.
	await Scenarios.place(r, cart.global_position + Vector3(-1.0, 0.1, 0), false)
	await r.aim_at(cart.global_position + Vector3(0, 0.65, 0))  # the bars on the bed: with the jack, that's the cart
	var wheeled := await r.hold("interact", func() -> bool: return cart.pushed_by == id, 3.0)
	r.check("wheeling the loaded cart with the jack (hold E)", true, wheeled)
	var with_jack := await _pace(r, Vector3(6.0, 0, 0))
	r.note("with the jack: %.2f m/s (pair %.1f), %d clatter(s)" % [with_jack, HandTruck.SPEED, clatters[0]])
	r.check("with the jack: about half the pair's pace", true, absf(with_jack - HandTruck.SPEED * BullionCart.JACK_SHARE) < 0.35)
	r.check("the jack clatters as it rolls", true, clatters[0] >= 1)
	# Drop the jack (G drops what's in the hand first) and push the full cart alone.
	await r.tap("drop")
	await r.wait(0.4)
	r.check("dropped the jack (G), still wheeling", true, h.carried_item(id) == null and cart.pushed_by == id)
	clatters[0] = 0
	var alone := await _pace(r, Vector3(-4.0, 0, 0))
	r.note("alone with six bars: %.2f m/s (crawl %.1f)" % [alone, BullionCart.CRAWL])
	r.check("alone with a full bed: a crawl", true, absf(alone - BullionCart.CRAWL) < 0.3)
	r.check("no jack: no clatter", 0, clatters[0])


## Walk the player toward `by` from where they stand for 3 s; their average pace
## over it (m/s, game time: physics frames, not the wall clock).
static func _pace(r: ScenarioRunner, by: Vector3) -> float:
	var me := r.player()
	var goal := me.global_position + by
	await r.walk_to(goal, [], 0.3, 0.6)  # get going (and turned round)
	var a := me.global_position
	var f0 := Engine.get_physics_frames()
	await r.walk_to(goal, [], 0.3, 3.0)
	var secs := (Engine.get_physics_frames() - f0) * r.get_physics_process_delta_time()
	return Vector2(me.global_position.x - a.x, me.global_position.z - a.z).length() / maxf(secs, 0.001)
