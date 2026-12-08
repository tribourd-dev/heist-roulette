extends CharacterBody3D
## A first-person crew member. Each player's own machine controls its movement
## and view (it is the node's multiplayer authority); MultiplayerSynchronizer
## sends position, body yaw and head pitch to everyone else.
## Heist state (loot, being caught, the vault...) is host-authoritative in heist.gd,
## and tie state in restraints.gd: this script only *asks* the host to do things.
##
## "Hold E" goes to whichever interaction provider (group "interaction_providers",
## Restraints first, then the level) has something to offer for what's under the
## crosshair. Restraint actions ("hold_action") are timed on the host and last as
## long as E is held. While carried or tied you can only look around: carried,
## Jump wriggles free; tied, holding Jump works the ropes loose.

const NetUtil := preload("res://scripts/net_util.gd")
const WALK_SPEED := 4.5
## A trip (#337) tips the view this far (degrees).
const TRIP_TILT_DEG := 28.0
const SPRINT_SPEED := 7.0
const CARRY_SPEED := 3.4
## Stealth movement (audit P1): crouched you're slow, low and silent.
const CROUCH_SPEED := 2.2
## Cuffed (guard-catch): you can still waddle, slowly, to a teammate who can free you.
const CUFF_WADDLE := 1.3
const HEAD_STAND := 1.6
const HEAD_CROUCH := 0.95
const STANCE_LERP := 12.0
const ACCEL := 40.0
## Carrying heavy loot (Phase 5): slower to get going and to stop, so it feels heavy.
const CARRY_ACCEL := 18.0
const CARRY_DECEL := 28.0
const JUMP_BUFFER := 0.12
const COYOTE_TIME := 0.1
const GRAVITY := 20.0
const JUMP_VELOCITY := 6.0
const MAX_PITCH := deg_to_rad(85.0)
const INTERACT_REACH := 2.6
## Aiming down sights (#267): walking speed while aiming (fraction of a walk).
const ADS_SPEED := 0.55

@onready var _body: MeshInstance3D = $Body
@onready var _head: Node3D = $Head
@onready var _mask: MeshInstance3D = $Head/Mask
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _label: Label3D = $NameLabel

## For the HUD (local player only).
var interact_prompt := ""
## Local player only: the interact id under the crosshair ("" = nothing). The
## van rack's tools show their name label only while aimed at (tool_item.gd).
var aim_target := ""
var interact_progress := 0.0
## The HUD gauge: the safe's click, the cuffs' wriggle, the drill's heat: {needle, lo, hi} in 0..1, or {}.
var interact_gauge := {}

## Synced (owner -> everyone): where this player is. Everyone else renders
## these through a NetInterp buffer instead of snapping to each update (#60).
var net_position := Vector3.ZERO
var net_yaw := 0.0
var net_pitch := 0.0
## Synced from the owner: crouched (C / R3 toggles; sprinting or jumping stands up).
var crouching := false
## Synced from the owner: how loud my steps are (Footsteps.GAIT_*), from my own
## velocity, so lag and interpolation on the host can't make a walk sound like a sprint.
var gait := 0
var _interp := NetInterp.new()
## Synced (owner -> everyone): what others may know about us from our profile:
## crew rank (#77) and, with #78, equipped cosmetics. Its own synchronizer, made
## in code (ProfileSync), so player.tscn stays untouched.
var public_profile := {}

var _heist
var _restraints
var _bot_time := 0.0
var _hold := 0.0
## Guards coming at us while we hold (HoldWatch, #379): angles for the edge arrows.
var hold_cues: Array = []
var _hold_watch: HoldWatch
var _guard_last := {}  # guard -> his position last frame (who's walking at us, #379)
var _hold_target := ""
## Free to work a tool puzzle (#628): not grabbed, tied, cuffed, knocked or staggered.
var puzzle_free := true
var _puzzle_panel: PuzzlePanel
var _knot_t := -1.0  # >= 0 while at a tie's knot (#279); < 0 = not at one
var _knot_panel: KnotPanel  # the knot's moves (#635)
var _dial_panel: SafeDialPanel  # the safe's dial, turned by hand (#637)
var _knot_sent := false  # pressed at this knot already (waiting for the host)
var _knot_carry := false  # pressed at the knot: the tie goes on without E held
var _need_release := false
## The restraint action this player started and is holding E for: {kind, target}.
var _active_hold := {}
var _loosen_sent := false  # we told the host we're holding Jump to work the ropes loose
# Hold T to pick someone up or take a teammate's loot (separate from E, which is tie/untie on players).
var _take_hold := 0.0
var _take_target := ""
var _take_need_release := false
## Hold-to-toggle (#94): action -> latched on.
var _latched := {}
var _take_prompt := ""
# Hold F on a guard or civilian to take them down (#184): timed on the host.
var _td_target := ""
var _td_need_release := false
var _td_prompt := ""
var _td_progress := 0.0
var _take_progress := 0.0
## Synced from the owner (#267): aiming down sights with a weapon (others see
## the gun raised; the host gives a little more reach).
var aiming := false
## Synced (AimSync): the tool the interaction this player is holding E on runs
## (an offer's "tool": the drill on the vault, the laptop on the panel), or "".
## Loops plays the drill or the laptop's sound at them for everyone near.
var using_tool := ""
var _hold_tool := ""
## For the HUD (local player): the hold-up lines on offer while aiming the
## pistol (HoldupLines ids) and the highlighted one.
var holdup_lines: Array[String] = []
var holdup_pick := 0
var _held_view: HeldView
var _say_index := -1  # a number key pressed: say that line
var _pick_step := 0  # wheel / D-pad: move the highlight
var _lines_target := ""  # who the hold-up lines were listed for
var _lines_changed_ms := 0
var _shot_armed := false  # the highlight was moved onto the warning shot on purpose
## F / LMB ignore a hold-up list younger than this (it just changed under you).
const LINES_SETTLE_MS := 200


func _enter_tree() -> void:
	# The node is named after the owning peer id (set by the host when spawning).
	set_multiplayer_authority(name.to_int())


func _ready() -> void:
	collision_layer = 2  # "players"
	# Our own capsule: crouching shrinks it (vents), and the scene's is shared.
	var col := get_node_or_null("Collision") as CollisionShape3D
	if col != null and col.shape != null:
		col.shape = col.shape.duplicate()
	collision_mask = 1 | Prop.LAYER  # world, and props you can bump into (#229)
	set_meta("interact_id", "player:" + name)
	_heist = get_tree().get_first_node_in_group("heist")
	_restraints = get_tree().get_first_node_in_group("restraints")

	var mat := StandardMaterial3D.new()
	mat.albedo_color = color_for_peer(name.to_int())
	_body.material_override = mat
	_label.text = display_name()
	_add_profile_sync()
	_add_aim_sync()
	# Start the synced copy where the spawner put us, so nobody renders us at the origin.
	net_position = position
	net_yaw = rotation.y
	$Sync.replication_interval = NetUtil.MOVE_EVERY  # not every frame (others interpolate us; NetUtil)
	if not is_multiplayer_authority():
		$Sync.synchronized.connect(func() -> void: _on_synchronized_at(Time.get_ticks_msec()))

	if is_multiplayer_authority():
		# Our own body: invisible to us but still casts a shadow; we look through the head camera.
		_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_mask.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		MaskModels.match_shadow(_mask)  # a mask model already on it (#282): shadow only too
		_label.hide()
		_camera.make_current()
		_camera.fov = Settings.get_value("fov")
		_feel = CameraFeel.new()  # head bob, landing dip, sprint FOV (Phase 5): local only
		_feel.name = "CameraFeel"
		_feel.camera = _camera
		add_child(_feel)
		var held := HeldView.new()  # what we carry, in the corner of our view (#262)
		held.peer = name.to_int()
		_camera.add_child(held)
		_held_view = held
		Settings.changed.connect(_on_setting_changed)  # a method: auto-disconnected when freed
		if Network.dev_log_positions:
			# Where the spawner put us (before --start-at). The smoke test checks it (#30).
			print("[spawn] %d at (%.2f, %.2f)" % [name.to_int(), position.x, position.z])
		if Network.dev_start_at != null:
			global_position = Network.dev_start_at
			if not is_nan(Network.dev_start_yaw):
				rotation.y = deg_to_rad(Network.dev_start_yaw)
			if not is_nan(Network.dev_start_pitch):
				_head.rotation.x = clampf(deg_to_rad(Network.dev_start_pitch), -MAX_PITCH, MAX_PITCH)
		crouching = Network.dev_crouch
	else:
		_camera.current = false
		ToonCrew.attach(self)  # the cartoon character others see (#332)


var _trim: MeshInstance3D
var _feel: CameraFeel = null
var _was_nabbed := false  # local: in a guard's grip last tick (the grab's camera jolt)
var _jump_buffer := 0.0  # seconds a jump press stays queued
var _coyote := 0.0  # seconds a jump is still allowed after leaving the floor


