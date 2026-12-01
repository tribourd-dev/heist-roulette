class_name TrainingLevel
extends Level
## The practice warehouse (#151): the tutorial's target. A crew training ground
## with a short course in a loop, using the same rules and obstacles as the real
## jobs so it can't drift out of date. Not on the job board; --level=training
## or the Tutorial (#152, #153) load it.
## Spec: docs/superpowers/specs/2026-11-29-tutorial-heist-design.md
##
## Warehouse x -12..12, z -20..0 (north is -z). Street and van to the south.
##
##   z=-20 +-------------+------------------------+
##         | OFFICE      |  [mock vault]   PEN    |
##         | [panel]     |  (loot)     (hostages) |
##   z=-10 +---[door]----+  ~~ cage gate ~~ pallet|
##         |  mannequin    guard on its "rail"    |
##         |  whiteboard     [STAFF ONLY]  pole   |
##   z=0   +-------------[ roller door ]----------+
##                         [green zone] [VAN]

const ChainedGateScript := preload("res://scripts/gameplay/obstacles/chained_gate.gd")

const BRIEF: Array[String] = [
	"TRAINING — the crew's practice course",
	"OFFICE — keyed lock, the camera panel inside",
	"VAULT — a mock one (it still needs the drill)",
	"CAGE — chained gate in front of the pallet",
]
const C_CARDBOARD := Color(0.72, 0.58, 0.38)


func level_id() -> String:
	return "training"


func display_name() -> String:
	return I18n.pack("Practice Warehouse")  # translated where shown


func brief() -> Array[String]:
	return BRIEF


## Field training (#280): the officers come in from the street, either side of
## the roller door (the assault is off in the other lessons).
func police_entries() -> Array[Vector3]:
	return [_m(Vector3(-11, 0, 1.5)), _m(Vector3(11, 0, 1.5))]


## Only what the course teaches.
func objective_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in ["bag_runner", "packer", "panel_pro", "ghost", "quiet_entry", "tool_master", "vault_cracker", "hostage_taker",
			"alarm_raiser", "butterfingers", "hands_full", "loudmouth", "getaway_driver", "heavy_lifter"]:
		if Objectives.POOL.has(id):
			ids.append(id)
	return ids


