extends GutTest
## Bank nights (bank_nights.gd): one event on the bank's map per heist, from
## the layout seed. The seeded pick and --night; each night's setup, effect and
## cleanup on a real heist.gd; the synced state; and the soft-lock checks
## (every way in still walkable with each night built in; the heist still
## starts, pays and fails; Play again puts everything back).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const GuardScript := preload("res://scripts/gameplay/guard.gd")
const UP := Storey.HEIGHT


class FakePlayer extends Node3D:
	var crouching := false

	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist: Node
var nights: BankNights
var me: Node3D
var my_id := 1


func after_each() -> void:
	Network.dev_night = ""
	if heist != null and is_instance_valid(heist):
		heist.get_parent().remove_child(heist)
		heist.free()
		heist = null
		await wait_physics_frames(2)  # gone before the next bank is built in the same place


## A real heist on the bank with night `id` forced (or "" = whatever the seed gives).
func _make(id: String, layout_seed := 0) -> void:
	Network.dev_night = id
	heist = HeistScript.new()
	heist.layout_seed = layout_seed
	add_child(heist)
	heist.players_root = Node3D.new()
	heist.add_child(heist.players_root)
	my_id = multiplayer.get_unique_id()
	me = FakePlayer.new()
	me.name = str(my_id)
	heist.players_root.add_child(me)
	me.global_position = Vector3(0, 0, 3)
	nights = heist.get_nights()
	nights.process_mode = Node.PROCESS_MODE_DISABLED  # the tests step it
	for n in heist.get_guards() + heist.get_civilians() + heist._cameras:
		n.process_mode = Node.PROCESS_MODE_DISABLED
	heist.reset_state()


func _hold(tool_id: String) -> void:
	for t in heist.get_tools():
		t.carried_by = my_id if t.tool_id == tool_id else 0


## Run the timed night up to its ON stage.
func _run_to_on() -> void:
	heist.heist_seconds = nights.night.fire_at
	nights.night.tick(0.1)
	nights.night.tick(nights.night.warn_time() + 0.1)
	if nights.stage == BankNights.Stage.WARN:
		nights.night.tick(0.1)


# --- The pick ---------------------------------------------------------------------------

func test_the_original_layout_has_no_night() -> void:
	assert_eq(BankNights.pick("bank", 0), "", "seed 0: tests and dev runs don't shift")
	assert_eq(BankNights.pick("bank", 1), "", "nor its mirror")


func test_every_night_turns_up_over_forty_seeds() -> void:
	var seen := {}
	for s in range(2, 42):
		var id := BankNights.pick("bank", s)
		assert_true(id in BankNights.IDS, "seed %d has a night" % s)
		seen[id] = true
		assert_eq(id, BankNights.pick("bank", s), "the same seed is the same night")
		assert_eq(BankNights.pick("bank", s - s % 2), BankNights.pick("bank", s - s % 2 + 1), "a mirrored layout has its twin's night")
	for id in BankNights.IDS:
		assert_true(seen.has(id), "%s appears" % id)
	assert_eq(BankNights.pick("bank", 2), "power_cut", "the first varied layout moves nobody (the salt's choice)")


func test_night_flag_forces_one() -> void:
	for id in BankNights.IDS:
		assert_eq(BankNights.pick("bank", 0, id), id, "--night=%s on the original layout" % id)
		assert_eq(BankNights.pick("bank", 4821, id), id)
	assert_eq(BankNights.pick("bank", 4821, "none"), "", "--night=none: a plain night")
	assert_eq(BankNights.pick("bank", 4821, "nonsense"), BankNights.pick("bank", 4821), "an unknown id forces nothing")


func test_only_the_bank_has_nights() -> void:
	for id in ["jewelry", "casino", "depot", "training"]:
		assert_eq(BankNights.pick(id, 4821), "")
		assert_eq(BankNights.pick(id, 4821, "party"), "", "not even forced")


func test_every_id_makes_its_night() -> void:
	for id in BankNights.IDS:
		var n := BankNights.make(id)
		assert_not_null(n)
		assert_eq(n.id(), id)
	assert_null(BankNights.make(""))


# --- The framework --------------------------------------------------------------------------