## A band in the player's own colour, so everyone stays easy to tell apart
## whatever outfit they wear, and a trim band some outfits show (#78).
func _add_bands() -> void:
	var band := MeshInstance3D.new()
	band.name = "ColourBand"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.415
	cyl.bottom_radius = 0.415
	cyl.height = 0.12
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color_for_peer(name.to_int())
	cyl.material = mat
	band.mesh = cyl
	band.position.y = 1.15
	add_child(band)
	_trim = MeshInstance3D.new()
	_trim.name = "TrimBand"
	var t := CylinderMesh.new()
	t.top_radius = 0.418
	t.bottom_radius = 0.418
	t.height = 0.05
	_trim.mesh = t
	_trim.material_override = StandardMaterial3D.new()
	_trim.position.y = 0.6
	_trim.visible = false
	add_child(_trim)
	if is_multiplayer_authority():
		# Our own bands, like our body: shadow only (a crouched camera sits at their height).
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## " [12]" for a rank-12 player, or "" before their profile arrives.
func rank_tag() -> String:
	var r: int = public_profile.get("rank", 0)
	return " [%d]" % r if r > 0 else ""


## The owner shares whether they aim down sights (#267), like ProfileSync: its
## own synchronizer, made in code, so player.tscn stays untouched.
func _add_aim_sync() -> void:
	var cfg := SceneReplicationConfig.new()
	cfg.add_property(NodePath(".:aiming"))
	cfg.property_set_spawn(NodePath(".:aiming"), true)
	cfg.property_set_replication_mode(NodePath(".:aiming"), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	cfg.add_property(NodePath(".:using_tool"))
	cfg.property_set_spawn(NodePath(".:using_tool"), true)
	cfg.property_set_replication_mode(NodePath(".:using_tool"), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "AimSync"
	sync.replication_config = cfg
	sync.set_multiplayer_authority(name.to_int())
	add_child(sync)


func _add_profile_sync() -> void:
	var cfg := SceneReplicationConfig.new()
	cfg.add_property(NodePath(".:public_profile"))
	cfg.property_set_spawn(NodePath(".:public_profile"), true)
	cfg.property_set_replication_mode(NodePath(".:public_profile"), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "ProfileSync"
	sync.replication_config = cfg
	sync.set_multiplayer_authority(name.to_int())
	add_child(sync)
	sync.synchronized.connect(_apply_cosmetics)
	sync.delta_synchronized.connect(_apply_cosmetics)
	_add_bands()
	if is_multiplayer_authority():
		_publish_profile()
		Profile.changed.connect(_publish_profile)


## Owner: share our rank (and later cosmetics) with everyone.
func _publish_profile() -> void:
	public_profile = {"rank": Profile.rank(), "mask": Profile.data.equipped.get("mask", "mask_plain"),
		"outfit": Profile.data.equipped.get("outfit", "outfit_charcoal"),
		"perk": Profile.data.equipped.get("perk", ""),  # gear perks (#231) are public
		"hold_instead": bool(Settings.get_value("puzzle_hold_instead"))}  # so the host times it (#628)
	# The Character screen's look (#423), bounded on arrival. Nobody saved one yet:
	# nothing is sent and the others see the character picked from our peer id.
	if ToonKitSkin.enabled and Profile.data.get("toon_look") is Dictionary:
		public_profile["toon_look"] = CharacterScreen.saved_look(Profile.data)
	_apply_cosmetics()


## Mask and outfit from public_profile (#78), on every peer. Masks are generated
## models (#282, MaskModels) with the old shapes as the fallback; remote players
## wear theirs on the crew body (#68).
var _applied_look := ""
## The capsule mask node's depth: the shapes' spot in player.tscn, or centred on
## the head for a generated full-head model.
const MASK_SHAPE_Z := -0.32
const MASK_MODEL_Z := -0.05


func _apply_cosmetics() -> void:
	var key := "%s|%s" % [public_profile.get("mask", ""), public_profile.get("outfit", "")]
	if key == _applied_look or not is_inside_tree():
		return
	_applied_look = key
	var outfit := Unlocks.get_def(public_profile.get("outfit", ""))
	if _held_view != null and _held_view.hands != null:  # first-person mitts (#332): the outfit, lightened
		var oc: Color = outfit.look.color if not outfit.is_empty() else Color(0.2, 0.2, 0.22)
		_held_view.hands.set_color(oc.lightened(0.55))
	if not outfit.is_empty():
		var mat := StandardMaterial3D.new()
		mat.albedo_color = outfit.look.color
		mat.metallic = outfit.look.get("metal", 0.0)
		if outfit.look.get("glow", 0.0) > 0.0:
			mat.emission_enabled = true
			mat.emission = outfit.look.color
			mat.emission_energy_multiplier = outfit.look.glow
		_body.material_override = mat
		_trim.visible = outfit.look.has("trim") and not _trim.has_meta("crew_body_hidden")  # a crew body (#68) replaces it
		if outfit.look.has("trim"):
			(_trim.material_override as StandardMaterial3D).albedo_color = outfit.look.trim
	var mask := Unlocks.get_def(public_profile.get("mask", ""))
	if not mask.is_empty():
		apply_mask_look(_mask, mask.look)
		# A full-head model is centred on the head; the old shapes sat in front of it.
		_mask.position.z = MASK_MODEL_Z if _mask.has_node("MaskModel") else MASK_SHAPE_Z


## Builds a mask's mesh, material and extras on `mesh_node`. Static so the Locker
## preview can reuse it.
static func apply_mask_look(mesh_node: MeshInstance3D, look: Dictionary) -> void:
	for c in mesh_node.get_children():
		mesh_node.remove_child(c)  # now, so a new "MaskModel" keeps its name
		c.queue_free()
	if MaskModels.apply(mesh_node, look):
		return  # a generated mask model (#282); the shapes below are the fallback
	var mat := StandardMaterial3D.new()
	mat.albedo_color = look.get("color", Color.BLACK)
	mat.metallic = look.get("metal", 0.0)
	mat.roughness = 0.25 if look.get("metal", 0.0) > 0.5 else 0.8
	if look.get("glow", 0.0) > 0.0:
		mat.emission_enabled = true
		mat.emission = look.color
		mat.emission_energy_multiplier = look.glow
	var m: Mesh
	match look.get("shape", "box"):
		"sphere":
			var s := SphereMesh.new()
			s.radius = 0.2
			s.height = 0.3
			m = s
		"prism":
			var p := PrismMesh.new()
			p.size = Vector3(0.45, 0.3, 0.3)
			m = p
		_:
			var b := BoxMesh.new()
			b.size = Vector3(0.5, 0.18, 0.3)
			m = b
	(m as PrimitiveMesh).material = mat
	mesh_node.mesh = m
	if look.has("nose"):
		var nose := SphereMesh.new()
		nose.radius = 0.04
		nose.height = 0.08
		_extra(mesh_node, nose, look.nose, Vector3(0, -0.02, -0.18))
	if look.get("eyes", false):
		for x in [-0.1, 0.1]:
			var eye := BoxMesh.new()
			eye.size = Vector3(0.07, 0.05, 0.02)
			_extra(mesh_node, eye, Color(0.05, 0.05, 0.05), Vector3(x, 0.02, -0.155))
	if look.get("crown", false):
		var crown := PrismMesh.new()
		crown.size = Vector3(0.4, 0.18, 0.25)
		_extra(mesh_node, crown, look.color, Vector3(0, 0.18, 0))
	MaskModels.match_shadow(mesh_node)  # extras follow the mask (shadow only on our own)


static func _extra(parent: Node3D, mesh: PrimitiveMesh, color: Color, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)


func display_name() -> String:
	return name_for(name.to_int())


## Display name for a peer id, also for players whose node is gone (left the game):
## Steam names in Steam games, "Host" / "Crew N" on LAN (Network.display_name, #128).
static func name_for(id: int) -> String:
	return Network.display_name(id)


static func color_for_peer(id: int) -> Color:
	# Golden-ratio hue spacing gives distinct colours without a lookup table.
	return Color.from_hsv(fmod(id * 0.618034, 1.0), 0.65, 0.95)


## The first out-of-reach target any provider with aim_target() offers, or "".
static func first_aim_target(providers: Array, peer: int, eye: Vector3, forward: Vector3) -> String:
	for p in providers:
		if p.has_method("aim_target"):
			var t: String = p.aim_target(peer, eye, forward)
			if t != "":
				return t
	return ""


## The peer id a hold action targets: "player:<id>" -> id, anything else -> 0.
static func hold_target_id(target: String) -> int:
	return target.substr(7).to_int() if target.begins_with("player:") else 0


## Index of the first provider with something to offer, or -1.
static func pick_provider(answers: Array[Dictionary]) -> int:
	for i in answers.size():
		if not answers[i].is_empty():
			return i
	return -1


## Restraints first (tie/untie a player beats the level's "free teammate"), then the rest.
static func order_providers(nodes: Array[Node]) -> Array[Node]:
	var ordered: Array[Node] = []
	for n in nodes:
		if n.is_in_group("restraints"):
			ordered.append(n)
	for n in nodes:
		if not n.is_in_group("restraints"):
			ordered.append(n)
	return ordered


func _is_held(id: int) -> bool:
	return _restraints != null and _restraints.is_held(id)


## What this player's crew body (#68) shows. Synced state only, so every peer
## animates the same: restraints, cuffs, aim, stance, a carried bag, the mask
## (on, or off while casing) and the public profile's outfit and mask looks.
func body_state() -> Dictionary:
	var id := name.to_int()
	var outfit := Unlocks.get_def(public_profile.get("outfit", ""))
	var mask := Unlocks.get_def(public_profile.get("mask", ""))
	return {
		"tied": _is_tied(id),
		"cuffed": _heist != null and _heist.is_cuffed(id),
		"held": _is_held(id) or (_heist != null and _heist.has_method("is_nabbed") and _heist.is_nabbed(id)),
		"aiming": aiming,
		"crouching": crouching,
		"carrying": _heist != null and _heist.carried_bag(id) != null,
		"masked": _heist == null or not _heist.is_unmasked(id),
		"outfit_look": outfit.look if not outfit.is_empty() else {"color": Color(0.2, 0.2, 0.22)},
		"mask_look": mask.look if not mask.is_empty() else {},
		"toon_look": public_profile.get("toon_look", {}),
		# The cartoon body's poses (#332).
		"holding": str(_heist.carried_tool(id)) if _heist != null and _heist.has_method("carried_tool") else "",
		"dragged": false,  # nobody is dragged any more (the pick-up spec): carried bodies are limp
		"staggered": _punch_state("is_staggered", id),
		"knocked_out": _punch_state("is_knocked_out", id) or _my_limp_body() != null,  # knocked flat too (#416)
		"airborne": not is_on_floor(),
		"escaped": _heist != null and "escaped_ids" in _heist and id in _heist.escaped_ids,
		"punching": _punching_left > 0.0,
	}


## Seconds left of our own punch swing (#332), for body_state().
var _punching_left := 0.0
## Something punchable is in reach under the crosshair (#332): the HUD's hint.
var punch_hint := false
var _right_next := true  # punches alternate mitts
var _punch_queued := false  # LMB / RT pressed since the last physics step
var _punch_cd := 0.0  # our copy of the host's punch cooldown
var _was_knocked := false


## Pure (#332): may a player punch? Empty hands (no bag, tool, body or grab),
## no weapon (LMB fires it), free (not caught, tied, held or punched), masked.
static func can_punch(hands_empty: bool, weapon: bool, free_now: bool, masked: bool) -> bool:
	return hands_empty and not weapon and free_now and masked


## Pure (#332): the speed cap while staggered: a stumble at half walking pace.
static func punch_speed_cap(staggered: bool, speed: float) -> float:
	return minf(speed, WALK_SPEED * 0.5) if staggered else speed


## Hands free for a punch: nothing carried, nobody in your arms or grabbed.
func _hands_empty() -> bool:
	var id := name.to_int()
	if _heist == null or _heist.carried_item(id) != null or GoldCart.helping(_heist, id) != null \
			or BullionCart.helping(_heist.get("level"), id) != null:
		return false
	var hs = _heist.get_hostages() if _heist.has_method("get_hostages") else null
	if hs != null and str(hs.actions.get(id, [""])[0]) == "grab_civ":
		return false
	if _heist.has_method("carrying") and _heist.carrying(id) != "":
		return false  # someone in your arms
	if _heist.has_method("pushing_truck") and _heist.pushing_truck(id):
		return false
	return true


## A press of LMB / RT (`pressed`, a just-pressed edge: no hold latches touched).
## Returns whether a punch was thrown. The host decides what it hits.
func _try_punch(pressed: bool) -> bool:
	if not pressed or _heist == null or not _heist.has_method("get_punches") or _heist.get_punches() == null:
		return false
	var id := name.to_int()
	if _punch_cd > 0.0 or not can_punch(_hands_empty(), _weapon_in_hand(), _heist.can_act(id), not _heist.is_unmasked(id)):
		return false
	_punch_cd = Punches.COOLDOWN  # no swing the host would drop
	_punching_left = ToonBody.PUNCH_TIME
	var hands = _held_view.hands if _held_view != null else null
	if hands != null and hands.has_method("punch"):
		hands.punch(_right_next)
	_right_next = not _right_next
	_heist.get_punches().request_punch.rpc_id(1, -_camera.global_basis.z)
	return true


## Is a guard near us, who can see us, warning (HoldWatch, #379)? Then a hold
## doesn't advance. A guard behind a wall (warning a teammate, or a body) doesn't count.
func _hold_paused() -> bool:
	if _heist == null:
		return false
	for g in _heist.get_guards():
		if not is_instance_valid(g) or float(g.get("warning") if g.get("warning") != null else 0.0) <= 0.0:
			continue
		if (g.has_method("is_out") and g.is_out()) or g.get("tied") == true or g.get("surrendered") == true:
			continue
		if not HoldWatch.warned_near(global_position, [{"pos": g.global_position, "warning": 1.0}]):
			continue
		var q := PhysicsRayQueryParameters3D.create(g.global_position + Vector3(0, 1.5, 0), _head.global_position, DoorSwing.SIGHT_MASK)
		q.exclude = [get_rid()]
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return true
	return false


## The edge arrows for guards coming at us while we hold something (#379).
func _update_hold_watch(holding: bool) -> void:
	if not is_multiplayer_authority():
		return
	var cues: Array = []
	if holding and _heist != null:
		for g in _heist.get_guards():
			if not is_instance_valid(g):
				continue
			var before: Vector3 = _guard_last.get(g, g.global_position)
			_guard_last[g] = g.global_position
			if g.has_method("is_out") and g.is_out():
				continue
			if g.get("surrendered") == true or g.get("tied") == true:
				continue
			if HoldWatch.coming(g.global_position, g.global_rotation.y, global_position) \
					and HoldWatch.approaching(g.global_position, before, global_position):
				cues.append(snappedf(HoldWatch.cue_angle(global_position, _camera.global_rotation.y, g.global_position), 0.1))
	else:
		_guard_last.clear()
	hold_cues = cues
	if _hold_watch == null and not cues.is_empty():
		_hold_watch = HoldWatch.new()
		_hold_watch.name = "HoldWatch"
		add_child(_hold_watch)
	if _hold_watch != null:
		_hold_watch.set_cues(cues)


## LMB with a blue-screened lemon laptop in hand smacks it (#336). True if it did.
func _smack_laptop() -> bool:
	var lemons = _heist.get_lemons() if _heist != null and _heist.has_method("get_lemons") else null
	if lemons == null or not lemons.bluescreen or _heist.carried_tool(name.to_int()) != "laptop":
		return false
	lemons.request_smack.rpc_id(1)
	return true


var _was_limp := false


## This player's LimpBody while they're knocked out and limp (#411), or null.
func _my_limp_body() -> LimpBody:
	var lb = _heist.get_limp_bodies() if _heist != null and _heist.has_method("get_limp_bodies") else null
	return lb.body_for(self) if lb != null else null


## --dev-sprint-at (#417, session check D5): once in a heist with someone
## else, after Network.dev_sprint_at s, the flat direction to sprint in (at the
## nearest other player) for up to DEV_SPRINT_FOR s, until you're knocked down
## or held; Vector3.ZERO otherwise. Local: each peer drives its own player.
const DEV_SPRINT_FOR := 4.0
var _dev_sprint_t := 0.0
var _dev_sprint_done := false
func _dev_sprint_dir(delta: float, free: bool) -> Vector3:
	if Network.dev_sprint_at <= 0.0 or _dev_sprint_done or _heist == null or not _heist.is_active():
		return Vector3.ZERO
	var others: Array[Node3D] = []
	for p in _heist.get_players():
		if p != self:
			others.append(p)
	if others.is_empty():
		return Vector3.ZERO
	_dev_sprint_t += delta
	if _dev_sprint_t < Network.dev_sprint_at:
		return Vector3.ZERO
	if not free or _dev_sprint_t > Network.dev_sprint_at + DEV_SPRINT_FOR:
		_dev_sprint_done = true  # knocked down (or never got there): once is the check
		print("[dev-sprint] %s stops at (%.2f, %.2f)" % [name, global_position.x, global_position.z])
		return Vector3.ZERO
	var near: Node3D = null
	for p in others:
		if near == null or global_position.distance_to(p.global_position) < global_position.distance_to(near.global_position):
			near = p
	var d := near.global_position - global_position
	d.y = 0.0
	return d.normalized() if d.length() > 0.05 else -global_basis.z


## Knocked out and lying limp (#411): no moving yourself; the host owns the body.
func is_limp() -> bool:
	return _punch_state("is_knocked_out", name.to_int()) and _my_limp_body() != null


## Knocked out (#332): the view tips onto its side, then rights itself. A trip
## (#337) tips it part of the way.
func _ko_tilt(delta: float, knocked: bool, tripped := false) -> void:
	var goal := deg_to_rad(80.0) if knocked else (deg_to_rad(TRIP_TILT_DEG) if tripped else 0.0)
	_head.rotation.z = lerp_angle(_head.rotation.z, goal, 1.0 - exp(-6.0 * delta))
	if absf(_head.rotation.z) < 0.001:
		_head.rotation.z = 0.0


func _publish_hint(on: bool) -> void:
	punch_hint = on


## Punches (#332) asked about `id`: false while there's no Punches node.
func _punch_state(method: String, id: int) -> bool:
	var pn = _heist.get_punches() if _heist != null and _heist.has_method("get_punches") else null
	return pn != null and pn.call(method, id)


func _is_tied(id: int) -> bool:
	return _restraints != null and _restraints.is_tied(id)


## Below this you've fallen off the map and go back to spawn: 10 m under the
## lowest floor, and always 5 m under MoveGuard.FELL_BELOW so the host has seen
## you fall past it (and doesn't take the trip back for a teleport). Pure.
static func fall_reset_height(lowest_floor: float) -> float:
	return minf(lowest_floor - 10.0, MoveGuard.FELL_BELOW - 5.0)


## Crouched, the body is CROUCH_HEIGHT tall, so it fits through a vent (big
## maps, #259); standing back up waits until there's headroom.
const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.0


## Whether you end up crouched: you stay down while there's no room to stand. Pure.
static func stays_crouched(wants_crouch: bool, room_to_stand: bool) -> bool:
	return wants_crouch or not room_to_stand


## Owner: size the capsule for the stance (and keep you down under a low ceiling).
func _fit_stance() -> void:
	var col := get_node_or_null("Collision") as CollisionShape3D
	if col == null or not (col.shape is CapsuleShape3D):
		return
	var cap := col.shape as CapsuleShape3D
	var short := cap.height < STAND_HEIGHT - 0.01
	if not crouching and short:
		crouching = stays_crouched(false, _room_to_stand(cap.radius))
		if crouching:  # held down (a vent): no sprinting through it
			var flat := Vector2(velocity.x, velocity.z).limit_length(CROUCH_SPEED)
			velocity.x = flat.x
			velocity.z = flat.y
	_set_capsule(CROUCH_HEIGHT if crouching else STAND_HEIGHT)


## The capsule's height (every peer: remote copies follow the synced `crouching`,
## so nobody's interact ray hits a crawling teammate through a vent's lid).
func _set_capsule(h: float) -> void:
	var col := get_node_or_null("Collision") as CollisionShape3D
	if col == null or not (col.shape is CapsuleShape3D):
		return
	var cap := col.shape as CapsuleShape3D
	if not is_equal_approx(cap.height, h):
		cap.height = h
		col.position.y = h / 2.0


## Is there room above to stand up? (A standing capsule here hits only the floor.)
func _room_to_stand(radius: float) -> bool:
	if not is_inside_tree():
		return true
	var shape := CapsuleShape3D.new()
	shape.radius = radius - 0.05  # touching a wall isn't "no room"
	shape.height = STAND_HEIGHT - 0.1
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, STAND_HEIGHT / 2.0 + 0.05, 0))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Called on the owning machine when the host restarts the heist. `yaw` is the
## body's facing (heist.gd spawn_yaw: towards the van).
func respawn(pos: Vector3, yaw := 0.0) -> void:
	global_position = pos
	rotation = Vector3(0, yaw, 0)
	_head.rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	crouching = false
	_publish()


## Every peer: ease the head (and the body others see) to the stance's height.
func _update_stance(delta: float) -> void:
	var target := HEAD_CROUCH if crouching else HEAD_STAND
	_head.position.y = lerpf(_head.position.y, target, clampf(STANCE_LERP * delta, 0.0, 1.0))
	var body := get_node_or_null("Body") as Node3D
	if body != null:
		var s := _head.position.y / HEAD_STAND
		body.scale.y = s
		body.position.y = 0.9 * s
	var band := get_node_or_null("ColourBand") as Node3D
	if band != null:
		band.position.y = 1.15 * _head.position.y / HEAD_STAND
	if _trim != null:
		_trim.position.y = 0.6 * _head.position.y / HEAD_STAND


## Owner: copy the real transform into the synced fields.
func _publish() -> void:
	net_position = position
	net_yaw = rotation.y
	net_pitch = _head.rotation.x


## Remote copy: a new synced state arrived at local time `t_ms`.
## --net-delay=MS pretends it arrived later, to try the game under lag.
func _on_synchronized_at(t_ms: float) -> void:
	_interp.push(t_ms + Network.dev_net_delay_ms, net_position, net_yaw, net_pitch)


## Remote copy: show where this player was NetInterp.DELAY_MS ago, smoothly.
func _render_remote(now_ms: float) -> void:
	var s := _interp.sample(now_ms)
	if s.is_empty():
		return
	position = s.pos
	rotation.y = s.yaw
	_head.rotation.x = s.pitch


func _process(_delta: float) -> void:
	_update_stance(_delta)
	if is_multiplayer_authority():
		var lb := _my_limp_body()
		if lb != null:
			_head.global_position = lb.head_point()  # the view rides the limp body (#411)
	if not is_multiplayer_authority():
		_set_capsule(CROUCH_HEIGHT if crouching else STAND_HEIGHT)
	if _mask != null and _heist != null:
		# casing: the mask goes on (a crew body, #68, wears its own on the head bone)
		_mask.visible = not _heist.is_unmasked(name.to_int()) and not _mask.has_meta("crew_body_hidden")
	if is_multiplayer_authority():
		return
	_render_remote(Time.get_ticks_msec())
	var id := name.to_int()
	if _is_tied(id):
		_label.text = tr("TIED — hold E to untie")
		_label.modulate = Palette.danger(Palette.enabled())
	elif _heist != null and _heist.is_cuffed(id):
		_label.text = "CAUGHT — hold E to free"
		_label.modulate = Palette.danger(Palette.enabled())
	elif _heist != null and _heist.has_method("is_nabbed") and _heist.is_nabbed(id):
		_label.text = tr("%s (NABBED! Help!)") % (display_name() + rank_tag())
		_label.modulate = Palette.danger(Palette.enabled())
	elif _is_held(id):
		_label.text = tr("%s (carried)") % (display_name() + rank_tag())
		_label.modulate = Color(1, 0.7, 0.3)
	else:
		_label.text = display_name() + rank_tag()
		_label.modulate = Color.WHITE


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return
	if event.is_action_pressed("fire") and not event.is_echo() and _mouse_captured():
		_punch_queued = true  # a click between two physics steps still counts (#332)
	if event is InputEventMouseMotion and _mouse_captured():
		_look(Settings.look_delta(event.relative, Settings.get_value("mouse_sensitivity"), Settings.get_value("invert_y")))
	elif not holdup_lines.is_empty() and _mouse_captured():
		# Hold-up lines (#267): wheel / D-pad moves the highlight, 1-9 say one.
		if event.is_action_pressed("line_next"):
			_pick_step += 1
		elif event.is_action_pressed("line_prev"):
			_pick_step -= 1
		elif event is InputEventKey and event.pressed and not event.echo:
			var n := line_key_index(event.physical_keycode if event.physical_keycode != 0 else event.keycode)
			if n >= 0:
				_say_index = n


## Pure: the line a number key picks (KEY_1 -> 0 … KEY_9 -> 8), or -1.
static func line_key_index(keycode: int) -> int:
	return keycode - KEY_1 if keycode >= KEY_1 and keycode <= KEY_9 else -1


func _on_setting_changed(key: String) -> void:
	if key == "puzzle_hold_instead" and is_multiplayer_authority():
		_publish_profile()
	if key == "fov":
		_camera.fov = Settings.get_value("fov")


## Turn by (yaw, pitch) radians: from the mouse or the right stick (Settings, #93).
## Aiming down sights (#267) turns slower, in step with the zoom.
func _look(d: Vector2) -> void:
	if _feel != null:
		d *= look_scale(_feel.ads_amount())
	if _held_view != null:
		_held_view.add_look(d)
	rotate_y(FounderStatue.gate_turn(self, d.x))  # a carried statue stops at the walls
	_head.rotation.x = clampf(_head.rotation.x + d.y, -MAX_PITCH, MAX_PITCH)


## Pure (#267): look sensitivity for an aim blend (0..1): it follows the zoom.
static func look_scale(ads: float) -> float:
	return lerpf(1.0, CameraFeel.ADS_FOV, clampf(ads, 0.0, 1.0))


## Holding a weapon (the pistol or the taser) in the hand slot.
func _weapon_in_hand() -> bool:
	return _heist != null and _heist.carried_tool(name.to_int()) in Weapons.WEAPON_IDS


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return

	var id := name.to_int()
	# Moving is allowed in staging (walk around the van) and during the heist.
	var may_move: bool = _heist == null or _heist.can_move()
	var caught: bool = _heist != null and _heist.is_cuffed(id)
	var held := _is_held(id)
	var tied := _is_tied(id)
	if not tied:
		_loosen_sent = false  # untied (anywhere: on the floor too), so a re-tie asks afresh
	var nabbed: bool = _heist != null and _heist.has_method("is_nabbed") and _heist.is_nabbed(id)  # a guard's grip
	var knocked := _punch_state("is_knocked_out", id) or _my_limp_body() != null  # punched (#332), or knocked flat (#416)
	var staggered := _punch_state("is_staggered", id)  # punched (#332): wobbling, no actions
	var free := not (caught or held or tied or nabbed or knocked)
	# Loot slows you and blocks sprint/jump; drop (G) and throw (Q) work on anything you hold.
	var carrying: bool = _heist != null and _heist.carrying_heavy(id)
	var holding: bool = _heist != null and _heist.carried_item(id) != null
	var mouse_captured := _mouse_captured()
	var controls_active := mouse_captured and may_move and free
	puzzle_free = may_move and free and not staggered  # an open tool puzzle closes otherwise (#628)
	# Cuffed: a slow waddle, nothing else (guard-catch).
	var waddle := mouse_captured and may_move and caught and not (held or tied or nabbed)

	var input := Vector2.ZERO
	if controls_active or waddle or (knocked and mouse_captured):  # knocked out (#332): you can still look around
		if (controls_active or waddle) and not knotting():  # the arrows and the stick tie the knot (#635)
			input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down") if not knotting() and not dialing() else Vector2.ZERO  # the right stick turns the safe's dial (#637)
		if stick != Vector2.ZERO:
			_look(Settings.stick_look(stick, Settings.get_value("stick_sensitivity"), Settings.get_value("invert_y"), delta))
	if Network.dev_bot and may_move and free:
		_bot_time += delta
		rotation.y = _bot_time * 0.8  # turn slowly while walking forward
		input = Vector2(0, -1)
	var dev_sprint := _dev_sprint_dir(delta, may_move and free)  # --dev-sprint-at (#417)
	if dev_sprint != Vector3.ZERO:
		rotation.y = atan2(-dev_sprint.x, -dev_sprint.z)
		input = Vector2(0, -1)

	# Crouch (audit P1): a toggle; sprinting or jumping stands you up.
	if not free:
		crouching = false
	elif controls_active and not knotting() and Input.is_action_just_pressed("crouch"):
		crouching = not crouching
	# Aim down sights (#267): hold RMB / LT with a weapon in hand.
	var weapon := _weapon_in_hand()
	if not weapon or not controls_active:
		_unlatch("aim")
	aiming = controls_active and weapon and _held("aim")
	# Heisting for Dummies (#469): hold aim with the manual to read it (the host decides).
	if controls_active:
		ManualItem.want_read(_heist, id, Input.is_action_pressed("aim"))
		MapItem.want_read(_heist, id, Input.is_action_pressed("aim"))  # the bank's map, the same way (#575)
	# Both hands on the book or the map: slow, no sprint, no actions.
	var reading := ManualItem.reading_by(_heist, id) or MapItem.reading_by(_heist, id)
	var sprinting := controls_active and not carrying and not aiming and not reading and not staggered and Input.is_action_pressed("sprint") and input != Vector2.ZERO
	sprinting = sprinting or (dev_sprint != Vector3.ZERO and not carrying)
	if sprinting:
		crouching = false
	var speed := WALK_SPEED
	if carrying:
		speed = Perks.PACK_MULE_SPEED if Perks.has(self, "perk_pack_mule") else CARRY_SPEED
		speed = _heist.carry_speed(id, speed)  # a drum crawls; the hand truck rolls (#259)
	elif sprinting:
		speed = SPRINT_SPEED
	if crouching:
		speed = minf(speed, CROUCH_SPEED)
	if aiming:
		speed = minf(speed, WALK_SPEED * ADS_SPEED)
	if reading:
		speed = minf(speed, WALK_SPEED * ManualItem.READ_SPEED)
	if waddle:
		speed = CUFF_WADDLE
	speed = punch_speed_cap(staggered, speed)
	var dir := transform.basis * Vector3(input.x, 0.0, input.y)
	var accel := ACCEL
	if carrying:
		accel = CARRY_ACCEL if dir.length_squared() > 0.01 else CARRY_DECEL
	velocity.x = move_toward(velocity.x, dir.x * speed, accel * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, accel * delta)

	# Ladders (Grand Bank, #351): in a climb volume with no loot in hand (a tool
	# rides in a pocket), forward climbs and back goes down; no falling.
	var ladder: Ladder = Ladder.at(global_position) if free and not (holding and _heist.carried_tool(id) == "") else null
	var on_ladder: bool = ladder != null and Ladder.climbing(is_on_floor(), input, (-transform.basis.z).dot(ladder.toward))
	if on_ladder:
		velocity.x *= Ladder.horizontal_scale(input)
		velocity.z *= Ladder.horizontal_scale(input)

	# Jump with a little forgiveness (Phase 5): a press up to JUMP_BUFFER early
	# still counts on landing, and so does one up to COYOTE_TIME after stepping
	# off an edge.
	if controls_active and not knotting() and Input.is_action_just_pressed("jump"):
		_jump_buffer = JUMP_BUFFER
	else:
		_jump_buffer = maxf(0.0, _jump_buffer - delta)
	_coyote = COYOTE_TIME if is_on_floor() else maxf(0.0, _coyote - delta)
	var jump := controls_active and not carrying and _jump_buffer > 0.0 and _coyote > 0.0 and velocity.y <= 0.0
	if jump and crouching:
		crouching = false  # jump stands you up first
		jump = false
		_jump_buffer = 0.0
	if on_ladder:
		velocity.y = Ladder.climb_speed(input)
		_jump_buffer = 0.0
	elif jump:
		velocity.y = JUMP_VELOCITY
		_jump_buffer = 0.0
		_coyote = 0.0
	elif is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= GRAVITY * delta
	var limp_body := _my_limp_body()
	if limp_body != null:
		# Knocked out, limp (#411): the host's physics has the body; you lie where it lies.
		global_position = limp_body.rest_point()
		velocity = Vector3.ZERO
		_was_limp = true
	else:
		if _was_limp:
			_was_limp = false
			_head.position = Vector3(0, _head.position.y, 0)  # back on your own feet
		_fit_stance()
		move_and_slide()

	gait = Footsteps.gait_for(Vector2(velocity.x, velocity.z).length(), crouching) if (free or waddle) and is_on_floor() else Footsteps.GAIT_STILL
	# The hold-E timer with a tool in hand (not a bag, not while aiming).
	using_tool = _hold_tool if not aiming else ""  # last frame's hold (lock picks, ties: "")
	if _held_view != null:
		_held_view.aiming = aiming
		_held_view.using = (_hold > 0.0 or _hold_tool != "") and not aiming and _heist != null and _heist.carried_tool(name.to_int()) != ""
		_held_view.speed = Vector2(velocity.x, velocity.z).length() if is_on_floor() else 0.0
	if _feel != null:
		_feel.aiming = aiming
		_feel.step(delta, Vector2(velocity.x, velocity.z).length(), velocity.y, is_on_floor(), gait, crouching)
	var lvl = _heist.get("level") if _heist != null else null
	if global_position.y < fall_reset_height(lvl.lowest_floor() if lvl != null else 0.0):
		global_position = Vector3(0, 1, 2)
		velocity = Vector3.ZERO
	_publish()

	_punching_left = maxf(0.0, _punching_left - delta)
	_punch_cd = maxf(0.0, _punch_cd - delta)
	var trip = _heist.get_slip_trip() if _heist != null and _heist.has_method("get_slip_trip") else null
	_ko_tilt(delta, knocked, trip != null and trip.is_tripped(id))  # a trip tips the view a little (#337)
	if knocked != _was_knocked:
		_was_knocked = knocked
		print("[punch] me: %s" % ("knocked out" if knocked else "up again"))  # seen on this peer, not just the host
	var puzzling := _puzzle_panel != null and _puzzle_panel.is_open()  # a tool puzzle is a hold too (#629)
	_update_hold_watch(not (staggered or knocked) and (_hold > 0.0 or not _active_hold.is_empty() or puzzling))  # arrows while we hold (#379)
	if staggered or knocked:
		_punch_queued = false
		_update_interaction(delta, false)
		interact_prompt = tr("Slipped!") if trip != null and trip.is_tripped(id) else tr("Seeing stars…")
		if knocked and limp_body != null and limp_body.carried_by != 0:
			if tied:
				# Carried off, tied (the pick-up spec): no wriggling until the ropes are off.
				_loosen_input(mouse_captured, true)
			else:
				# Carried off (#411): mash Jump to wriggle free.
				interact_prompt = Glyphs.fill(tr("Carried off! Mash {jump} to wriggle free!"))
				if mouse_captured and Input.is_action_just_pressed("jump"):
					_heist.get_punches().request_wriggle.rpc_id(1)
					if _feel != null:
						_feel.shake(0.45)
		elif tied and limp_body != null:
			_loosen_input(mouse_captured, false)  # thrown or put down, tied: the ropes still
		_publish_hint(false)
		return
	if reading:
		controls_active = false  # reading: no interact, throw, fire or takedown (#469); walking stays
	if controls_active and not knotting() and Input.is_action_just_pressed("fire") and _smack_laptop():
		_punch_queued = false
	_try_punch(controls_active and not knotting() and (_punch_queued or Input.is_action_just_pressed("fire")))
	_punch_queued = false
	_update_interaction(delta, controls_active)
	if _take_prompt != "":  # shown alongside any E prompt
		interact_prompt = _take_prompt if interact_prompt == "" else interact_prompt + "\n" + _take_prompt
		if _take_progress > 0.0:
			interact_progress = _take_progress
	if _td_prompt != "":  # F: take down, shown alongside the rest
		interact_prompt = _td_prompt if interact_prompt == "" else interact_prompt + "\n" + _td_prompt
		if _td_progress > 0.0:
			interact_progress = _td_progress
	var pushing: bool = _heist != null and _heist.pushing_truck(id)  # the hand truck (#259)
	var limp = _heist.get_limp_bodies() if _heist != null and _heist.has_method("get_limp_bodies") else null
	var shouldering: bool = limp != null and limp.carried_by(id) != null  # someone in your arms (#410)
	if controls_active and not knotting() and (holding or pushing or shouldering) and Input.is_action_just_pressed("drop"):
		_heist.request_drop.rpc_id(1)
	elif controls_active and not knotting() and (holding or shouldering) and Input.is_action_just_pressed("throw"):
		_heist.request_throw.rpc_id(1)

	# Casing: unmasked, hold the mask key to put it on (one-way).
	if _heist != null and _heist.is_unmasked(id) and _heist.is_active():
		if controls_active and Input.is_action_pressed("mask"):
			_mask_hold += delta
			if _mask_hold >= _heist.MASK_TIME:
				_mask_hold = 0.0
				_heist.request_mask_up.rpc_id(1)
		else:
			_mask_hold = 0.0
		var hint := Glyphs.fill(tr("Hold {mask} to mask up"))  # the CASING badge says the rest
		interact_prompt = hint if interact_prompt == "" else hint + "\n" + interact_prompt
		if _mask_hold > 0.0:
			interact_progress = _mask_hold / _heist.MASK_TIME

	# Restrained: say so on the HUD, and Space struggles while held.
	if nabbed and not _was_nabbed and _feel != null:
		_feel.shake(1.0)  # "Got you!": the grab jolts the view
	_was_nabbed = nabbed
	if nabbed:
		# A guard's grip (GuardCatch): mash Jump or Interact to wriggle; the
		# bar is your wriggle, the gauge the cuffs closing.
		var catch: GuardCatch = _heist.get_guard_catch()
		if mouse_captured and (Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("interact")):
			catch.request_struggle_tap.rpc_id(1)
			if _feel != null:
				_feel.shake(0.45)  # the wriggle wobbles the view
		var cuffs := catch.cuff_progress(id)
		interact_prompt = Glyphs.fill(tr("NABBED! Mash {jump} to wriggle free!"))  # the gauge under the bar is the cuffs
		interact_progress = catch.struggle_of(id)
		interact_gauge = {"needle": cuffs, "lo": 0.0, "hi": cuffs}
	elif tied:
		_loosen_input(mouse_captured, false)


## Looks at whatever is under the crosshair and handles "hold E".
func _update_interaction(delta: float, controls_active: bool) -> void:
	_hold_tool = ""  # set again below only while a normal hold with a "tool" offer runs
	if _puzzle_panel != null and _puzzle_panel.is_open() and _puzzle_panel.tool() in ["laptop", "glass_cutter", "bolt_cutters"]:
		_hold_tool = _puzzle_panel.tool()  # the laptop's loop plays while typing the password (#630); the cutter moves (#631)
	aim_target = ""
	interact_prompt = ""
	interact_progress = 0.0
	interact_gauge = {}
	_take_prompt = ""
	_take_progress = 0.0
	_td_prompt = ""
	_td_progress = 0.0
	var e_down := _held("interact")
	if not controls_active and _td_target != "":
		_end_takedown()
	if not controls_active:
		holdup_lines = []  # paused, caught, grabbed: no list left on screen (#267)

	if _active_hold.is_empty() and knotting():
		_knot_panel.close()  # the host ended the tie (out of reach, they broke free...)
		_knot_t = -1.0
	if dialing() and (not controls_active or not str(_active_hold.get("kind", "")).begins_with("listen:")):
		_dial_panel.close()  # stopped listening at the safe
	# A restraint action we started lasts while E is held; the host checks range and rules.
	if not _active_hold.is_empty():
		# At a tie's knot (#279) the host has paused it: letting go of E doesn't end
		# it (pressing is how you pull it tight), and a press is a try.
		if controls_active and str(_active_hold.kind).begins_with("listen:"):
			_dial_beat()  # the safe's dial turns by hand (#637), the click on its waveform
		var knot := _knot_status()
		if controls_active and not knot.is_empty():
			_knot_beat(knot)
			return
		_knot_t = -1.0
		if knotting():
			_knot_panel.close()
		# After pressing at the knot the tie carries on by itself (a tap is enough,
		# as the prompt says), until it's done or the host ends it (out of reach).
		var carry := _knot_carry and _hold_live()
		if controls_active and (e_down or carry):
			_show_active_hold()
			return
		_active_hold.provider.request_action_end.rpc_id(1)
		_active_hold = {}
		_knot_carry = false
		_need_release = e_down

	if _heist == null or not controls_active:
		_hold = 0.0
		return

	var from := _head.global_position  # not the camera: it bobs (CameraFeel)
	var to := from - _camera.global_basis.z * INTERACT_REACH
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 2 | 4)
	query.collide_with_areas = true
	query.exclude = [get_rid()] + _heist.aim_excludes(global_position)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var target := ""
	if hit and hit.collider.has_meta("interact_id"):
		target = hit.collider.get_meta("interact_id")
	if target == "":
		# Nothing in reach: a provider may offer something farther off (the jammer
		# targets cameras 3 m up).
		target = first_aim_target(get_tree().get_nodes_in_group("interaction_providers"),
			name.to_int(), from, -_camera.global_basis.z)
	target = FounderStatue.retarget(_heist, target, name.to_int())  # E on a wobbling statue's carrier steadies it
	aim_target = target

	_update_take(delta, target)
	_update_takedown(target)
	var id_now := name.to_int()
	var person := target.begins_with("guard:") or target.begins_with("civ:") or target.begins_with("player:")
	_publish_hint(person and can_punch(_hands_empty(), _weapon_in_hand(), _heist.can_act(id_now), not _heist.is_unmasked(id_now)))

	var providers := order_providers(get_tree().get_nodes_in_group("interaction_providers"))
	var answers: Array[Dictionary] = []
	for p in providers:
		answers.append(p.get_interaction(target, name.to_int()) if target != "" else {})
	var idx := pick_provider(answers)
	if idx < 0:
		_hold = 0.0
		_hold_target = ""
		_unlatch("interact")  # toggle mode: looking away lets go
		if not e_down:
			_need_release = false
		return
	var info: Dictionary = answers[idx]
	var provider: Node = providers[idx]
	if info.get("info_only", false):
		# Just a hint (e.g. "Secure some loot first"): nothing to hold E for.
		interact_prompt = tr(info.prompt)
		_hold = 0.0
		_unlatch("interact")
		return
	if ToolPuzzles.is_puzzle(info):
		if Settings.get_value("puzzle_hold_instead"):
			info = ToolPuzzles.as_hold(info)  # the plain hold, slower (#628)
		else:
			_hold = 0.0
			_puzzle_offer(provider, target, info)
			return
	# A press, not a hold, in toggle mode (#94) and for instant offers (the job board).
	var press: bool = _toggle_mode() or float(info.get("time", 0.0)) <= 0.0
	interact_prompt = Glyphs.fill((tr("Press {interact} — %s") if press else tr("Hold {interact} — %s")) % tr(info.prompt))
	if info.has("hint"):  # e.g. the office door: "Needs lockpicks to open quietly"
		interact_prompt += "\n" + tr(info.hint)

	if info.has("hold_action"):
		# Timed on the host: start it now, and it runs for as long as E stays down.
		if not e_down:
			_need_release = false
		elif not _need_release:
			var target_id := hold_target_id(target)
			provider.request_action_start.rpc_id(1, info.hold_action, target_id)
			_active_hold = {"kind": info.hold_action, "target": target_id, "provider": provider}
			_knot_carry = false
		return

	if target != _hold_target:
		_hold = 0.0
		_hold_target = target

	if not e_down:
		_need_release = false
		_hold = 0.0
	elif not _need_release:
		if _hold <= 0.0:
			_heist.request_hold_start.rpc_id(1, target)  # the host times it (K15)
		if not _hold_paused():
			_hold += delta  # a guard in sight warning: the hold waits, nothing lost (#379)
	_hold_tool = info.get("tool", "") if _hold > 0.0 else ""  # the tool this hold runs (drill, laptop)

	# A drill that jams shows the whole job across its parts (#228): bar_from..bar_to.
	interact_progress = lerpf(info.get("bar_from", 0.0), info.get("bar_to", 1.0), clampf(_hold / info.time, 0.0, 1.0) if info.time > 0.0 else 0.0)
	if hold_fires(_hold, info.time, Input.is_action_just_pressed("interact")):
		provider.request_interact.rpc_id(1, target)
		_hold = 0.0
		_need_release = true
		_unlatch("interact")


