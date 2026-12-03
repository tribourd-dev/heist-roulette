class_name ToonNpc
extends ToonBody
## A cartoon NPC (#333; spec docs/superpowers/specs/2026-12-01-cartoon-crew-punch-design.md,
## Step 2): the crew's ToonBody kit with role looks (guard: navy, cap, torch;
## police: black, cap, yellow belt and badge; staff: their uniform colour and a
## name badge; civilians: their colour, a height and a hat or hair of their own),
## posed from the same set_pose() calls the NPC scripts made on the old
## mannequin (NpcBody), so guard.gd, civilian.gd and teller.gd keep their rules.
##
## Purely visual and local: each peer poses it from the NPC's synced state and
## measures how fast the NPC really moves. Headless builds no meshes (the
## capsule stays); the pose logic still runs.

## Above this speed (m/s) an NPC runs: a civilian running for help (4.0), a
## guard going to look (3.0) or giving chase (#333 review: the crew's 4.2 made
## them walk).
const NPC_RUN_AT := 2.8
## NpcBody pose names -> ToonBody pose names (most are the same).
const POSE_MAP := {"out": "ko"}
## The roles' looks: body, belt, idle pose, cap (alpha 0 = none), badge.
const ROLES := {
	"guard": {"body": Color(0.14, 0.19, 0.38), "belt": Color(0.06, 0.06, 0.08), "idle": "torch", "cap": Color(0.05, 0.05, 0.1)},
	"police": {"body": Color(0.08, 0.08, 0.1), "belt": Color(0.95, 0.85, 0.1), "idle": "pistol", "cap": Color(0.04, 0.04, 0.06), "badge": Color(0.95, 0.85, 0.1)},
	"staff": {"belt": Color(0.12, 0.14, 0.3), "idle": "idle", "badge": Color(0.95, 0.95, 0.95)},
	"civilian": {"belt": Color(0.2, 0.18, 0.17), "idle": "idle"},
}
const ACCESSORIES: Array[String] = ["none", "hair", "hat", "bun"]
const HAIR: Array[Color] = [Color(0.25, 0.15, 0.08), Color(0.08, 0.06, 0.05), Color(0.85, 0.7, 0.35), Color(0.55, 0.25, 0.1)]

var role := "civilian"
## Measured speeds above this (m/s) are a teleport, not a walk.
const MAX_SPEED := 20.0
## Horizontal speed (m/s), measured from how the NPC really moves.
var speed := 0.0
var _npc_pose := ""
var _seed := 0
var _color := Color(0.55, 0.55, 0.6)
var _accessory := "none"
var _cap: Node3D
var _torch: Node3D
var _last_p := Vector3.INF


## A body for `role` ("guard", "police", "staff", "civilian"); `seed_name` (the
## NPC's node name) picks the same height and look on every peer.
static func for_role(r: String, seed_name: String, color := Color(0.55, 0.55, 0.6)) -> ToonNpc:
	var b := ToonNpc.new()
	b.name = "NpcBody"
	b.wear_mask = false
	b.role = r if ROLES.has(r) else "civilian"
	b._seed = absi(hash(seed_name))
	b._color = color
	var h := 0.92 + float(b._seed / 3 % 15) * 0.01  # 0.92..1.06
	b.scale = Vector3(1.0 + (h - 1.0) * 0.5, h, 1.0 + (h - 1.0) * 0.5)
	b._accessory = ACCESSORIES[b._seed % ACCESSORIES.size()] if b.role == "civilian" else "none"
	return b


## The ToonBody pose for an NpcBody pose name ("" = by speed).
static func toon_pose(p: String) -> String:
	return POSE_MAP.get(p, p)


func _ready() -> void:
	super()
	if built:
		_dress()
		if ToonKitSkin.enabled:  # the character kit draws it (#423; not with --bean-bodies)
			var extras := {}
			if has_cap():
				extras = {"headwear": "parcel_cap", "headwear_color": ROLES[role].cap}
			if ROLES[role].has("badge"):
				extras["accessories"] = ["badge"]
			ToonKitSkin.attach(self, _seed, extras)


## "" = walk/run/idle by speed; else an NpcBody pose name. Call every frame or on change.
func set_pose(p: String) -> void:
	_npc_pose = p