func test_a_plain_night_changes_nothing() -> void:
	_make("")
	assert_null(nights.night, "seed 0: no night")
	assert_eq(nights.key, "bank/0/")
	for line in heist.brief_panel_lines():
		assert_false(line.begins_with("TONIGHT"), "nothing announced")
	heist.start_heist()
	assert_eq(heist.banner_extras(my_id).size(), 0)
	assert_eq(heist.powered({"tool": "drill"}), {"tool": "drill"})
	heist.surprises_enabled = true
	assert_true(heist.get_surprises().enabled(), "and the surprises stay as they were")


func test_state_is_synced() -> void:
	_make("")
	var sync: MultiplayerSynchronizer = nights.get_node("Sync")
	for prop in [".:key", ".:stage", ".:left", ".:marks"]:
		assert_true(sync.replication_config.has_property(NodePath(prop)), "clients get %s" % prop)


func test_the_night_is_announced_on_the_brief_panel() -> void:
	for id in BankNights.IDS:
		_make(id)
		assert_eq(nights.night_id(), id)
		assert_eq(nights.key, "bank/0/" + id, "the key says which build has which night")
		var lines: PackedStringArray = heist.brief_panel_lines()
		assert_true(lines[1].begins_with("TONIGHT: "), "%s: right under the heading" % id)
		assert_lte(lines[1].length(), 95, "one short line")
		heist.surprises_enabled = true
		assert_false(heist.get_surprises().enabled(), "it stands in for the surprise")
		await after_each()


func test_a_seeded_layout_builds_its_night() -> void:
	_make("", 2)
	assert_eq(nights.night_id(), "power_cut")
	heist.surprises_enabled = true
	assert_false(heist.get_surprises().enabled())


func test_a_client_waits_for_the_hosts_night() -> void:
	_make("")
	assert_false(nights.synced(), "nothing from the host yet (its own offline build doesn't count): no ack")
	assert_false(nights.stale())
	nights._from_host = true
	nights.key = "bank/0/party"  # synced from a host after this peer built without it
	assert_false(nights.synced(), "no ack for a build without the host's night")
	assert_true(nights.stale(), "same target and layout: rebuild with it")
	nights.key = "bank/7/party"  # the host is on another layout: the level swap comes first
	assert_false(nights.synced())
	assert_false(nights.stale())
	nights.key = "bank/0/"
	assert_true(nights.synced())


func test_forced_after_the_first_build() -> void:
	_make("")
	Network.dev_night = "delivery"  # dev flags are read after heist.gd built its first level
	assert_true(nights.replan_needed())
	heist.set_seed(0)
	assert_eq(heist.get_nights().night_id(), "delivery", "the same seed is rebuilt with it")
	assert_false(heist.get_nights().replan_needed())


# --- Armoured delivery ------------------------------------------------------------------------

func test_delivery_adds_a_van_bonus_cash_and_a_guard() -> void:
	_make("")
	var line: int = heist.score_line()
	var guards: int = heist.get_guards().size()
	var bags: int = heist.get_bags().size()
	await after_each()
	_make("delivery")
	assert_not_null(heist.level.find_child("CourierVan", true, false))
	assert_eq(heist.get_guards().size(), guards + 1, "one more guard")
	assert_not_null(heist.level.find_child("GuardCourier", true, false))
	assert_eq(heist.get_bags().size(), bags + NightDelivery.BAGS)
	assert_eq(heist.score_line(), line, "bonus cash doesn't move the score line")
	var d: NightDelivery = nights.night
	heist.start_heist()
	var total := 0
	for b in d.bags:
		assert_true(heist.level.is_restricted(b.global_position), "out back is staff only")
		assert_eq(heist.get_interaction("item:" + b.name, my_id).get("prompt"), "Grab loot ($1,500)")
		b.carried_by = my_id
		heist._secure(b)
		total += b.value
	assert_eq(heist.cash, total, "it counts towards the take")
	assert_eq(total, NightDelivery.BAGS * NightDelivery.BAG_VALUE)
	heist.restart_heist()
	for b in d.bags:
		assert_false(b.secured, "Play again: back on the cart")
		assert_eq(b.position, b.home)
	assert_eq(heist.cash, 0)


