class_name Vfx
extends Node
## Visual effects for heist events (#119): the picture to Sfx's sound.
## The host hears every heist_event, picks the effect and where it happened
## (an obstacle, a camera, a player, a bag), and tells every peer to spawn it.
## Effects are short-lived CPU particle bursts built from primitives, so they
## work everywhere (headless too) and need no art. The art pass can swap the
## meshes and materials behind the same effect names.
## Smoke and the EMP read heist.effects, so they appear where the grenade landed.

## kind -> [effect, where]. where: "obstacle:<id>", "obstacle_data:<key>"
## (the data names the obstacle), "camera" (data.camera), "by" (the player),
## "bag" (data.bag, a loot bag), or "" for none.
const EVENTS := {
	"vault_cracked": ["sparks", "obstacle:vault"],
	"safe_drilled": ["sparks", "obstacle:safe"],
	"keycard_door_forced": ["sparks", "obstacle_data:door"],
	"door_broken": ["splinters", "obstacle:office_door"],
	"gate_forced": ["splinters", "obstacle_data:gate"],  # any chained gate or hatch (data.gate)
	"gate_cut": ["chain", "obstacle_data:gate"],
	"case_smashed": ["shards", "obstacle_data:case"],
	"case_cut": ["glint", "obstacle_data:case"],
	"camera_jammed": ["static", "camera"],
	"emp_hit_camera": ["static", "camera"],
	"lasers_tripped": ["sparks", "by"],
	"bag_secured": ["loot_pop", "bag"],
	# #289: the rest of the asset list's VFX section.
	"door_picked": ["glint", "obstacle:office_door"],  # on the picker's side, at the lock (TOWARD_BY)
	"cameras_disabled": ["screen", "obstacle:panel"],
	"cameras_enabled": ["screen", "obstacle:panel"],
	"skylight_cut": ["glint", "obstacle_data:skylight"],
	"skylight_smashed": ["shards", "obstacle_data:skylight"],
	"wall_drilled": ["dust", "obstacle_data:wall"],
	"plug_blown": ["dust", "obstacle_data:wall"],
	"charge_fizzled": ["smoke_puff", "obstacle_data:door"],
	"drill_jumped": ["sparks", "by"],
	"vent_opened": ["dust", "obstacle_data:vent"],
	"truck_opened": ["dust", "obstacle_data:truck"],  # the doors spread; sparks if drilled
	# The Founder's Statue: sparks off whatever it clipped, dust where it lands.
	"statue_clang": ["sparks", "by"],
	"statue_crashed": ["dust", "by"],
	"bag_burst": ["confetti", "bag"],  # a rigged bag (#341)
}