func get_pose() -> String:
	return _npc_pose


func is_built() -> bool:
	return built


## What it shows now (a ToonBody pose name; tests and tools).
func current_clip() -> String:
	return current_pose()


func has_cap() -> bool:
	return _cap != null


func accessory() -> String:
	return _accessory


func _process(delta: float) -> void:
	var gp := global_position
	if _last_p != Vector3.INF and delta > 0.0 and gp.is_finite():
		# A teleport or a near-zero frame can make this huge; an infinite sample would
		# turn the lerp into NaN for good, and NaN reaches every limb (#383 playtest 6).
		var flat := minf(Vector2(gp.x - _last_p.x, gp.z - _last_p.z).length() / delta, MAX_SPEED)
		speed = lerpf(speed, flat, clampf(delta * 8.0, 0.0, 1.0))
	if not is_finite(speed):
		speed = 0.0
	_last_p = gp if gp.is_finite() else _last_p
	apply_state({"npc_pose": toon_pose(_npc_pose), "speed": speed, "idle_pose": ROLES[role].idle,
		"run_at": NPC_RUN_AT, "knocked_out": _npc_pose == "out"}, delta)
	if _torch != null:
		_torch.visible = current_pose() in ["torch", "walk", "run", "talk"]


## The role's look on the built body.
func _dress() -> void:
	var r: Dictionary = ROLES[role]
	set_look({"color": r.get("body", _color)}, r.belt, {})
	var head := part("head")
	var cap_col: Color = r.get("cap", Color(0, 0, 0, 0))
	if cap_col.a > 0.0:
		_cap = Node3D.new()
		_cap.name = "Cap"  # i18n-ignore (node name)
		head.add_child(_cap)
		var crown := CylinderMesh.new()
		crown.top_radius = 0.24
		crown.bottom_radius = 0.28
		crown.height = 0.14
		_mesh(_cap, "Crown", crown, _mat(cap_col), Vector3(0, 0.22, 0))  # i18n-ignore (node name)
		var brim := BoxMesh.new()
		brim.size = Vector3(0.36, 0.03, 0.18)
		_mesh(_cap, "Brim", brim, _mat(cap_col), Vector3(0, 0.16, -0.28))  # i18n-ignore (node name)
	if r.has("badge"):
		var disc := CylinderMesh.new()
		disc.top_radius = 0.06
		disc.bottom_radius = 0.06
		disc.height = 0.02
		var badge := _mesh(part("body"), "Badge", disc, _mat(r.badge), Vector3(0.14, 0.2, -0.37))  # i18n-ignore (node name)
		badge.rotation.x = PI / 2.0
	if role == "guard":
		var torch := CylinderMesh.new()
		torch.top_radius = 0.035
		torch.bottom_radius = 0.03
		torch.height = 0.24
		var t_mat := _mat(Color(0.12, 0.12, 0.12))
		_torch = _mesh(part("mitt_r"), "Torch", torch, t_mat, Vector3(0, 0, -0.1))  # i18n-ignore (node name)
		_torch.rotation.x = PI / 2.0
	match _accessory:
		"hair", "bun":
			var blob := SphereMesh.new()
			blob.radius = 0.31 if _accessory == "hair" else 0.12
			blob.height = blob.radius * (1.2 if _accessory == "hair" else 2.0)
			var hair_col: Color = HAIR[_seed / 7 % HAIR.size()]
			var pos := Vector3(0, 0.08, 0.04) if _accessory == "hair" else Vector3(0, 0.3, 0.12)
			_mesh(head, "Hair", blob, _mat(hair_col), pos)  # i18n-ignore (node name)
		"hat":
			var hat := CylinderMesh.new()
			hat.top_radius = 0.2
			hat.bottom_radius = 0.22
			hat.height = 0.18
			var brim2 := CylinderMesh.new()
			brim2.top_radius = 0.36
			brim2.bottom_radius = 0.36
			brim2.height = 0.02
			var hat_col := _color.darkened(0.5)
			_mesh(head, "Hat", hat, _mat(hat_col), Vector3(0, 0.3, 0))  # i18n-ignore (node name)
			_mesh(head, "HatBrim", brim2, _mat(hat_col), Vector3(0, 0.22, 0))  # i18n-ignore (node name)