func test_delivery_keeps_the_npc_budget() -> void:
	# A layout with an alley or basement guard posts him at the van instead of adding one.
	for s in [2, 4, 6, 8, 10, 12]:
		_make("delivery", s)
		var d: NightDelivery = nights.night
		if heist.level.find_child("GuardCourier", true, false) == null:
			assert_true(str(d.guard.name) in NightDelivery.ROVERS, "seed %d: %s minds the van" % [s, d.guard.name])
			assert_eq(d.guard.waypoints.size(), NightDelivery.BEAT.size())
			assert_almost_eq(d.guard.position.y, 0.0, 0.01, "up in the lane")
			assert_almost_eq(d.guard.position.z, NightDelivery.BEAT[0].z, 0.01)
			return
		await after_each()
	fail_test("no layout with an alley or basement guard in seeds 2..12")


# --- Power cut -----------------------------------------------------------------------------------

func test_power_cut_timeline() -> void:
	_make("power_cut")
	var pc: NightPowerCut = nights.night
	heist.start_heist()
	assert_between(pc.fire_at, NightPowerCut.FIRE_MIN, NightPowerCut.FIRE_MAX)
	heist.heist_seconds = pc.fire_at - NightPowerCut.WARN_TIME - 1.0
	pc.tick(0.1)
	assert_eq(nights.stage, BankNights.Stage.WAIT)
	heist.heist_seconds = pc.fire_at - NightPowerCut.WARN_TIME
	pc.tick(0.1)
	assert_eq(nights.stage, BankNights.Stage.WARN, "the lights flicker first")
	assert_string_contains(heist.banner_extras(my_id)[0], "flickering")
	watch_signals(heist)
	pc.tick(NightPowerCut.WARN_TIME)
	assert_eq(nights.stage, BankNights.Stage.ON)
	assert_almost_eq(nights.left, NightPowerCut.DURATION, 0.01)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["night_power_cut", {}])
	assert_string_contains(heist.banner_extras(my_id)[0], "POWER CUT")
	pc.tick(NightPowerCut.DURATION + 0.1)
	assert_eq(nights.stage, BankNights.Stage.OVER, "and the power comes back")
	assert_eq(heist.banner_extras(my_id).size(), 0)
	pc.tick(500.0)
	assert_eq(nights.stage, BankNights.Stage.OVER, "once a heist")


func test_power_cut_is_dark_blinds_cameras_and_shortens_sight() -> void:
	_make("power_cut")
	var pc: NightPowerCut = nights.night
	heist.start_heist()
	var day := Lighting.params(0.0, false, 0.0)
	assert_eq(nights.light_params(day.duplicate()).sun_energy, day.sun_energy, "lit until it goes")
	_run_to_on()
	assert_true(nights.is_on("power_cut"))
	for c in heist._cameras:
		assert_true(c.is_jammed(), "%s is down" % c.name)
	pc.show(10.0)
	assert_almost_eq(nights.dark, 1.0, 0.001)
	var night := nights.light_params(day.duplicate())
	assert_almost_eq(float(night.sun_energy), float(day.sun_energy) * NightPowerCut.DARK_LEVEL, 0.001)
	assert_almost_eq(float(night.ambient_energy), float(day.ambient_energy) * NightPowerCut.DARK_LEVEL, 0.001)
	assert_lt(float(night.fittings_energy), 0.1, "the ceiling panels are off")
	assert_gt(pc._lamps.size(), 0, "the bank's own lamps")
	for lamp: Light3D in pc._lamps:
		assert_almost_eq(lamp.light_energy, float(pc._lamps[lamp]) * NightPowerCut.DARK_LEVEL, 0.001)
		assert_false(lamp.get_parent() in heist.get_guards(), "not the guards' torches")
	var g = heist.get_guards()[0]
	assert_eq(g.view_scale, NightPowerCut.TORCH_VIEW, "by torch he sees less far")
	# Out on the open street, looking down -z at someone 80 % of his range away.
	g.global_position = Vector3(-12, 0, 17)
	g.rotation = Vector3.ZERO
	me.global_position = g.global_position + Vector3(0, 0, -GuardScript.VIEW_RANGE * 0.8)
	heist.unmasked_ids = PackedInt32Array()
	await wait_physics_frames(2)
	assert_false(g.can_spot(me), "out of the torch's reach")
	g.view_scale = 1.0
	assert_true(g.can_spot(me), "with the lights on he'd see that far")
	# The power returns: everything back.
	pc.tick(NightPowerCut.DURATION + 0.1)
	pc.show(10.0)
	assert_eq(nights.dark, 0.0)
	assert_eq(g.view_scale, 1.0)
	for lamp: Light3D in pc._lamps:
		assert_almost_eq(lamp.light_energy, float(pc._lamps[lamp]), 0.001)