## Effect look: amount, lifetime (s), colour, size (m), speed range, spread (deg), gravity.
const LOOKS := {
	"confetti": {"amount": 60, "life": 1.6, "color": Color(1.0, 0.45, 0.75), "size": 0.05, "speed": [2.0, 5.0], "spread": 160.0, "gravity": -3.0, "glow": false},
	"sparks": {"amount": 40, "life": 0.6, "color": Color(1, 0.6, 0.2), "size": 0.03, "speed": [3.0, 6.0], "spread": 70.0, "gravity": -9.8, "glow": true},
	"shards": {"amount": 30, "life": 1.2, "color": Color(0.75, 0.9, 1.0, 0.8), "size": 0.06, "speed": [2.0, 4.0], "spread": 180.0, "gravity": -9.8, "glow": false},
	"glint": {"amount": 16, "life": 0.6, "color": Color(0.9, 0.97, 1.0), "size": 0.05, "speed": [0.6, 1.4], "spread": 180.0, "gravity": 0.0, "glow": true},
	"splinters": {"amount": 25, "life": 1.0, "color": Color(0.45, 0.3, 0.18), "size": 0.08, "speed": [2.0, 5.0], "spread": 80.0, "gravity": -9.8, "glow": false},
	"chain": {"amount": 12, "life": 0.6, "color": Color(0.85, 0.8, 0.25), "size": 0.04, "speed": [1.5, 3.0], "spread": 120.0, "gravity": -9.8, "glow": false},
	"static": {"amount": 20, "life": 0.5, "color": Color(0.7, 0.85, 1.0), "size": 0.03, "speed": [0.5, 1.5], "spread": 180.0, "gravity": 0.0, "glow": true},
	"dust": {"amount": 24, "life": 0.9, "color": Color(0.72, 0.66, 0.55, 0.6), "size": 0.12, "speed": [0.6, 1.6], "spread": 160.0, "gravity": 0.6, "glow": false},
	"smoke_puff": {"amount": 14, "life": 1.4, "color": Color(0.6, 0.6, 0.62, 0.5), "size": 0.14, "speed": [0.3, 0.8], "spread": 60.0, "gravity": 0.5, "glow": false},
	# Punches (#332): a white puff on the head; a whiff's faint streaks.
	"bonk": {"amount": 18, "life": 0.4, "color": Color(1, 1, 1, 0.9), "size": 0.12, "speed": [1.5, 3.0], "spread": 180.0, "gravity": 0.0, "glow": false},
	"whiff": {"amount": 6, "life": 0.25, "color": Color(1, 1, 1, 0.5), "size": 0.04, "speed": [3.0, 4.5], "spread": 15.0, "gravity": 0.0, "glow": false},
	"smoke": {"amount": 70, "life": 4.0, "color": Color(0.68, 0.68, 0.7, 0.55), "size": 0.9, "speed": [0.3, 0.9], "spread": 180.0, "gravity": 0.15, "glow": false},
}

## Events drawn on the face the player worked on, not inside the obstacle: moved
## this far towards the player who did it (data.by), at this height (NAN: keep).
## The panel's glow lights its screen, not the room behind the wall.
const TOWARD_BY := {
	"door_picked": [0.35, 1.0],
	"cameras_disabled": [0.35, NAN],
	"cameras_enabled": [0.35, NAN],
}
## A "landing" further than this from the bag's last flying spot is a reset or a
## fall out of the world teleporting it home: no dust there.
const LANDING_JUMP := 2.0

var heist: Node
var _seen_effects := {}  # heist.effects ids already drawn (every peer)
var _flying_bags: Array[Node3D] = []  # host: thrown bags still in the air (dust when they land)
var _flight_pos := {}  # host: bag -> where it was last seen flying


func _ready() -> void:
	if heist == null:
		heist = get_parent()
	if multiplayer.is_server() and heist.has_signal("heist_event"):
		heist.heist_event.connect(_on_heist_event)


## The effect and the world position for an event, or {} if none. Host.
func resolve(kind: String, data: Dictionary) -> Dictionary:
	if kind == "punched":
		return _resolve_punch(data)
	if not EVENTS.has(kind):
		return {}
	var e: Array = EVENTS[kind]
	var effect: String = e[0]
	if kind == "truck_opened" and data.get("tool", "") == "drill":
		effect = "sparks"
	var where: String = e[1]
	var node: Node3D = null
	var text := ""
	if where.begins_with("obstacle:"):
		node = heist.level.obstacles.get(where.substr(9))
	elif where.begins_with("obstacle_data:"):
		node = heist.level.obstacles.get(str(data.get(where.substr(14), "")))
	elif where == "camera":
		node = heist.level.get_node_or_null(str(data.get("camera", "")))
	elif where == "by":
		node = heist.get_player(int(data.get("by", 0)))
	elif where == "bag":
		for b in heist.level.bags:
			if b.name == data.get("bag", ""):
				node = b
		text = "+$" + heist.money(int(data.get("value", 0)))
		if data.get("kind", "") == "job" and int(data.get("value", 0)) <= 0:
			text = "✓"  # the job's item (#227), not "+$0"  # i18n-ignore (a mark)
	if node == null:
		return {}
	var pos := node.global_position
	if TOWARD_BY.has(kind):
		var by: Node3D = heist.get_player(int(data.get("by", 0)))
		if by != null:
			var flat := by.global_position - pos
			flat.y = 0.0
			if flat.length() > 0.01:
				pos += flat.normalized() * float(TOWARD_BY[kind][0])
		if not is_nan(float(TOWARD_BY[kind][1])):
			pos.y = float(TOWARD_BY[kind][1])
	return {"effect": effect, "pos": pos, "text": text}