## A tool puzzle on offer (#628): a press opens its panel (PuzzlePanel).
func _puzzle_offer(provider: Node, target: String, info: Dictionary) -> void:
	interact_prompt = Glyphs.fill(tr("Press {interact} — %s") % tr(info.prompt))
	if info.has("hint"):
		interact_prompt += "\n" + tr(info.hint)
	if _puzzle_panel == null:
		_puzzle_panel = PuzzlePanel.new()
		_puzzle_panel.name = "PuzzlePanel"
		_puzzle_panel.player = self
		add_child(_puzzle_panel)
	if Input.is_action_just_pressed("interact") and not _puzzle_panel.just_closed():
		_puzzle_panel.open(provider, target, info, _layout_seed())


## The open tool puzzle's panel (#628), or null.
func puzzle_panel() -> PuzzlePanel:
	return _puzzle_panel


## The synced layout seed (lockpick timings vary with it).
func _layout_seed() -> int:
	return int(_heist.get("layout_seed")) if _heist != null else 0


## Hold T on a teammate who carries loot to take it (host: heist.get_take/request_take).
func _update_take(delta: float, target: String) -> void:
	var info: Dictionary = _heist.get_take(target, name.to_int()) if target != "" else {}
	var t_down := _held("take")
	if info.is_empty():
		_take_hold = 0.0
		_unlatch("take")
		if not t_down:
			_take_need_release = false
		return
	_take_prompt = Glyphs.fill((tr("Press {take} — %s") if _toggle_mode() else tr("Hold {take} — %s")) % tr(info.prompt))
	if target != _take_target:
		_take_hold = 0.0
		_take_target = target
	if not t_down:
		_take_need_release = false
		_take_hold = 0.0
	elif not _take_need_release:
		if _take_hold <= 0.0:
			_heist.request_take_start.rpc_id(1, target)  # the host times it (K15)
		_take_hold += delta
	_take_progress = clampf(_take_hold / info.time, 0.0, 1.0)
	if _take_hold >= info.time:
		_heist.request_take_target.rpc_id(1, target)
		_take_hold = 0.0
		_take_need_release = true
		_unlatch("take")


