extends GutTest
## Slip and trip (#337): the mop bucket leaves a spill, a knocked-over bucket
## spreads it, and a fallen prop lies in the way. Sprinting over one trips you:
## a quiet knock-down: you ragdoll along your run, drop what you carry and get
## up where you land. Walking or crouching is safe; one trip per player per 3 s.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	var gait := Footsteps.GAIT_STILL
	var crouching := false
	var net_position := Vector3.ZERO

	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: FakePlayer
var st: SlipTrip


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(-14, 0, -20)
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
		c.global_position = Vector3(14, 0, -20)
	st = heist.get_slip_trip()
	me.global_position = Vector3(30, 0.1, 30)


func _id() -> int:
	return me.name.to_int()


# --- Pure rules ---------------------------------------------------------------

func test_a_sprint_over_a_hazard_trips() -> void:
	assert_true(SlipTrip.trips(0.3, 0.7, Footsteps.GAIT_SPRINT, false, 99.0))


func test_walking_or_crouching_never_trips() -> void:
	assert_false(SlipTrip.trips(0.0, 0.7, Footsteps.GAIT_WALK, false, 99.0))
	assert_false(SlipTrip.trips(0.0, 0.7, Footsteps.GAIT_STILL, false, 99.0))
	assert_false(SlipTrip.trips(0.0, 0.7, Footsteps.GAIT_SPRINT, true, 99.0), "crouched")


func test_off_the_hazard_or_too_soon_no_trip() -> void:
	assert_false(SlipTrip.trips(0.8, 0.7, Footsteps.GAIT_SPRINT, false, 99.0))
	assert_false(SlipTrip.trips(0.0, 0.7, Footsteps.GAIT_SPRINT, false, SlipTrip.COOLDOWN - 0.1))
	assert_true(SlipTrip.trips(0.0, 0.7, Footsteps.GAIT_SPRINT, false, SlipTrip.COOLDOWN))
	assert_eq(SlipTrip.COOLDOWN, 3.0)


func test_hazards_from_props() -> void:
	var hz := SlipTrip.hazards([
		{"name": "MopBucket", "pos": Vector3(1, 0, 1), "knocked": false, "carried": false, "fall_yaw": 0.0},
		{"name": "Plant", "pos": Vector3(5, 0, 5), "knocked": false, "carried": false, "fall_yaw": 0.0},
		{"name": "Bin", "pos": Vector3(8, 0, 8), "knocked": true, "carried": false, "fall_yaw": 0.0},
		{"name": "Chair", "pos": Vector3(9, 0, 9), "knocked": true, "carried": true, "fall_yaw": 0.0},
	])
	assert_eq(hz.size(), 2, "the bucket's spill and the fallen bin; standing or carried props aren't hazards")
	assert_eq(hz[0].kind, "spill")
	assert_almost_eq(float(hz[0].r), SlipTrip.SPILL_R, 0.001)
	assert_eq(hz[1].kind, "prop")


func test_a_knocked_bucket_spreads_the_spill() -> void:
	var hz := SlipTrip.hazards([{"name": "MopBucket", "pos": Vector3.ZERO, "knocked": true, "carried": false, "fall_yaw": 0.0}])
	var spill: Dictionary = hz.filter(func(h: Dictionary) -> bool: return h.kind == "spill")[0]
	assert_gt(float(spill.r), SlipTrip.SPILL_R)


# --- On the host ---------------------------------------------------------------

## The bank's mop bucket and the floor beside it.
func _spill() -> Dictionary:
	for h: Dictionary in st.current_hazards():
		if h.kind == "spill":
			return h
	return {}


func _sprint_over(gait := Footsteps.GAIT_SPRINT) -> void:
	var h := _spill()
	me.global_position = h.pos
	me.net_position = h.pos
	me.gait = gait
	await wait_physics_frames(3)


func test_the_bank_has_a_spill() -> void:
	assert_false(_spill().is_empty(), "the basement mop bucket")


func test_sprinting_over_the_spill_trips_and_drops_the_tool() -> void:
	var tool = heist.get_tools()[0]
	tool.carried_by = _id()
	assert_ne(heist.carried_tool(_id()), "", "holding a tool")
	var events := []
	heist.heist_event.connect(func(k: String, d: Dictionary) -> void: events.append([k, d]))
	await _sprint_over()
	assert_not_null(heist.get_limp_bodies().body_for(me), "flat on the floor: a ragdoll, not just a tipped view")
	assert_true(heist.get_knock_downs().is_down(me), "a knock-down: they get up again")
	assert_true(st.is_tripped(_id()), "the prompt says Slipped!")
	assert_eq(heist.carried_tool(_id()), "", "dropped it")
	assert_lt(Vector2(tool.global_position.x - me.global_position.x, tool.global_position.z - me.global_position.z).length(), 1.5,
		"lands within 1.5 m")
	assert_true(events.any(func(e: Array) -> bool: return e[0] == "tripped" and int(e[1].by) == _id() and e[1].on == "spill"))