func test_power_cut_stops_the_drill_and_the_laptop() -> void:
	_make("power_cut")
	heist.start_heist()
	_hold("drill")
	me.global_position = heist.vault_door_position() + Vector3(0, -1.5, 1.5)
	assert_eq(heist.get_interaction("vault", my_id).get("prompt"), "Drill the vault door")
	_run_to_on()
	var offer: Dictionary = heist.get_interaction("vault", my_id)
	assert_true(offer.get("info_only", false), "no power: nothing to hold")
	assert_string_contains(offer.prompt, "No power")
	heist.request_interact("vault")
	assert_false(heist.vault_open, "and the host agrees")
	_hold("laptop")
	assert_true(heist.get_interaction("panel", my_id).get("info_only", false), "the panel is dead")
	_hold("lockpicks")
	assert_eq(heist.get_interaction("office_door", my_id).get("prompt"), "Pick the lock", "hand tools still work")
	_hold("drill")
	nights.night.tick(NightPowerCut.DURATION + 0.1)
	assert_eq(heist.get_interaction("vault", my_id).get("prompt"), "Drill the vault door", "the power's back: drill away")
	var heat: DrillHeat = heist.get_drill_heat()
	heat.process_mode = Node.PROCESS_MODE_DISABLED
	for cycle in 20:  # drill carefully on the host (tools with personality)
		if heist.vault_open:
			break
		heist.request_action_start("drill:vault", 0)
		for i in 40:
			heat.host_step(0.05)
		heist.request_action_end()
		for i in 12:
			heat.host_step(0.05)
	assert_true(heist.vault_open, "the heist can still be won")


func test_power_cut_play_again_puts_the_lights_back() -> void:
	_make("power_cut")
	var pc: NightPowerCut = nights.night
	heist.start_heist()
	_run_to_on()
	pc.show(10.0)
	heist.restart_heist()
	assert_eq(nights.stage, BankNights.Stage.WAIT)
	assert_eq(nights.left, 0.0)
	pc.show(10.0)
	assert_eq(nights.dark, 0.0)
	assert_eq(heist.get_guards()[0].view_scale, 1.0)
	assert_false(heist._cameras[0].is_jammed())
	heist.start_heist()
	assert_between(pc.fire_at, NightPowerCut.FIRE_MIN, NightPowerCut.FIRE_MAX)
	_run_to_on()
	assert_true(nights.is_on("power_cut"), "and it goes again next heist")


func test_power_cut_flicker_is_slow() -> void:
	assert_lt(NightPowerCut.FLICKER_HZ, 3.0, "accessibility: nothing flashes faster than 3 Hz")
	assert_eq(NightPowerCut.dark_for(BankNights.Stage.WAIT, 0.0), 0.0)
	assert_eq(NightPowerCut.dark_for(BankNights.Stage.ON, 10.0), 1.0)
	assert_eq(NightPowerCut.dark_for(BankNights.Stage.OVER, 0.0), 0.0)


# --- Birthday party ------------------------------------------------------------------------------

func test_party_gathers_people_on_the_mezzanine() -> void:
	_make("party")
	var p: NightParty = nights.night
	assert_not_null(heist.level.find_child("PartyTable", true, false))
	assert_eq(p.balloons.size(), NightParty.BALLOONS.size())
	for c in heist.get_civilians():
		if NightParty.GUESTS.has(str(c.name)):
			assert_almost_eq(c.position.y, UP, 0.01, "%s is upstairs" % c.name)
			assert_lt(c.position.x, -9.0, "on the west wing")
			assert_eq(c.wander.size(), 2)
	var g: Node3D = heist.level.find_child("GuardUpper", true, false)
	assert_almost_eq(g.position.y, UP, 0.01)
	assert_eq(g.waypoints.size(), 2, "the upstairs guard minds the party")
	heist.restart_heist()
	assert_lt(g.position.x, -9.0, "Play again: still at the party")
	for c in heist.get_civilians():
		if NightParty.GUESTS.has(str(c.name)):
			assert_almost_eq(c.position.y, UP, 0.01)