## Hold F on a guard or civilian (#184): the host times it and re-checks every
## tick (a silent takedown fails if they turn and see you).
func _update_takedown(target: String) -> void:
	if _heist == null:
		return
	if aiming and _heist.carried_tool(name.to_int()) == "pistol" and _heist.get_holdup_lines() != null:
		if _td_target != "":
			_end_takedown()
		_update_lines(target)
		return
	holdup_lines = []
	_say_index = -1
	_pick_step = 0
	# LMB / RT fires a weapon in hand, like F (#267).
	var f_down := _held("takedown") or (_weapon_in_hand() and Input.is_action_pressed("fire"))
	if _td_target != "":
		var prov = _td_provider
		if prov != null and f_down and target == _td_target and prov.actions.has(name.to_int()):
			var st: Dictionary = prov.hold_status(name.to_int())
			_td_prompt = tr(st.get("prompt", ""))
			_td_progress = st.get("progress", 0.0)
			return
		if f_down and target == _td_target and _td_wait > 0:
			_td_wait -= 1  # the host hasn't confirmed the start yet
			return
		_end_takedown()
		_td_need_release = f_down
		return
	# Empty hands: a takedown. A weapon in hand: the weapon.
	var info: Dictionary = {}
	var provider = null
	for prov in [_heist.get_takedowns(), _heist.get_weapons()]:
		if prov != null and target != "":
			info = prov.get_takedown(target, name.to_int())
			if not info.is_empty():
				provider = prov
				break
	if info.is_empty():
		_unlatch("takedown")
		if not f_down:
			_td_need_release = false
		return
	_td_prompt = Glyphs.fill((tr("Press {takedown} — %s") if _toggle_mode() else tr("Hold {takedown} — %s")) % tr(info.prompt))
	if info.has("hint"):
		_td_prompt += "\n" + tr(info.hint)
	if not f_down:
		_td_need_release = false
	elif not _td_need_release:
		provider.request_action_start.rpc_id(1, target)
		_td_target = target
		_td_provider = provider
		_td_wait = 30  # frames to wait for the host's synced progress