## A punch (#332): a bonk on the head of whoever took it, a whoosh at the
## puncher for a whiff.
func _resolve_punch(data: Dictionary) -> Dictionary:
	if data.get("kind", "") == "whiff":
		var by: Node3D = heist.get_player(int(data.get("by", 0)))
		return {"effect": "whiff", "pos": by.global_position + Vector3(0, 1.2, 0), "text": ""} if by != null else {}
	var node := _punched_node(str(data.get("target", "")))
	if node == null:
		return {}
	return {"effect": "bonk", "pos": node.global_position + Vector3(0, 1.5, 0), "text": str(data.get("target", ""))}


## "player:<id>", "guard:<name>" or "civ:<name>" -> the node, or null.
func _punched_node(target: String) -> Node3D:
	if target.begins_with("player:"):
		return heist.get_player(target.substr(7).to_int())
	var n := target.get_slice(":", 1)
	var pool: Array = heist.get_guards() if target.begins_with("guard:") else heist.get_civilians()
	for x in pool:
		if is_instance_valid(x) and str(x.name) == n:
			return x
	return null


## The sound caption an effect brings (#332), or "".
static func caption_for(effect: String) -> String:
	match effect:
		"bonk":
			return I18n.t("[Bonk]")
		"whiff":
			return I18n.t("[Whoosh]")
	return ""


func _on_heist_event(kind: String, data: Dictionary) -> void:
	if kind == "bag_thrown":
		for b in heist.level.bags:
			if b.name == data.get("bag", "") and not _flying_bags.has(b):
				_flying_bags.append(b)
		return
	var r := resolve(kind, data)
	if not r.is_empty():
		spawn.rpc(r.effect, r.pos, r.text)
	if kind == "punched" and data.get("result", "") == "ko" and data.get("kind", "") != "crew" and not r.is_empty():
		spawn.rpc("stars", r.pos, r.text)  # NPCs; the cartoon crew draw their own


@rpc("authority", "call_local", "reliable")
func spawn(effect: String, pos: Vector3, text: String) -> void:
	if effect == "loot_pop":
		_loot_pop(pos, text)
	elif effect == "screen":
		screen_glow(pos)
	elif effect == "stars":
		_ko_stars(text)
		return
	elif LOOKS.has(effect):
		burst(effect, pos)
	var cap := caption_for(effect)
	if cap != "" and is_inside_tree():
		get_tree().call_group("captions", "add_line", cap)


## Does `npc` need the effect's stars? Not when its cartoon body (#333) is
## built: that draws its own while knocked out.
static func needs_ko_stars(npc: Node) -> bool:
	var b = npc.get("npc_body")
	if b == null and npc.has_meta("npc_body"):
		b = npc.get_meta("npc_body")
	return not (b is ToonBody and b.built)


## Stars circling a knocked-out NPC's head (#332) until they're up again.
func _ko_stars(target: String) -> void:
	var npc := _punched_node(target)
	if npc == null or npc.get_node_or_null("KoStars") != null or not needs_ko_stars(npc):
		return
	var stars := KoStars.new()
	stars.name = "KoStars"
	stars.npc = npc
	npc.add_child(stars)