func test_party_mirrors_with_the_layout() -> void:
	_make("party", 1)
	var p: NightParty = nights.night
	assert_gt(p.cake.position.x, 9.0, "the mirrored layout has it on the other wing")
	assert_gt(p.balloons[0].position.x, 9.0)


func test_the_cake_is_a_pointless_bonus() -> void:
	_make("")
	var line: int = heist.score_line()
	await after_each()
	_make("party")
	var p: NightParty = nights.night
	assert_eq(heist.score_line(), line, "not part of the score line")
	heist.start_heist()
	assert_eq(heist.get_interaction("item:Cake", my_id).get("prompt"), "Steal the cake ($50)")
	assert_true(p.cake.light, "no slower for a cake")
	p.cake.carried_by = my_id
	heist._secure(p.cake)
	assert_eq(heist.cash, NightParty.CAKE_VALUE)
	heist.restart_heist()
	assert_false(p.cake.secured)
	assert_eq(p.cake.position, p.cake.home, "back on the table")


func test_popping_a_balloon_is_a_bang() -> void:
	_make("party")
	var p: NightParty = nights.night
	heist.start_heist()
	me.global_position = p.balloons[0].global_position + Vector3(0.8, -1.75, 0)
	var offer: Dictionary = nights.get_interaction("balloon:0", my_id)
	assert_string_contains(offer.prompt, "Pop the balloon")
	assert_eq(offer.time, NightParty.POP_TIME)
	watch_signals(heist)
	nights.request_interact("balloon:0")
	assert_true(nights.is_marked(0))
	assert_signal_emitted_with_parameters(heist, "heist_event", ["balloon_popped", {"by": my_id, "balloon": "Balloon0"}])
	assert_true(nights.get_interaction("balloon:0", my_id).is_empty(), "once")
	var upper: Node = heist.level.find_child("GuardUpper", true, false)
	assert_true(upper.is_investigating(), "a lure: the guard by the party comes to look")
	var stared := 0
	for c in heist.get_civilians():
		if NightParty.GUESTS.has(str(c.name)):
			stared += 1 if c._curious_point != null else 0
	assert_eq(stared, NightParty.GUESTS.size(), "and the crowd is startled")
	p.show(0.1)
	assert_false(p.balloons[0].visible)
	assert_eq(p.balloons[0].collision_layer, 0, "nothing left to aim at")
	assert_true(p.balloons[1].visible)
	nights.request_interact("balloon:0")
	assert_eq(nights.marks.size(), 1)
	# Too far away: the host refuses.
	me.global_position = Vector3(0, 0, 3)
	nights.request_interact("balloon:1")
	assert_false(nights.is_marked(1))
	# Play again blows them back up.
	heist.restart_heist()
	assert_eq(nights.marks.size(), 0)
	p.show(0.1)
	assert_true(p.balloons[0].visible)
	assert_eq(p.balloons[0].collision_layer, 4)


func test_a_thrown_item_pops_a_balloon() -> void:
	_make("party")
	var p: NightParty = nights.night
	heist.start_heist()
	var item = heist.get_tools()[0]
	item.process_mode = Node.PROCESS_MODE_DISABLED
	item.thrown_by = my_id
	item.flying = true
	item.global_position = p.balloons[4].global_position + Vector3(2.0, 0, 0)
	p.tick(0.016)
	assert_false(nights.is_marked(4), "a miss")
	item.global_position = p.balloons[4].global_position + Vector3(0.3, 0.2, 0)
	p.tick(0.016)
	assert_true(nights.is_marked(4), "a hit")
	var hall: Node = heist.level.find_child("GuardHall", true, false)
	assert_true(hall.is_investigating(), "the hall's balloon lures the hall's guard")


func test_no_balloons_in_staging() -> void:
	_make("party")
	assert_true(nights.get_interaction("balloon:0", my_id).is_empty())
	nights.request_interact("balloon:0")
	assert_eq(nights.marks.size(), 0)


# --- Fire drill -----------------------------------------------------------------------------------

