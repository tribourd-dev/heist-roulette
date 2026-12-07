extends GutTest
## The High Street Branch's links between storeys (#596): every flight, the
## crawl, the hatch, the old mine's inclines and the hole up through the vault's
## floor (#830) and the fire escape is walkable (an ApproachCheck capsule sweep
## along a path through it, on the built level, layouts 0 and 1), the flights
## aren't too steep, and the loot shafts are too narrow for a player.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const B1 := -3.7
const B2 := -7.4
const ONE := 3.7
const ROOF := 7.4

## The links, as paths (unmirrored; ApproachCheck's marks).
const PATHS := {
	"grand stair (hall to the mezzanine)": [Vector3(0, 0, -8), Vector3(-7.5, 0, -8), Vector3(-18.5, ONE, -8), Vector3(-20.5, ONE, -8)],  # #847: along the west side
	"staff stair (B2 to the roof)": [Vector3(13.25, B2, -26), Vector3(13.25, B2, -33), Vector3(15.75, B2, -33), Vector3(15.75, B2, -32),
		Vector3(15.75, B1, -24), Vector3(15.75, B1, -23), Vector3(13.25, B1, -23), Vector3(13.25, B1, -24),
		Vector3(13.25, 0, -32), Vector3(13.25, 0, -33), Vector3(15.75, 0, -33), Vector3(15.75, 0, -32),
		Vector3(15.75, ONE, -24), Vector3(15.75, ONE, -23), Vector3(13.25, ONE, -23), Vector3(13.25, ONE, -24),
		Vector3(13.25, ROOF, -32), Vector3(13.25, ROOF, -33), Vector3(15.75, ROOF, -33), Vector3(15.75, ROOF, -24)],
	"vault stair (antechamber, checkpoint, vault lobby)": [Vector3(7, 0, -19), Vector3(6.5, 0, -21.4), Vector3(6.5, 0, -22), Vector3(6.5, B1, -30),
		Vector3(6.5, B1, -31), Vector3(8.6, B1, -31), Vector3(8.6, B1, -23.2), Vector3(10.5, B1, -23.2), Vector3(10.5, B1, -24),
		Vector3(10.5, B2, -32), Vector3(10.5, B2, -34), Vector3(6, B2, -28)],
	"deposit stair (loans to B1)": [Vector3(18.5, 0, -2), Vector3(18.5, 0, -4), Vector3(18.5, B1, -12), Vector3(18.5, B1, -14), Vector3(13, B1, -10)],
	"fire escape (yard to the roof)": [Vector3(26, 0, -33), Vector3(23, 0, -33), Vector3(23, 0, -32), Vector3(23, ROOF, -18), Vector3(23, ROOF, -17), Vector3(20, ROOF, -17)],
}

## The night shift's way down to the workings' mouth (the freezer's hatch, the wine cellar, the boards);
## then HSMineBreach's walk down the mine and up through the vault's floor (#830).
const NIGHT_SHIFT_HEAD := [Vector3(-24, 0, -16), Vector3(-24, 0, -21.2),
	Vector3(-24, 0, -22.8), Vector3(-23.5, 0, -23.9), [Vector3(-23.5, 0.3, -24.8), "drop"], [Vector3(-23.5, 0.3, -25.3), "drop"],
	[Vector3(-23.5, B1, -25.3), "climb"], Vector3(-23.5, B1, -24.4), Vector3(-28, B1, -24.4), Vector3(-28, B1, -25.2),
	# (#863: west of the barrier, onto the haulage road, along it to the squeeze under the roof fall)
	Vector3(-28, B1, -26.8), Vector3(-27.4, B1, -30.3), Vector3(HSMineshaft.MAIN_X, B1, -31.3), Vector3(HSMineshaft.MAIN_X, B1, -34.6),
	[Vector3(-22.8, B1, HSMineshaft.SQUEEZE_Z), "crouch"]]

var heist
var lvl: Level


## Every link's path by name, the night shift's built from HSMineBreach's.
func _paths() -> Dictionary:
	var out := PATHS.duplicate()
	var ns: Array = NIGHT_SHIFT_HEAD.duplicate()
	ns.append_array(HSMineBreach.walk_down(Vector3(-21.2, B1, HSMineshaft.SQUEEZE_Z)))
	ns.append_array(HSMineBreach.climb_up())
	out["the night shift (freezer hatch, wine cellar, boards, workings, the mine, up through the vault's floor)"] = ns
	return out


func _load(seed: int) -> void:
	if heist != null:
		_unload()
		await wait_physics_frames(2)
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist.layout_seed = seed
	heist._swap_level("high_street")
	lvl = heist.level
	await wait_physics_frames(3)


func _unload() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	heist = null


func after_all() -> void:
	if heist != null:
		_unload()
	await wait_physics_frames(2)


func test_stairs_not_too_steep() -> void:
	for s: Dictionary in HSLinks.STAIRS:
		assert_lte(Level.stairs_deg(s.low, s.high), Level.MAX_STAIRS_DEG, "%s: walkable" % s.id)


func test_openings_cut_their_floor() -> void:
	# The staff stair's flights open the floor above their top part only.
	assert_eq(HSLinks.holes_on(0).size(), 5, "the ground opens for the staff, vault and deposit stairs, the freezer's hatch and the old coal shaft (#830)")
	assert_true(HSMineBreach.BREACH in HSLinks.holes_on(-2), "and the vault's floor over the mine")
	var h := HSLinks.stair_hole(HSLinks.STAIRS[2])  # B1 up to G, top at z -32
	assert_almost_eq(h.position.x, 12.0, 0.01)
	assert_almost_eq(h.end.x, 14.5, 0.01)
	assert_almost_eq(h.position.y, -32.0, 0.01, "open to the top")
	assert_gt(h.end.y, -27.5, "where a head would meet the floor")
	assert_lt(h.end.y, -25.5, "not all the way down: the landing stays")
	assert_eq(HSLinks.stair_rails(HSLinks.STAIRS[0]).size(), 0, "the grand stair rises through the atrium: no opening")


func test_dumbwaiter_is_loot_only() -> void:
	for sh: Array in HSLinks.SHAFTS:
		var r: Rect2 = sh[1]
		assert_lt(maxf(r.size.x, r.size.y), 0.8, "narrower than a player")


func test_links_walkable_both_layouts() -> void:
	for seed in [0, 1]:
		await _load(seed)
		assert_eq(lvl.mirrored, seed == 1, "layout %d" % seed)
		# The vault's gates open (this checks the links, not the layers: test_high_street_layers.gd).
		var gates: Array = ["day_gate", HSCafeBack.HATCH_ID, HSCafeBack.BOARDS_ID, HSVaultFloor.ID]
		for g: Array in HSLayers.DOOR_GATES:
			gates.append(g[3])
		ApproachCheck.open_gates(lvl, {"gates": gates})
		await wait_physics_frames(2)
		var paths := _paths()
		for name: String in paths:
			var leg := ApproachCheck.blocked_leg(lvl, {"path": paths[name]})
			assert_eq(leg, -1, "layout %d, %s: clear (blocked at leg %d)" % [seed, name, leg])
