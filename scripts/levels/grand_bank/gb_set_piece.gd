class_name GBSetPiece
extends Node3D
## Base for the Grand Bank's set pieces (stage 4, #354): a node in the level
## that may offer "Hold E" on any number of its own targets (small bodies
## carrying an `interact_id` meta), like an Obstacle but with many handles and
## no "opens once". Subclasses override _offer() and _use(), and build their
## look with the helpers below (placeholder boxes in one mesh per material:
## a draw call each, drawn within a range, no shadow).
##
## Host-authoritative: request_interact runs on the host after the same checks
## an Obstacle makes (in the heist, free, in reach, the hold really held).

const NetUtil := preload("res://scripts/net_util.gd")
const INTERACT_RANGE := 3.5

var heist: Node
var lvl: Level
var shove: GBShove
var mirrored := false

## interact id -> the body you aim at.
var targets := {}


func _ready() -> void:
	add_to_group("interaction_providers")


## Every peer, on Play again.
func reset() -> void:
	pass


# --- Interaction provider ----------------------------------------------------------

func get_interaction(target: String, peer: int) -> Dictionary:
	if not targets.has(target) or heist == null or not heist.is_active() or not heist.can_act(peer):
		return {}
	var info := _offer(target, peer)
	return heist.powered(info) if heist.has_method("powered") and not info.is_empty() else info


@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if not multiplayer.is_server() or not targets.has(target):
		return
	var sender := _sender()
	var info := get_interaction(target, sender)
	var p: Node3D = heist.get_player(sender) if heist else null
	if p == null or info.is_empty() or info.get("info_only", false):
		return
	if not Storey.near(p.global_position, (targets[target] as Node3D).global_position, _reach(target) + 1.0):
		return
	if not heist.hold_ok(sender, target, float(info.get("time", 0.0))):
		return
	_use(target, sender)


## {prompt, time, [hint], [info_only], [tool]} for `peer` aiming at `target`.
func _offer(_target: String, _peer: int) -> Dictionary:
	return {}


## Host: `peer` finished the interaction on `target` (already checked).
func _use(_target: String, _peer: int) -> void:
	pass


## How far from `target` a player may use it (m).
func _reach(_target: String) -> float:
	return INTERACT_RANGE


func _sender() -> int:
	if Network.bot_sender != 0:
		return Network.bot_sender
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()


# --- Building helpers ------------------------------------------------------------------

## A local point (unmirrored) in this node's space on this layout.
func m(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z) if mirrored else v


## One mesh of boxes (local, unmirrored), one colour: [[centre, size], ...].
## `glass`: see-through. Drawn within `range_m`; never casts a shadow; never
## batched (it may move or hide) and never in GBShadows' merge.
func boxes(node_name: String, list: Array, color: Color, glass := false, range_m := 40.0, parent: Node3D = null) -> MeshInstance3D:
	var b := Arch.Buf.new(mirrored)
	for e: Array in list:
		var basis: Basis = e[2] if e.size() > 2 else Basis.IDENTITY
		b.box(e[0], e[1], basis)
	return mesh_of(node_name, b, color, glass, range_m, parent)


func mesh_of(node_name: String, b: Arch.Buf, color: Color, glass := false, range_m := 40.0, parent: Node3D = null) -> MeshInstance3D:
	return mesh_with(node_name, b, material(color, glass), range_m, parent)


## mesh_of() with a given material (the texture pack's brass, a metal from Arch.mat).
func mesh_with(node_name: String, b: Arch.Buf, mat: Material, range_m := 40.0, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = b.to_mesh(mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = range_m
	mi.set_meta("no_batch", true)
	(parent if parent != null else self).add_child(mi, true)
	return mi


static var _mats := {}


static func material(color: Color, glass := false) -> StandardMaterial3D:
	var key := "%s|%s" % [color.to_html(), glass]
	if not _mats.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		if glass or color.a < 1.0:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.roughness = 0.05
			mat.metallic_specular = 0.9
		_mats[key] = mat
	return _mats[key]


## A small body you aim at (local centre, unmirrored): layer 4 (found by the
## interact ray, walked through) unless `solid`.
func target_body(id: String, node_name: String, center: Vector3, size: Vector3, solid := false) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = m(center)
	body.collision_layer = 1 if solid else 4
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	body.set_meta("interact_id", id)
	add_child(body, true)
	targets[id] = body
	return body


## A sign on a surface (#574): its back on the surface at local unmirrored `at`,
## facing +z turned by `yaw` (unmirrored; a mirrored layout flips it).
func flat_sign(node_name: String, text: String, at: Vector3, yaw: float, size := 28,
		ink := Color(0.12, 0.1, 0.08), paint := Color(0.92, 0.88, 0.76)) -> WorldSign:
	return WorldSign.flat(self, node_name, text, m(at), my(yaw), size, ink, paint)


## A two-sided sign on a post down to local height `floor_y` (#574).
func standing_sign(node_name: String, text: String, at: Vector3, floor_y: float, yaw := 0.0, size := 28,
		ink := Color(0.12, 0.1, 0.08), paint := Color(0.92, 0.88, 0.76)) -> WorldSign:
	return WorldSign.standing(self, node_name, text, m(at), floor_y, my(yaw), size, ink, paint)


## A yaw (unmirrored) on this layout: a mirror turns it the other way.
func my(yaw: float) -> float:
	return -yaw if mirrored else yaw


## A floating label (translated where shown), drawn within `range_m`. Only for
## live feedback (a found box's contents, the roulette's stars): a permanent
## name is a sign (flat_sign, standing_sign; #574).
func label(node_name: String, text: String, at: Vector3, size := 28, color := Color(1, 0.92, 0.6), range_m := 14.0) -> Label3D:
	var l := Label3D.new()
	l.name = node_name
	l.text = text
	l.font_size = size
	l.outline_size = 8
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = m(at)
	l.visibility_range_end = range_m
	add_child(l, true)
	return l


## Level space -> is `p` within `r` m (flat) of `at`, on its storey?
static func near(p: Vector3, at: Vector3, r: float) -> bool:
	return Storey.same(p, at) and Vector2(p.x - at.x, p.z - at.z).length() <= r