func test_fire_drill_sends_everyone_out_and_back() -> void:
	_make("fire_drill")
	var fd: NightFireDrill = nights.night
	heist.start_heist()
	assert_between(fd.fire_at, NightFireDrill.FIRE_MIN, NightFireDrill.FIRE_MAX)
	var before := {}
	for c in heist.get_civilians():
		before[c] = c.wander.duplicate()
	watch_signals(heist)
	_run_to_on()
	assert_true(nights.is_on("fire_drill"))
	assert_signal_emitted_with_parameters(heist, "heist_event", ["night_fire_bell", {}])
	assert_string_contains(heist.banner_extras(my_id)[0], "FIRE DRILL")
	for c in heist.get_civilians():
		assert_eq(c.wander.size(), 1, "%s has one place to be" % c.name)
		assert_gt(c.wander[0].z, 0.0, "out on the street")
		assert_false(heist.in_van_zone(c.wander[0]), "not in the van's zone")
	# Guards sweep once, a few seconds in.
	fd.tick(NightFireDrill.SWEEP_DELAY + 0.1)
	var sweeping := 0
	for g in heist.get_guards():
		sweeping += 1 if g.searching else 0
	assert_eq(sweeping, heist.get_guards().size(), "every guard searches his patch")
	for g in heist.get_guards():
		g._investigate_point = null
		g.searching = false
	fd.tick(1.0)
	for g in heist.get_guards():
		assert_false(g.searching, "once")
	fd.tick(NightFireDrill.DURATION)
	assert_eq(nights.stage, BankNights.Stage.OVER)
	for c in heist.get_civilians():
		assert_eq(c.wander, before[c], "%s goes back to what they were doing" % c.name)


func test_fire_drill_bare_faces_blend_in_and_masks_stand_out() -> void:
	_make("fire_drill")
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array([my_id])
	me.global_position = Vector3(8, 0, -12)  # the antechamber: staff only
	assert_eq(heist.spot_factor(me), HeistScript.TRESPASS_RATE, "a trespasser, as ever")
	assert_true(heist.trespassing(my_id))
	_run_to_on()
	assert_eq(heist.spot_factor(me), 0.0, "in the drill: one of the crowd, even back here")
	assert_false(heist.trespassing(my_id), "and the HUD doesn't say otherwise")
	_hold("drill")
	assert_eq(heist.spot_factor(me), HeistScript.TRESPASS_RATE, "not while carrying a drill about")
	_hold("")
	# Masked: fine alone, conspicuous where the crowd can see.
	heist.unmasked_ids = PackedInt32Array()
	assert_eq(heist.spot_factor(me), 1.0, "nobody looking (a wall between): as usual")
	var c: Node3D = heist.level.find_child("Customer1", true, false)
	c.rotation = Vector3.ZERO  # looking down -z, into the hall
	me.global_position = c.global_position + Vector3(0, 0, -3)
	await wait_physics_frames(2)
	assert_eq(heist.spot_factor(me), NightFireDrill.MASK_FACTOR, "a mask in front of the crowd stands out")
	me.global_position = Vector3(0, UP, -9)
	await wait_physics_frames(2)
	assert_eq(heist.spot_factor(me), 1.0, "upstairs, out of their sight: as usual")
	nights.night.tick(NightFireDrill.DURATION + 0.1)
	me.global_position = c.global_position + Vector3(0, 0, -3)
	await wait_physics_frames(2)
	assert_eq(heist.spot_factor(me), 1.0, "after the drill: as usual")


func test_an_alarm_ends_or_cancels_the_drill() -> void:
	_make("fire_drill")
	var fd: NightFireDrill = nights.night
	heist.start_heist()
	var home: Array = heist.get_civilians()[0].wander.duplicate()
	_run_to_on()
	heist.raise_alarm("test")
	fd.tick(0.1)
	assert_eq(nights.stage, BankNights.Stage.OVER, "a real alarm: the drill is off")
	assert_eq(heist.get_civilians()[0].wander, home)
	# The alarm first: it never starts.
	heist.restart_heist()
	heist.start_heist()
	heist.raise_alarm("test")
	_run_to_on()
	assert_eq(nights.stage, BankNights.Stage.OVER)
	assert_eq(heist.get_civilians()[0].wander, home, "nobody was sent anywhere")