func test_walking_over_it_is_safe() -> void:
	await _sprint_over(Footsteps.GAIT_WALK)
	assert_false(heist.get_punches().is_staggered(_id()))
	assert_false(st.is_tripped(_id()))


func test_once_every_three_seconds() -> void:
	await _sprint_over()
	assert_true(st.is_tripped(_id()))
	heist.get_punches().reset()  # back on their feet early
	me.global_position += Vector3(0, 0, 5)
	me.net_position = me.global_position
	await wait_physics_frames(2)
	await _sprint_over()
	assert_false(heist.get_punches().is_staggered(_id()), "too soon for another")


func test_a_fallen_prop_trips_a_sprinter() -> void:
	var prop: Prop = null
	for p in heist.level.props:
		if not str(p.name).begins_with("MopBucket"):
			prop = p
			break
	prop.knock(0, false)
	await wait_physics_frames(1)
	var at := Vector3.ZERO
	for h: Dictionary in st.current_hazards():
		if h.prop == str(prop.name):
			at = h.pos
	me.global_position = at
	me.net_position = at
	me.gait = Footsteps.GAIT_SPRINT
	await wait_physics_frames(3)
	assert_true(st.is_tripped(_id()))


func test_play_again_clears_it() -> void:
	await _sprint_over()
	heist.reset_state()
	assert_false(st.is_tripped(_id()))


func test_the_player_tips_and_the_reel_tells_it() -> void:
	assert_string_contains(FileAccess.get_file_as_string("res://scripts/gameplay/player.gd"), "trip.is_tripped(id)")
	var f := BlooperReel.new_facts()
	BlooperReel.record(f, "tripped", {"by": 1, "on": "spill"}, 30.0)
	var texts := []
	for c: Dictionary in BlooperReel.candidates(f, {"players": [{"id": 1, "name": "Mo"}], "duration": 90.0}):
		texts.append(I18n.show(c.text))
	assert_has(texts, "Mo went sprinting and fell flat.")


# --- Review fixes (#337) ---------------------------------------------------------

## The spill stays where the bucket stood, whatever happens to the bucket.
func test_the_spill_stays_at_the_buckets_home() -> void:
	var a := SlipTrip.hazards([{"name": "MopBucket", "pos": Vector3(4, 1, 4), "home": Vector3.ZERO, "knocked": true,
		"carried": true, "fall_yaw": 0.0, "size": Vector3(0.45, 0.6, 0.45)}])
	assert_eq(a.size(), 1)
	assert_lt(Vector2(a[0].pos.x, a[0].pos.z).length(), 2.0, "near home, not at the carried bucket")


## Crossing the small spill's middle doesn't knock the bucket over.
func test_the_spill_is_clear_of_the_buckets_bump_range() -> void:
	assert_gt(SlipTrip.SPILL_OFFSET, Prop.BUMP_RANGE + 0.4)


## A thrown prop lying somewhere else is still in the way; one in the air or in hands isn't.
func test_a_landed_prop_is_a_hazard_where_it_lies() -> void:
	var hz := SlipTrip.hazards([{"name": "Bin", "pos": Vector3(8, 0, 8), "home": Vector3.ZERO, "knocked": true,
		"carried": false, "fall_yaw": 0.0, "size": Vector3(0.5, 0.9, 0.5)}])
	assert_eq(hz.size(), 1)
	assert_gt(hz[0].pos.x, 7.0, "where it lies now")


## A fallen prop's zone is on its body, along the fall direction.
func test_a_fallen_props_zone_is_on_its_body() -> void:
	var hz := SlipTrip.hazards([{"name": "Plant", "pos": Vector3.ZERO, "home": Vector3.ZERO, "knocked": true,
		"carried": false, "fall_yaw": 0.0, "size": Vector3(0.5, 0.9, 0.5)}])
	assert_almost_eq(float(hz[0].pos.z), 0.25 + 0.45, 0.01, "base edge plus half its height, along +z (fall_yaw 0)")


## A remote player's item drops where they really are (their own position), not
## at the host's delayed copy.
func test_the_drop_is_at_the_players_own_position() -> void:
	var tool = heist.get_tools()[0]
	tool.carried_by = _id()
	var h := _spill()
	me.global_position = h.pos + Vector3(3, 0, 0)  # the host's copy, behind
	me.net_position = h.pos
	me.gait = Footsteps.GAIT_SPRINT
	await wait_physics_frames(3)
	assert_true(st.is_tripped(_id()))
	assert_lt(Vector2(tool.global_position.x - h.pos.x, tool.global_position.z - h.pos.z).length(), 1.5)


# --- A slip is a ragdoll ---------------------------------------------------------

## The shove follows the run (the player's forward, -z at yaw 0), and lifts.
func test_the_slip_shoves_along_the_run() -> void:
	var push := SlipTrip.slip_push(0.0)
	assert_lt(push.z, -1.0, "forward")
	assert_gt(push.y, 0.5, "and up")
	var turned := SlipTrip.slip_push(PI / 2.0)
	assert_lt(turned.x, -1.0, "facing -x: shoved along -x")