func build_target() -> void:
	_floor(Vector3(0, 0.01, -10), Vector3(24, 0.02, 20), Color(0.42, 0.42, 0.44), "concrete")  # concrete

	# Outer walls with the roller door (x -2..2) facing the van.
	_wall_x(0, -12, -2)
	_wall_x(0, 2, 12)
	_wall_x(-20, -12, 12)
	_wall_z(-12, -20, 0)
	_wall_z(12, -20, 0)

	# The office (x -12..-4, z -20..-10), locked; the camera panel inside.
	_wall_x(-10, -12, -9)
	_wall_x(-10, -7, -4)
	_wall_z(-4, -20, -10)
	_add_obstacle("office_door", "OfficeDoor", Vector3(-8, 1.5, -10), Vector3(1.8, 3, 0.25), Color(0.42, 0.3, 0.22))
	# Pay phone (#186) by the office.
	_add_pay_phone(Vector3(-3.75, 1.3, -14), false)
	_add_obstacle("panel", "SecurityPanel", Vector3(-8, 1.3, -19.75), Vector3(1.4, 0.9, 0.2), Color(0.1, 0.55, 0.6))
	_box(_nav, "OfficeDesk", Vector3(-9, 0.5, -15), Vector3(2.5, 1, 1.2), C_PROP)
	# The office is staff-only: casing (Advanced training, #232) has something to
	# push against. Parts 1-2 are played masked, so it changes nothing there.
	_add_restricted(AABB(Vector3(-12, -1, -20), Vector3(8, 5, 10)))
	# Security tapes (#203) by the panel, for Advanced training (#232).
	_add_tape_recorder(Vector3(-10.5, 0.6, -19.6), Vector3(1.0, 1.2, 0.6))

	# The mock vault: a plywood box with a real (drill-only) door.
	_wall_z(-1, -20, -15)
	_wall_z(5, -20, -15)
	_wall_x(-15, -1, 1)
	_wall_x(-15, 3, 5)
	var vault := _add_obstacle("vault", "VaultDoor", Vector3(2, 1.5, -15), Vector3(2.2, 3, 0.4), C_CARDBOARD)
	_visual_box(vault, Vector3(0, 0, 0.25), Vector3(0.7, 0.7, 0.06), Color(0.85, 0.7, 0.2))
	_add_loot("Vault0", Vector3(1, 0.25, -18.5), 2500, "vault")
	_add_loot("Vault1", Vector3(3, 0.25, -18.5), 2500, "vault")

	# The cage: a chained gate in front of the loot pallet.
	_box(_nav, "CageFence", Vector3(8.5, 1.25, -7), Vector3(7, 2.5, 0.12), C_STEEL)
	_box(_nav, "CageSide", Vector3(5, 1.25, -8.5), Vector3(0.12, 2.5, 3), C_STEEL)
	var gate := _add_scripted_obstacle(ChainedGateScript.new(), "gate", "CageGate",
		Vector3(5.6, 1.25, -7), Vector3(1.2, 2.5, 0.15), Color(0.35, 0.36, 0.4))
	_visual_box(gate.get_node("Mesh"), Vector3(0, 0, 0.1), Vector3(0.4, 0.12, 0.06), Color(0.8, 0.75, 0.2)).name = "Chain"
	_box(_nav, "Pallet", Vector3(9.5, 0.12, -8.8), Vector3(3, 0.24, 2), C_PROP)
	for i in 3:
		_add_loot("Pallet%d" % i, Vector3(8.5 + i, 0.5, -8.8), 2000, "vault")

	# The hostage pen (practice).
	_add_hostage_area(AABB(Vector3(6.5, -1, -19.5), Vector3(5, 4, 4)))

	# Comic training props: a whiteboard with the plan, spray-painted arrows.
	var board := Label3D.new()
	board.name = "Whiteboard"
	board.text = "THE PLAN\n1. lockpicks → office\n2. laptop → camera panel\n3. drill → vault\n4. cutters → cage\n5. bags → van!"
	board.font_size = 40
	board.outline_size = 6
	board.modulate = Color(0.15, 0.3, 0.8)
	board.outline_modulate = Color(1, 1, 1)
	board.position = _m(Vector3(-11.8, 1.8, -5))
	board.rotation.y = deg_to_rad(-90 if mirrored else 90)
	add_child(board)
	for a in [[Vector3(-6, 0.03, -6), "→ OFFICE"], [Vector3(0, 0.03, -12), "↑ VAULT"], [Vector3(5, 0.03, -5), "→ CAGE"]]:
		var arrow := Label3D.new()
		arrow.text = a[1]
		arrow.font_size = 72
		arrow.modulate = Color(1, 0.45, 0.1)
		arrow.position = _m(a[0])
		arrow.rotation.x = deg_to_rad(-90)
		add_child(arrow)

	for pos in [Vector3(0, 3.3, -6), Vector3(-8, 3.3, -15), Vector3(0, 3.0, 4)]:
		_add_alarm_light(pos)

	# The STAFF ONLY bay (tutorial part 1's casing step): the floor the guard paces
	# and the pole camera watches, so trespassing unmasked gets noticed. Masked,
	# it changes nothing. Placeholder art: yellow floor paint and a label.
	var bay := AABB(Vector3(3, -1, -7), Vector3(9, 5, 5))  # x 3..12, z -7..-2
	_add_restricted(bay)
	var bc := bay.get_center()
	_visual_box(self, Vector3(bc.x, 0.03, bc.z), Vector3(bay.size.x, 0.02, bay.size.z), Color(0.95, 0.8, 0.1, 0.22))
	var staff := Label3D.new()
	staff.name = "StaffOnlyLabel"
	staff.text = "STAFF ONLY"
	staff.font_size = 72
	staff.outline_size = 10
	staff.modulate = Color(1, 0.85, 0.2)
	staff.position = _m(Vector3(7.5, 0.05, -3.0))
	staff.rotation.x = deg_to_rad(-90)  # painted on the floor
	add_child(staff)

	# The training guard, pacing its rail across the middle of the floor.
	# East half only, so the mannequin corner (west) is a safe place to practise.
	_add_guard("GuardCardboard", [Vector3(3, 0, -5.5), Vector3(9, 0, -5.5)])
	guards[-1].on_rail = true  # slow to spot, never chases or catches
	var sign := Label3D.new()
	sign.text = "(training guard)"
	sign.font_size = 28
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = Vector3(0, 2.75, 0)
	guards[-1].add_child(sign)

	# One real camera on a pole, watching the floor.
	_box(_nav, "CameraPole", Vector3(10, 1.4, -1.5), Vector3(0.2, 2.8, 0.2), C_STEEL)
	_add_camera("CamPole", Vector3(10, 3.0, -1.5), deg_to_rad(45))

	# The mannequin: grab and tie it. It never notices or reports anything.
	_add_civilian("Mannequin", Vector3(-10, 0, -2.5), [] as Array[Vector3], C_CARDBOARD)  # i18n-ignore (node name)
	civilians[-1].inert = true
	civilians[-1].role_name = "mannequin"