## A one-shot particle burst at `pos`. Returns the node (freed when it's done).
func burst(effect: String, pos: Vector3, duration := 0.0) -> CPUParticles3D:
	var look: Dictionary = LOOKS[effect]
	var p := CPUParticles3D.new()
	p.name = "Fx_" + effect
	p.position = pos
	p.amount = look.amount
	p.lifetime = look.life
	p.one_shot = duration <= 0.0
	p.explosiveness = 1.0 if duration <= 0.0 else 0.0
	p.direction = Vector3.UP
	p.spread = look.spread
	p.initial_velocity_min = look.speed[0]
	p.initial_velocity_max = look.speed[1]
	p.gravity = Vector3(0, look.gravity, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var mesh: PrimitiveMesh = BoxMesh.new() if effect in ["shards", "splinters"] else SphereMesh.new()
	if mesh is BoxMesh:
		(mesh as BoxMesh).size = Vector3(look.size, look.size * 0.3, look.size * 0.6)
	else:
		(mesh as SphereMesh).radius = look.size
		(mesh as SphereMesh).height = look.size * 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = look.color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if look.glow else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	if look.color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	p.mesh = mesh
	add_child(p)
	p.emitting = true
	var life: float = (duration if duration > 0.0 else 0.0) + look.life + 0.5
	get_tree().create_timer(life).timeout.connect(p.queue_free)
	if duration > 0.0:
		var wp: WeakRef = weakref(p)  # a weak ref: a level freed first (Play again, tests) leaves no freed capture
		get_tree().create_timer(duration).timeout.connect(func() -> void:
			var live = wp.get_ref()
			if live != null:
				(live as CPUParticles3D).emitting = false)
	return p


func _loot_pop(pos: Vector3, text: String) -> void:
	var l := Label3D.new()
	l.name = "Fx_loot_pop"
	l.text = text
	l.font_size = 72
	l.outline_size = 12
	l.modulate = Color(0.45, 1.0, 0.5)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos + Vector3.UP * 0.5
	add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position", l.position + Vector3.UP * 1.5, 1.2)
	tw.tween_property(l, "modulate:a", 0.0, 1.2)
	tw.chain().tween_callback(l.queue_free)


## A hacked panel's screen flashes: a cyan light that fades, plus a glint.
func screen_glow(pos: Vector3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = "Fx_screen"
	l.light_color = Color(0.35, 0.9, 1.0)
	l.light_energy = 4.0
	l.omni_range = 2.5
	l.position = pos
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.9).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)
	burst("glint", pos)
	return l


## Host: a thrown bag that just landed raises a puff of dust, where it landed.
## A bag put home (a reset, Play again, a fall out of the world) makes none.
func _check_landings() -> void:
	if heist.get("state") == 0:  # back in staging: whatever was in the air was reset
		_flying_bags.clear()
		_flight_pos.clear()
		return
	for i in range(_flying_bags.size() - 1, -1, -1):
		var b: Node3D = _flying_bags[i]
		if not is_instance_valid(b):
			_flying_bags.remove_at(i)
			continue
		if b.get("flying"):
			_flight_pos[b] = b.global_position
			continue
		_flying_bags.remove_at(i)
		var last: Vector3 = _flight_pos.get(b, b.global_position)
		_flight_pos.erase(b)
		if int(b.get("carried_by")) == 0 and b.global_position.distance_to(last) <= LANDING_JUMP:
			spawn.rpc("dust", b.global_position + Vector3.DOWN * 0.2, "")


## Every peer: draw smoke and EMP effects from the synced heist.effects list.
func _process(_delta: float) -> void:
	if not _flying_bags.is_empty() and multiplayer.is_server():
		_check_landings()
	if heist == null or heist.get("effects") == null:
		return
	for e in heist.effects:
		if _seen_effects.has(e.id):
			continue
		_seen_effects[e.id] = true
		if e.kind == "smoke":
			var p := burst("smoke", e.pos + Vector3.UP * 0.3, float(e.left))
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			p.emission_sphere_radius = float(e.radius) * 0.6
		elif e.kind == "emp":
			_emp_flash(e.pos, float(e.radius))
	if heist.effects.is_empty():
		_seen_effects.clear()


func _emp_flash(pos: Vector3, radius: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Fx_emp"
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.45, 0.75, 1.0, 0.6)
	sm.material = mat
	mi.mesh = sm
	mi.position = pos
	mi.scale = Vector3.ONE * 0.2
	add_child(mi)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * radius, 0.4)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.5)
	tw.chain().tween_callback(mi.queue_free)
