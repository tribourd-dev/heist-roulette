extends RefCounted
## PMP, the pump room (vault routes #492; spec section 3b): flood the gate
## hall. Hold E 4 s on the big valve and the gate hall next door floods for
## 45 s: its floor is a SlipTrip spill (sprint across it and you go down;
## walking or crouching is safe), and the booth guard leaves his booth to mop
## it (an errand to the gate hall: he still sees). Once a heist; the pipes
## groan 8 m off.
##
## Guards don't slip: SlipTrip only trips players (the spec's "guards slip"
## is dropped; see the PR).

## The valve (unmirrored floor point).
const AT := Vector3(-16.0, -7.4, -40.0)
## The gate hall (unmirrored, B2): x -8..8, z -40..-36. Five puddles cover it.
const FLOOD: Array[Vector3] = [Vector3(-6.4, -7.4, -38), Vector3(-3.2, -7.4, -38), Vector3(0, -7.4, -38), Vector3(3.2, -7.4, -38),
	Vector3(6.4, -7.4, -38)]
const FLOOD_R := 2.2
## Where GuardBooth mops (unmirrored): the gate hall, by his booth.
const MOP_AT := Vector3(-4.0, -7.4, -38.0)


class PmpValve:
	extends GBLever
	const BANNER_TEXT := "The gate hall is flooded"
	const OPEN_TEXT := "Open the flood valve"
	var banner_text := BANNER_TEXT

	func _init() -> void:
		lever_id = "pmp_valve"
		use_time = 4.0
		window = 45.0
		cooldown = 0.0
		uses = 1
		noise = 8.0
		checker = ""
		prompt = OPEN_TEXT

	func build_look() -> void:
		# A pipe and a big red wheel valve (placeholder boxes).
		boxes("ValvePipe", [[Vector3(0, 1.0, 0), Vector3(0.25, 2.0, 0.25)]], Color(0.35, 0.38, 0.4), false, 25.0)  # i18n-ignore (node names)
		boxes("ValveWheel", [[Vector3(0, 1.2, 0.2), Vector3(0.6, 0.6, 0.06)]], Color(0.8, 0.12, 0.1), false, 25.0)  # i18n-ignore (node names)
		target_body("pmp_valve", "FloodValve", Vector3(0, 1.2, 0.2), Vector3(0.7, 0.7, 0.3))

	## Every peer while the window runs (GBSetPieces.hazards): the gate hall's floor.
	func hazards() -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		for p in FLOOD:
			out.append({"kind": "spill", "pos": lvl.to_global(lvl._m(p)), "r": FLOOD_R, "prop": "flood"})
		return out

	func _apply(_by: int) -> void:
		GBLeverRoom.gather(lvl, ["GuardBooth"] as Array[String], MOP_AT, window, "mop")

	func _end() -> void:
		GBLeverRoom.release(lvl, "mop")


static func build(lvl: GrandBankLevel) -> void:
	GBLever.add(lvl, PmpValve.new(), "PmpValve", AT)