## Aiming the pistol (#267): the hold-up lines for `target` (or the room) are
## listed on the HUD; F / LMB says the highlighted one, a number key says that one.
func _update_lines(target: String) -> void:
	var hl: HoldupLines = _heist.get_holdup_lines()
	var me := name.to_int()
	var lines := hl.available(me, target, _head.global_position, -_head.global_basis.z)
	var person := target if not target.begins_with("shot:") else ""
	if person != _lines_target:
		_lines_target = person
		holdup_lines = []  # someone new in the sights: start from their first line
	var stepped := _pick_step != 0
	if lines != holdup_lines:
		_lines_changed_ms = Time.get_ticks_msec()
	holdup_pick = keep_pick(holdup_lines, holdup_pick, lines, _pick_step)
	_pick_step = 0
	holdup_lines = lines
	# The warning shot sets off the alarm: F says it only once you've picked it
	# yourself (wheel / D-pad), never because the list shrank under you.
	if stepped:
		_shot_armed = holdup_pick < lines.size() and lines[holdup_pick] == "shot"
	elif holdup_pick >= lines.size() or lines[holdup_pick] != "shot":
		_shot_armed = false
	var say := -1
	if _say_index >= 0:
		say = _say_index
		_say_index = -1
	elif Input.is_action_just_pressed("takedown") or Input.is_action_just_pressed("fire"):
		# A list that just changed (the target stepped out of the sights) isn't
		# what the player was reading: ignore that press.
		if Time.get_ticks_msec() - _lines_changed_ms >= LINES_SETTLE_MS:
			say = holdup_pick
		if say >= 0 and say < lines.size() and lines[say] == "shot" and not _shot_armed:
			say = -1
	if say < 0 or say >= lines.size():
		return
	holdup_pick = say
	var line: String = lines[say]
	var single: bool = not HoldupLines.LINES[line].get("crowd", false) and line != "shot"
	hl.request_line.rpc_id(1, line, target if single else "")