## Quiet, as the trip it replaced: no knock-down noise, no witnesses.
func test_a_slip_is_quiet() -> void:
	var noises: Array = []
	heist.noise_made.connect(func(p: Vector3, r: float, _w: bool) -> void: noises.append([p, r]))
	await _sprint_over()
	assert_true(heist.get_knock_downs().is_down(me))
	assert_eq(noises.filter(func(n: Array) -> bool: return float(n[1]) == KnockDowns.NOISE).size(), 0, "no knock-down noise")


## Your own doing: just up from a knock-down (immune to hits) still slips you flat.
func test_a_slip_ignores_the_get_up_immunity() -> void:
	heist.get_knock_downs()._up_at[me] = Time.get_ticks_msec() / 1000.0
	await _sprint_over()
	assert_not_null(heist.get_limp_bodies().body_for(me), "flat")


## No knock-down to be had: the old stumble instead, never nothing.
func test_no_knock_down_falls_back_to_the_stumble() -> void:
	var kd = heist._knock_downs
	heist._knock_downs = null
	await _sprint_over()
	heist._knock_downs = kd
	assert_null(heist.get_limp_bodies().body_for(me), "not flat")
	assert_true(heist.get_punches().is_staggered(_id()), "a stumble")
	assert_true(st.is_tripped(_id()))


## A slipped (or knocked-out) teammate: E ties them from the floor, T picks them
## up. No Grab (E) next to the carry: one way to hold a downed player.
func test_a_slipped_player_offers_tie_and_carry_not_grab() -> void:
	var mate := FakePlayer.new()
	mate.name = "2"
	heist.players_root.add_child(mate)
	mate.global_position = Vector3(31, 0.1, 31)
	var r: Node = load("res://scripts/gameplay/restraints.gd").new()
	r.heist = heist
	add_child_autofree(r)
	await _sprint_over()
	var target := "player:%d" % _id()
	var e: Dictionary = r.get_interaction(target, 2)
	assert_eq(str(e.get("hold_action", "")), "tie", "E: tie them up, not grab")
	assert_eq(float(e.get("time", 0.0)), r.LIMP_TIE_TIME, "quicker: they can't fight it")
	assert_eq(str(heist.get_take(target, 2).get("prompt", "")), tr("Pick them up"), "T: carry them")
	assert_eq(str(r.get_interaction("player:2", _id()).get("hold_action", "")), "",
		"and the one on the floor can't act")
	assert_false(heist.can_act(_id()), "flat: no actions (the host's gate)")


## The fall follows the run, sideways or backwards too, not the view.
func test_the_slip_follows_the_run_not_the_view() -> void:
	var push := SlipTrip.slip_push(0.0, Vector3(0.1, 0, 0))  # facing -z, strafing +x
	assert_gt(push.x, 1.0, "along the run")
	assert_almost_eq(push.z, 0.0, 0.01, "not where they look")


## A slip is no shield: getting up from one gives no knock-down immunity, and
## it's not a "knocked_down" (no thud on top of the slip's own sound).
func test_a_slip_gives_no_immunity_and_no_knock_down_event() -> void:
	var events := []
	heist.heist_event.connect(func(k: String, _d: Dictionary) -> void: events.append(k))
	await _sprint_over()
	assert_true(heist.get_knock_downs().is_down(me))
	heist.get_limp_bodies().wake(me)
	assert_false(heist.get_knock_downs().is_down(me), "up")
	assert_false(heist.get_knock_downs()._up_at.has(me), "no immunity")
	assert_has(events, "tripped")
	assert_does_not_have(events, "knocked_down")


## "Slipped!" stays while the body is still on the floor.
func test_slipped_lasts_until_up() -> void:
	await _sprint_over()
	await wait_seconds(SlipTrip.FALL_TIME + 0.2)
	if heist.get_limp_bodies().body_for(me) != null:
		assert_true(st.is_tripped(_id()), "still down: still Slipped!")
	heist.get_limp_bodies().wake(me)
	await wait_seconds(0.2)
	assert_false(st.is_tripped(_id()), "up: gone")


## Punched out (3 s), a crewmate can still be tied: from the floor, and the
## knock-out holds while the knot goes on (the saboteur doesn't get away).
func test_a_knocked_out_crewmate_is_tied_from_the_floor() -> void:
	var mate := FakePlayer.new()
	mate.name = "2"
	heist.players_root.add_child(mate)
	mate.global_position = Vector3(31, 0.1, 30)
	me.global_position = Vector3(30, 0.1, 30)
	var r: Node = load("res://scripts/gameplay/restraints.gd").new()
	r.heist = heist
	add_child_autofree(r)
	var pn = heist.get_punches()
	pn.knocked_out = {2: 0.5}
	assert_not_null(heist.get_limp_bodies().go_limp(mate), "limp")
	assert_eq(str(r.get_interaction("player:2", _id()).get("hold_action", "")), "tie")
	r._start_action(_id(), "tie", 2)
	await wait_seconds(1.0)
	assert_true(pn.is_knocked_out(2), "still out while being tied (0.5 s left when it began)")
	await wait_seconds(2.5 + 0.5)
	assert_true(r.is_tied(2), "tied")
