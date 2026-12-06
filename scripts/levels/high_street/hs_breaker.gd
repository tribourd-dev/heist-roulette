class_name HSBreaker
extends "res://scripts/levels/grand_bank/roles/pln_breaker.gd".PlnBreaker
## High Street's plant-room breaker, on the roof (The Night Shift, #612): the
## Grand Bank's breaker (PlnBreaker: hold E 3 s, every camera dark and the
## building on emergency lighting for 60 s, once a heist, a thunk heard 10 m
## off) under High Street's lever id, checked by the nearest guard on duty
## other than the checkpoint's (he stands his post).
## Placed by HSRouteProps; Play again resets it (HighStreetLevel.reset_target).
## Its look is the painted props' cabinet (#748, hs_public_props_5.glb) when that
## file is in the build, else the two boxes.

## The kit's kind (HSArtProps).
const LOOK := "breaker"


func _init() -> void:
	super._init()
	lever_id = "plt_breaker"
	checker = ""


func build_look() -> void:
	if HSArtProps.available() and HSArtProps.has(LOOK):  # #748: the kit's cabinet, its handle part of it; the target is as it was
		var mi := MeshInstance3D.new()
		mi.name = "BreakerBox"  # i18n-ignore (node names)
		mi.mesh = HSArtProps.mesh_of(LOOK, Transform3D.IDENTITY, mirrored)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		target_body("plt_breaker", "Breaker", Vector3(0, 1.1, 0.25), Vector3(0.9, 0.8, 0.3))  # i18n-ignore (node names)
		return
	boxes("BreakerBox", [[Vector3(0, 0.9, 0), Vector3(0.9, 1.8, 0.4)]], Color(0.45, 0.47, 0.45), false, 30.0)  # i18n-ignore (node names)
	boxes("BreakerHandle", [[Vector3(0.25, 1.2, 0.26), Vector3(0.08, 0.35, 0.08)]], Color(0.85, 0.15, 0.1), false, 30.0)  # i18n-ignore (node names)
	target_body("plt_breaker", "Breaker", Vector3(0, 1.1, 0.25), Vector3(0.9, 0.8, 0.3))  # i18n-ignore (node names)


func checker_guard() -> Node3D:
	return nearest_but_the_post(lvl, spot())


## The nearest guard on duty to `at`, never the checkpoint's (HSLayers'
## CheckpointGuard): a lever's checker on High Street. Null if none.
static func nearest_but_the_post(level: Level, at: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for g in level.guards:
		if not is_instance_valid(g) or g.is_out() or str(g.name) == "CheckpointGuard":
			continue
		var d: float = (g as Node3D).global_position.distance_to(at)
		if d < best_d:
			best_d = d
			best = g
	return best


## Put a breaker on High Street at unmirrored floor point `at` (GBLever.add
## without the Grand Bank's set pieces).
static func place(lvl: HighStreetLevel, at: Vector3) -> HSBreaker:
	var b := HSBreaker.new()
	b.name = "PlantBreaker"
	b.heist = lvl.heist
	b.lvl = lvl
	b.mirrored = lvl.mirrored
	b.clock = lvl.clock
	b.position = lvl._m(at)
	b.build_look()
	lvl.add_child(b, true)
	return b