## Pure (#267): the highlight after the list changes from `old` to `new` and
## moves by `step`: it stays on the same line when it's still there.
static func keep_pick(old: Array[String], pick: int, new: Array[String], step: int) -> int:
	if new.is_empty():
		return 0
	var at := 0
	if pick >= 0 and pick < old.size():
		at = maxi(new.find(old[pick]), 0)
	return posmod(at + step, new.size())


## Every peer (#267): this player fired (a warning shot or a tase). Our own
## view kicks; everyone sees a flash at the muzzle.
func on_fired(kind: String) -> void:
	var at := global_position + Vector3(0, 1.3, 0)
	if is_multiplayer_authority():
		if _held_view != null:
			_held_view.kick()
			at = _held_view.global_transform * Vector3(0.0, 0.02, -0.12)
		if _feel != null:
			_feel.kick()
	elif _heist != null and _heist.carried_item(name.to_int()) != null:
		at = (_heist.carried_item(name.to_int()) as Node3D).global_transform * Vector3(0.0, 0.03, -0.14)
	var flash := OmniLight3D.new()
	flash.light_color = Color(0.5, 0.8, 1.0) if kind == "tase" else Color(1.0, 0.75, 0.35)
	flash.light_energy = 3.0
	flash.omni_range = 3.0
	get_parent().add_child(flash)
	flash.global_position = at
	get_tree().create_timer(0.07).timeout.connect(flash.queue_free)


