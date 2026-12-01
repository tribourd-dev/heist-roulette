extends GutTest
## Gear perks (#231): bought and equipped like cosmetics, public, and each one's
## effect on the rules.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const ProfileScript := preload("res://scripts/autoload/profile.gd")

var heist: Node
var me: Node3D


## A stand-in player with a public profile, like player.gd publishes.
class PerkPlayer extends Node3D:
	var public_profile := {}
	var gait := 0
	var crouching := false


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = PerkPlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	me.global_position = Vector3(30, 0, 30)
	heist.reset_state()
	heist.casing_enabled = true
	heist.start_heist()
	for g in heist.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED


func _equip(id: String) -> void:
	me.public_profile = {"perk": id}


func test_catalogue_perks_match_the_rules() -> void:
	var ids := Unlocks.ids_of("perk")
	assert_eq(ids.size(), Perks.IDS.size())
	for id in Perks.IDS:
		var d := Unlocks.get_def(id)
		assert_eq(d.kind, "perk", id)
		assert_true(d.has("text") and d.text != "", id + " says what it does")
		assert_gt(int(d.rank), 1, id + " is earned, not a starter")


func test_perks_unlock_by_rank_and_cash() -> void:
	var poor := {"xp": 0, "cash": 0, "owned": []}
	assert_ne(Unlocks.can_buy(poor, "perk_pack_mule"), "", "rank 1 can't buy it")
	var rich := {"xp": Progression.xp_for_rank(20), "cash": 100000, "owned": []}
	assert_eq(Unlocks.can_buy(rich, "perk_pack_mule"), "")


func test_old_saves_get_an_empty_perk_slot() -> void:
	var old := {"version": 1, "cash": 10, "xp": 5, "equipped": {"mask": "mask_clown"}}
	var d: Dictionary = ProfileScript.migrate(old)
	assert_eq(d.equipped.get("perk", null), "", "no perk until you pick one")
	assert_eq(d.equipped.mask, "mask_clown", "nothing else lost")


func test_soft_soles_quiet_the_walk_only() -> void:
	assert_eq(Perks.walk_radius(Footsteps.WALK_RADIUS, true), Perks.SOFT_SOLES_WALK)
	assert_eq(Perks.walk_radius(Footsteps.WALK_RADIUS, false), Footsteps.WALK_RADIUS)
	var fs: Footsteps = heist.get_node("Footsteps")
	me.global_position = Vector3(0, 0, -5)
	heist.unmasked_ids = PackedInt32Array()  # masked: footsteps count
	me.gait = Footsteps.GAIT_WALK
	_equip("")
	fs.sample(0.25)
	assert_eq(fs.noise_of(me.name.to_int()), Footsteps.WALK_RADIUS, "an ordinary walk")
	_equip("perk_soft_soles")
	fs.sample(0.25)
	assert_eq(fs.noise_of(me.name.to_int()), Perks.SOFT_SOLES_WALK)
	me.gait = Footsteps.GAIT_SPRINT
	fs.sample(0.25)
	assert_eq(fs.noise_of(me.name.to_int()), Footsteps.SPRINT_RADIUS, "a sprint is as loud as ever")


func test_smooth_talker_halves_trespass_suspicion() -> void:
	var id := me.name.to_int()
	if not heist.is_unmasked(id):
		heist.unmasked_ids.append(id)
	me.global_position = Vector3(0, 0, -15)  # the bank's back rooms: staff only
	_equip("")
	var base: float = heist.spot_factor(me)
	assert_gt(base, 0.0)
	_equip("perk_smooth_talker")
	assert_almost_eq(heist.spot_factor(me), base * Perks.SMOOTH_TALKER, 0.0001)


func test_quick_hands_speeds_up_loot_pickup() -> void:
	heist.unmasked_ids = PackedInt32Array()
	var bag: Node3D = heist.level.bags[0]
	var target := "item:" + bag.name
	_equip("")
	var base: float = heist.get_interaction(target, me.name.to_int()).time
	_equip("perk_quick_hands")
	assert_almost_eq(heist.get_interaction(target, me.name.to_int()).time, base * Perks.QUICK_HANDS, 0.001)


func test_cool_head_slows_the_witness_meter() -> void:
	var civ: Civilian = null
	for c in heist.get_civilians():
		if not c.staff:
			civ = c
	var id := me.name.to_int()
	_equip("")
	civ.witness = 0.0
	civ.cstate = Civilian.CState.IDLE
	civ._think(0.3, id)
	var plain := civ.witness
	assert_gt(plain, 0.0, "the meter moved at all")
	_equip("perk_cool_head")
	civ.witness = 0.0
	civ.cstate = Civilian.CState.IDLE
	civ._think(0.3, id)
	assert_almost_eq(civ.witness, plain / Perks.COOL_HEAD, 0.001)


func test_van_hold_is_short_during_the_alarm() -> void:
	heist.unmasked_ids = PackedInt32Array()
	heist.cash = 1000
	assert_eq(heist.get_interaction("van", me.name.to_int()).time, HeistScript.VAN_TIME)
	heist.raise_alarm("test")
	heist.engine_left = 0.0  # past the flooded engine (loud balance, test_loud_balance.gd)
	assert_eq(heist.get_interaction("van", me.name.to_int()).time, HeistScript.VAN_ALARM_TIME)


func test_unknown_perk_ids_do_nothing() -> void:
	_equip("perk_everything")
	assert_eq(Perks.perk_of(me), "")


func test_a_perk_can_be_taken_off_but_not_mid_heist() -> void:
	await get_tree().process_frame  # earlier tests' heists are freed by now
	var prof: Node = ProfileScript.new()
	prof.path = "user://test_perks_profile.json"
	add_child_autofree(prof)  # loads (or makes) its save on _ready
	prof.data = ProfileScript.fresh()
	prof.data.owned.append("perk_cool_head")
	heist.reset_state()  # staging: the locker is open for business
	assert_true(prof.equip("perk_cool_head"))
	assert_eq(prof.data.equipped.perk, "perk_cool_head")
	assert_true(prof.equip("perk_cool_head"), "a second press takes it off")
	assert_eq(prof.data.equipped.perk, "")
	heist.start_heist()
	assert_false(prof.equip("perk_cool_head"), "locked in once the heist starts")
	assert_eq(prof.data.equipped.perk, "")
	DirAccess.remove_absolute(prof.path)


func test_the_van_prompt_counts_who_is_aboard() -> void:
	heist.unmasked_ids = PackedInt32Array()
	heist.cash = 1000
	me.global_position = Vector3(0, 0, 5.5)  # in the green zone
	assert_string_contains(heist.get_interaction("van", me.name.to_int()).prompt, "1 of 1 aboard")