func test_fire_drill_play_again_sends_everyone_home() -> void:
	_make("fire_drill")
	heist.start_heist()
	var home: Array = heist.get_civilians()[0].wander.duplicate()
	_run_to_on()
	assert_ne(heist.get_civilians()[0].wander, home)
	heist.restart_heist()
	assert_eq(nights.stage, BankNights.Stage.WAIT)
	assert_eq(heist.get_civilians()[0].wander, home)
	heist.unmasked_ids = PackedInt32Array([my_id])
	me.global_position = Vector3(8, 0, -12)
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array([my_id])
	assert_eq(heist.spot_factor(me), HeistScript.TRESPASS_RATE, "no leftover blending in")


# --- Soft-locks -----------------------------------------------------------------------------------

func test_every_way_in_still_works_on_every_night() -> void:
	for id in BankNights.IDS:
		for s in [0, 1]:
			_make(id, s)
			await wait_physics_frames(2)
			var lvl: Level = heist.level
			for a in lvl.approaches():
				assert_eq(ApproachCheck.open_gates(lvl, a, true), [] as Array[String], "%s seed %d %s: its gates exist" % [id, s, a.id])
				await wait_physics_frames(1)
				var leg := ApproachCheck.blocked_leg(lvl, a)
				var at := "" if leg < 0 else " (blocked from %s to %s)" % [ApproachCheck.point_of(a.path[leg - 1]), ApproachCheck.point_of(a.path[leg])]
				assert_eq(leg, -1, "%s seed %d: %s is walkable%s" % [id, s, a.id, at])
				ApproachCheck.open_gates(lvl, a, false)
				await wait_physics_frames(1)
			await after_each()


func test_the_heist_still_ends_both_ways_on_every_night() -> void:
	for id in BankNights.IDS:
		_make(id)
		heist.start_heist()
		assert_eq(heist.state, HeistScript.State.CASING, id)
		var bag = heist.get_bags()[0]
		bag.carried_by = my_id
		heist._secure(bag)
		assert_gt(heist.cash, 0)
		me.global_position = Vector3(0, 0, 6)  # the green zone
		assert_string_starts_with(heist.get_interaction("van", my_id).get("prompt", ""), "Leave in the van", "%s: it can be won" % id)
		heist.raise_alarm("test")
		assert_eq(heist.state, HeistScript.State.ALARM)
		heist.time_left = 0.0
		heist._physics_process(0.016)
		heist.assault_left = 0.0
		heist._physics_process(0.016)
		assert_eq(heist.state, HeistScript.State.FAILED, "%s: and lost" % id)
		heist.restart_heist()
		assert_eq(heist.state, HeistScript.State.STAGING)
		assert_eq(nights.stage, BankNights.Stage.WAIT)
		assert_eq(nights.marks.size(), 0)
		await after_each()


func test_a_new_layout_takes_the_old_night_with_it() -> void:
	_make("party")
	Network.dev_night = ""
	heist.restart_heist(4)  # Play again on a new layout
	nights = heist.get_nights()
	assert_eq(nights.night_id(), BankNights.pick("bank", 4))
	assert_eq(nights.key, "bank/4/" + BankNights.pick("bank", 4))
	if nights.night_id() != "party":
		assert_null(heist.level.find_child("PartyTable", true, false), "the party went with the old level")
		assert_null(heist.level.find_child("Cake", true, false))


## The power cut stops the heat-meter drill too (tools with personality): the
## prompt says "No power", and a drill already running on the host stops.
func test_power_cut_stops_a_running_drill() -> void:
	_make("power_cut")
	heist.start_heist()
	_hold("drill")
	me.global_position = Vector3(8, 0.1, -12.8)  # at the vault door (seed 0)
	var heat: DrillHeat = heist.get_drill_heat()
	heat.process_mode = Node.PROCESS_MODE_DISABLED
	heist.request_action_start("drill:vault", 0)
	heat.host_step(0.5)
	assert_eq(int(heat._state_of("vault").by), my_id, "drilling before the cut")
	_run_to_on()
	heat.host_step(0.1)
	assert_eq(int(heat._state_of("vault").by), 0, "the cut stops the drill")
	assert_true(heist.get_interaction("vault", my_id).get("info_only", false), "and the prompt says there's no power")