var _td_wait := 0
var _mask_hold := 0.0  # casing: seconds the mask key has been held
var _td_provider = null  # Takedowns or Weapons, while F is held


func _end_takedown() -> void:
	if _td_provider != null:
		_td_provider.request_action_end.rpc_id(1)
	_td_provider = null
	_td_target = ""
	_unlatch("takedown")


## The mouse is captured (playing), or a headless scenario stands in for it.
func _mouse_captured() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Network.dev_virtual_capture


## Pure: does a hold of `hold` s finish an offer that takes `time` s? An instant
## offer (time 0: the job board) fires only on a fresh press of E, never on E
## already held while turning onto it, nor with E up.
static func hold_fires(hold: float, time: float, just_pressed: bool) -> bool:
	if time <= 0.0:
		return just_pressed
	return hold >= time


## Pure: hold-to-toggle (#94). A press flips "holding"; no press keeps it.
static func toggle_hold(latched: bool, pressed_now: bool) -> bool:
	return not latched if pressed_now else latched


## Whether `action` counts as held: the button itself, or with the hold-to-toggle
## setting, latched on by one press and off by the next (or by _unlatch).
func _held(action: String) -> bool:
	if not Settings.get_value("hold_to_toggle"):
		_latched.erase(action)
		return Input.is_action_pressed(action)
	_latched[action] = toggle_hold(_latched.get(action, false), Input.is_action_just_pressed(action))
	return _latched[action]


## Let go of a toggled hold (it finished, or there's nothing to hold for).
func _unlatch(action: String) -> void:
	_latched.erase(action)


func _toggle_mode() -> bool:
	return Settings.get_value("hold_to_toggle")


## Is our hold still running on the host (its synced status has a prompt)?
func _hold_live() -> bool:
	var provider: Node = _active_hold.provider
	if not is_instance_valid(provider) or not provider.has_method("hold_status"):
		return false
	return str(provider.hold_status(name.to_int()).get("prompt", "")) != ""


## The host's synced status of our hold if it's paused at a tie's knot (#279), else {}.
func _knot_status() -> Dictionary:
	var provider: Node = _active_hold.provider
	if not is_instance_valid(provider) or not provider.has_method("hold_status"):
		return {}
	var st: Dictionary = provider.hold_status(name.to_int())
	return st if st.has("knot") else {}


## At a paused hold's beat: a tie's knot (#635, `rope`) or the safe by ear's
## click on the needle (SafeEar, #279's gauge).
func _knot_beat(st: Dictionary) -> void:
	if st.get("rope", false):
		_rope_beat(st)
	else:
		_needle_beat(st)


## The safe by ear's click: the needle sweeps from when we saw it; a press is
## judged here (fair under lag) and sent to the host.
func _needle_beat(st: Dictionary) -> void:
	var easy: bool = Settings.get_value("easy_timing")
	var key: String = st.knot
	if _knot_t < 0.0:
		_knot_t = SkillChecks.needle_start(key, 0, _layout_seed())
		_knot_sent = false
	_knot_t += get_physics_process_delta_time()
	var needle := SkillChecks.needle_at(_knot_t, easy)
	var centre := SkillChecks.zone_centre(key, 0, _layout_seed())
	interact_prompt = Glyphs.fill(tr(st.prompt))
	interact_progress = st.get("progress", 0.0)
	interact_gauge = SkillChecks.gauge(needle, centre, easy)
	if Input.is_action_just_pressed("interact") and not _knot_sent:
		_knot_sent = true  # one try: the host's answer ends the beat either way
		_knot_carry = true  # and the hold goes on without E held (a tap is enough)
		_active_hold.provider.request_knot.rpc_id(1, SkillChecks.pin_hit(needle, centre, easy))


## A tie's knot (#635): over, under, through in tonight's order on the knot's
## panel while the slack fills. Judged here (fair under lag) and sent to the
## host, which owns the progress and the cost (a slip: the yelp).
func _rope_beat(st: Dictionary) -> void:
	if Settings.get_value("puzzle_hold_instead"):
		_rope_hold(st)  # no flicks: a longer hold (#638 review)
		return
	if _knot_t < 0.0:
		_knot_t = 0.0
		_knot_sent = false
		if _knot_panel == null:
			_knot_panel = KnotPanel.new()
			_knot_panel.name = "KnotPanel"
			add_child(_knot_panel)
		_knot_panel.open(PuzzleKnot.make(str(st.knot), _layout_seed()), Settings.get_value("easy_timing"))
	_knot_t += get_physics_process_delta_time()
	interact_prompt = Glyphs.fill(tr(st.prompt))
	interact_progress = st.get("progress", 0.0)
	interact_gauge = {}
	var res := _knot_panel.result()
	if res != "" and not _knot_sent:
		_knot_sent = true  # one try: the host's answer ends the knot either way
		_knot_carry = true  # and the tie goes on without holding E
		_active_hold.provider.request_knot.rpc_id(1, res == "tight")


## A tie's knot with "Hold instead" on (#628, #638 review): hold E for
## PuzzleKnot.HOLD_INSTEAD and it's pulled tight; no panel, no flicks.
func _rope_hold(_st: Dictionary) -> void:
	if _knot_t < 0.0:
		_knot_t = 0.0
		_knot_sent = false
	if knotting():
		_knot_panel.close()
	_knot_t = PuzzleKnot.hold_step(_knot_t, _held("interact"), get_physics_process_delta_time())
	interact_prompt = Glyphs.fill(tr("Hold {interact} to pull the knot tight"))
	interact_progress = clampf(_knot_t / PuzzleKnot.HOLD_INSTEAD, 0.0, 1.0)
	interact_gauge = {}
	if _knot_t >= PuzzleKnot.HOLD_INSTEAD and not _knot_sent:
		_knot_sent = true
		_knot_carry = true
		_active_hold.provider.request_knot.rpc_id(1, true)


## Listening at a safe (#637): the dial's panel is up, fed the host's status.
func _dial_beat() -> void:
	var provider: Node = _active_hold.provider
	if not is_instance_valid(provider) or not provider.has_method("hold_status"):
		return
	if _dial_panel == null:
		_dial_panel = SafeDialPanel.new()
		_dial_panel.name = "SafeDialPanel"
		add_child(_dial_panel)
	if not SafeDialPanel.wanted():
		if _dial_panel.is_open():
			_dial_panel.close()
		return  # Hold instead (#628): the dial turns itself, only the clicks to press (#637 review)
	if not _dial_panel.is_open():
		_dial_panel.open(provider)
	_dial_panel.update(provider.hold_status(name.to_int()))


## Is the safe's dial up (#637)? Mouse and right stick turn it, not the view.
func dialing() -> bool:
	return _dial_panel != null and _dial_panel.is_open()


## The safe's dial (tests, scenarios), or null.
func dial_panel() -> SafeDialPanel:
	return _dial_panel


## Is the knot's panel up (#635)? The player stands still: its moves are the arrows.
func knotting() -> bool:
	return _knot_panel != null and _knot_panel.is_open()


## The knot's panel (tests, scenarios), or null.
func knot_panel() -> KnotPanel:
	return _knot_panel


## Tied (the pick-up spec): hold Jump to work the ropes loose (the host times
## it; progress is kept). `carried`: someone has you in their arms.
func _loosen_input(mouse_captured: bool, carried: bool) -> void:
	var want := mouse_captured and Input.is_action_pressed("jump")
	if want != _loosen_sent and _restraints != null:
		_loosen_sent = want
		_restraints.request_loosen.rpc_id(1, want)
	var text := tr("Carried off, TIED UP — hold {jump} to work the ropes loose") if carried \
		else tr("You're TIED UP — hold {jump} to work the ropes loose, or talk someone into untying you")
	interact_prompt = Glyphs.fill(text)
	interact_progress = _restraints.loosened(name.to_int()) if _restraints != null and _restraints.has_method("loosened") else 0.0


## HUD text and bar while holding E on a tie/untie, from the host's synced progress.
func _show_active_hold() -> void:
	var provider: Node = _active_hold.provider
	if provider.has_method("hold_status"):  # e.g. the teller: the provider says what to show
		var st: Dictionary = provider.hold_status(name.to_int())
		interact_prompt = Glyphs.fill(tr(st.get("prompt", "")))  # "" = refused or over; release E
		interact_progress = st.get("progress", 0.0)
		interact_gauge = st.get("gauge", {})  # the drill's heat meter (DrillHeat)
		_hold_tool = st.get("tool", "")  # ... and its loop and held-view motion
		return
	var target: int = _active_hold.target
	var other = get_parent().get_node_or_null(str(target))
	var who: String = other.display_name() if other != null else "them"
	var entry: Array = _restraints.actions.get(name.to_int(), [])
	if entry.is_empty():
		interact_prompt = ""  # the host refused or finished it; release E
		return
	var verbs := {"tie": tr("Tying up %s…"), "untie": tr("Untying %s…")}
	interact_prompt = verbs.get(_active_hold.kind, "%s…") % who
	interact_progress = entry[2]
