class_name HSClipAudit
extends RefCounted
## High Street's clipping audit (the owner's rule, 2026-12-06: no prop may
## intersect a wall, a floor, a ceiling, a door's way, a railing or another prop).
##
## A dev tool, not gameplay: tests/unit/test_high_street_clipping.gd builds the
## level with begin() called first, then run() gathers every placed prop with
## its real triangles in level space and reports:
##  (a) "prop"    two props whose surfaces cross deeper than DEEP;
##  (b) "wall" / "floor" / "ceiling" / "railing"   a prop reaching deeper than
##      DEEP into a built collider of the shell (HSShell's walls, the slabs,
##      the railings' boxes), or into the wall kit's pilasters and door casings;
##  (c) "door" / "stair"   a prop standing in a door's opening (HSRooms.DOORS)
##      or in a flight's walking space (HSLinks.STAIRS);
##  (d) "float"   a prop that neither rests on anything nor touches a wall or a
##      ceiling, or a floor piece hovering a little over its floor.
## Legitimate contact is not reported: a base on its floor, a wall piece on its
## wall's face, a thing on a table are flush (no crossing deeper than DEEP);
## what must overlap by design is in ALLOWED, a reason each.
##
## Where the props come from:
##  - HSArtProps.audit (set by begin()): every piece HSArtProps.place lays, the
##    dressing kit's pieces (HSDressing._place) and the ceiling pieces
##    (HSOverheads._place) with their triangles, and every box HSArtProps.dress
##    swapped for a model;
##  - the scene: every other visible mesh under the level that is not the
##    shell (STRUCTURE), a person or a merged batch: the greybox stand-ins,
##    the scripted obstacles and their models, the loot, the signs' boards;
##  - the wall kit's pilasters, piers, lamps and casings (lvl.walls.placed) and
##    the railings', stairs' and fences' art, as TRIM: tested against the props,
##    never against the shell or each other.
##
## How deep a crossing is: against a box (a wall, a slab, a door's way) the
## prop's triangles are cut to the box and measured from its nearest face;
## between two props, their triangles must really cross, and the depth is how
## far one's corners lie behind the other's crossed faces, never more than
## their bounds overlap. Limits: a prop wholly inside another (no surface
## crosses) and paper-thin decals (thinner than DEEP) are not seen; a flight's
## ramp is tested by the STAIRS table, not its turned collider.

## Deeper than this is a clip (m).
const DEEP := 0.02
## Within this of a wall, a ceiling or a top is touching it (m).
const TOUCH := 0.04
## Rounding: a crossing of exactly DEEP is not deeper than it.
const EPS := 0.0005
## A floor piece hovering between DEEP and this over its floor is reported (m).
const HOVER := 0.3
## A door's way: this far either side of its wall's line, this high, and its jambs' casing left out (m).
const DOOR_DEPTH := 0.45
const DOOR_HEIGHT := 2.0
const DOOR_JAMB := 0.12
## A flight's walking space: from this to this above its ramp, its sides left out by this (m).
const STAIR_FOOT := 0.12
const STAIR_HEAD := 1.9
const STAIR_SIDE := 0.08
## Rooms other work is rebuilding: their findings are listed apart and the test does not fail on them.
## (None now: the deposit hall, the coal workings, the tunnel and the cellar came out on 2026-12-06.)
const IN_FLUX: Array[String] = []

## The shell's bodies by node name (digits dropped): walls, slabs, railings, stairs. Not props.
const STRUCTURE: Array[String] = ["Wall", "Railing", "Ground", "Parapet", "Fence", "Neighbour", "CafeRoof", "BinYardFence",
	"FireEscapeLanding", "AtriumLanternSolid", "GrandStair*", "StaffStair*", "VaultStair*", "DepositStair*", "FireEscape*",
	"*Floor", "*Ceiling", "VaultUnderside", "MineIncline*", "MineLining", "Dressing*", "TellersCounterSolid", "TellersScreenSolid", "CanopyPosts", "@*"]
## Shell bodies that are only the collider of something drawn as a prop or as TRIM (the tellers' counter, the
## canopy's posts, the lantern, the fences' art): that is what is tested, not its box.
const COLLIDER_ONLY: Array[String] = ["TellersCounterSolid", "TellersScreenSolid", "CanopyPosts", "AtriumLanternSolid", "Fence",
	"BinYardFence", "Dressing*"]
## Top nodes that are neither props nor shell: people, lights, air, merged batches (their pieces are noted one by one).
const IGNORED: Array[String] = ["Nav", "NavZone*", "Population", "WallDressing", "Lighting", "Atmosphere*", "LightShafts", "DustMotes",
	"Dressing", "DressingArt", "RailingArt", "HallArt", "SecurityArt", "CafeBackArt", "CafeBackShadows", "CellarArt*", "DepositHall", "DepositHallArt*", "YardArt", "Overheads", "OverheadsArt*", "Van", "VanDoor",
	"HallFloorInlay", "MineDust", "*Light", "MineLamp*", "MineBacking"]
## Top nodes whose children are each a prop.
const GROUPS: Array[String] = ["StreetFront", "Signage"]
## Art kinds that are the shell's own finish (HSRailings, HSYardArt, the freezer's lining): TRIM.
const TRIM_KINDS: Array[String] = ["rail_*", "stair_*", "stringer_*", "yard_fence*", "fire_escape", "freezer_panel",
	# #863, the mineshaft's own shell (HSMineshaft): the rock on its linings, its roofs, the concrete poured down it, the
	# rubble at the rock's foot and the falls that lie against it, its timbering (sets, props, packs, trestle, guards,
	# the shaft's collar), its roads and rails. What was left behind in it (tubs, lamps, tools, heaps) is props.
	"ms_wall_*", "ms_roof_*", "ms_concrete_wall*", "ms_skirt_*", "ms_cavein", "ms_frame_*", "ms_post", "ms_stub_cap", "ms_lagging",
	"ms_crib_*", "ms_trestle_*", "ms_handrail*", "ms_shaft_collar", "ms_incline_floor", "ms_track*", "ms_rope",
	# #872: the coal seam's strip along the linings (the rock's own), and the lamp standards by the trestle with their arms.
	"ms_seam*", "ms_pole", "ms_lamp_arm"]
## The wall kit's pieces that stand proud of a wall (HSWalls): TRIM.
const WALL_TRIM: Array[String] = ["pilaster", "pier", "sconce_body", "jamb", "head", "key"]

## Pairs that overlap by design: [kind, kind or a finding's type ("wall", "door", ...), why]. Kinds are globs.
const ALLOWED: Array = [
	# The mineshaft (#863): what runs on the rail stands on it, and the rail is the road's own (TRIM).
	["ms_tub", "ms_track*", "a tub stands on the rails, its wheels' flanges inside them"],
	["ms_tub", "float", "a tub stands on the rails, not the floor"],
	["ms_buffer", "ms_track*", "the buffer's baulks are crossed over the rail's end"],
	# The bank's footing in the drift (#870: the mineshaft kit's, in HSMineBreach's BankFooting box, as bank_footing was):
	# poured against the rock and onto an old set, whose sheared cap still sticks out of it.
	["ms_footing", "wall", "the bank's footing is poured against the drift's wall"],
	["ms_footing", "floor", "the footing goes down into the floor"],
	["ms_footing", "ms_wall_*", "the footing is poured against the rock: the lining's modules run a hand behind its edges"],
	["ms_crushed_set", "ms_footing", "the crushed set's cap is cast into the footing that came down on it"],
	# #872: the footing was poured down a hole in the drift's roof, whose rock closes round it; a lantern hangs on
	# its standard's hook.
	["ms_footing", "ms_roof_*", "the footing comes down through the drift's roof: the rock closes round it"],
	["ms_lantern", "ms_lamp_arm", "the lantern's ring hangs on the arm's hook"],
	# The street front (HSStreet, HSSignage) is built into the street wall: the fascia's and the awning's backs
	# are set in it and over the piers and door casings under them, neighbouring bays share a console, the
	# blade sign's bracket is let into the fascia, and the lamp standards are engaged in the plinth.
	["fascia_bay*", "wall", "the fascia's back is set in the street wall"],
	["fascia_bay*", "wall_*", "the fascia sits on the frontage's piers and door casings"],
	["fascia_bay*", "fascia_bay*", "neighbouring bays share a console"],
	["fascia_bay*", "BladeSign", "the blade sign's bracket is let into the fascia"],
	["cafe_awning", "wall", "the awning's frame is fixed into the café's front"],
	["cafe_awning", "wall_*", "the awning hangs over the café door's casing"],
	["street_lamp", "wall", "the lamp standards are engaged in the frontage's plinth"],
	["loading_canopy", "yard_floodlight", "the floodlight is bolted to the canopy's beam"],
	["yard_gate", "yard_fence*", "the gate's frame meets the fence's end posts"],
	# The tellers' line (HSHall) is one run of counter modules and piers built into the wall between the hall
	# and the tellers; the name board is mounted on the gate's piers.
	["TellersCounter", "TellersCounter", "counter modules butt into each other"],
	["TellersCounter", "TellersPier", "a counter module runs into its pier"],
	["Tellers*", "wall", "the tellers' line is built into its wall"],
	["TellersPier", "wall_jamb", "the gate's piers carry its casing"],
	["NameBoard", "TellersPier", "the name board is mounted on the gate's piers"],
	["NameBoard", "wall_key", "the name board hangs over the gate's keystone"],
	# Doors, gates and what stands in a doorway on purpose.
	["GlassDoorSurround", "wall", "a door surround is set in its wall's opening"],
	["GlassDoorSurround", "GlassDoor", "the door hangs in its surround"],
	["VaultDoorArt", "wall", "the vault door's surround is set in its wall's opening"],
	["VaultDoorArt", "Vault*", "the vault door and its wheels, dial and thermal lock are fitted into its face"],
	["GlassDoor", "door", "a door stands in its doorway"],
	["teller_gate", "door", "a gate stands in its doorway"],
	["SideDoor", "door", "a door stands in its doorway"],
	["StaffDoor", "door", "a door stands in its doorway"],
	["LobbyDoor", "door", "a door stands in its doorway"],
	["TimeLockGate", "door", "a gate stands in its doorway"],
	["side_door", "door", "a door stands in its doorway (its painted leaves, HSVaultArt)"],
	["staff_door", "door", "a door stands in its doorway (its painted leaves, HSVaultArt)"],
	["lobby_door", "door", "a door stands in its doorway (its painted grille, HSVaultArt)"],
	["timelock_gate", "door", "a gate stands in its doorway (its painted bars, HSVaultArt)"],
	["VaultDoor", "door", "the vault door stands in its doorway"],
	["Cam*", "CamBracket", "a camera's housing hangs on its bracket's boss (HSSecurityArt)"],
	["day_grille", "door", "the strongroom's folding gate is parked open in its doorway's reveal (HSDepositHall's DayGrille, in its art)"],
	# The cellar's boarded doorway and the workings' portals: masonry and timber built into their wall's
	# opening, up to the slab; the boards are nailed across the arch, under the joist over it.
	["cellar_arch", "door", "the arch is the doorway's own surround"],
	["cellar_arch", "wall", "the arch is built into its wall's opening"],
	["cellar_arch", "ceiling", "the arch's masonry runs up into the slab"],
	["cellar_arch", "cellar_boards", "the boards are nailed across the arch"],
	["cellar_arch", "cellar_joist", "the joist bears on the arch's head"],
	["cellar_boards", "door", "the boards shut the cellar's doorway"],
	["cellar_boards", "ceiling", "the boards reach the doorway's head"],
	["cellar_boards", "cellar_joist", "the top board is nailed to the joist over the doorway"],
	["tunnel_mouth", "door", "the mouth's packing frames its doorway"],
	["tunnel_mouth", "wall", "the mouth's packing is built into its wall's opening"],
	["tunnel_mouth", "ceiling", "the mouth's packing runs up into the slab"],
	["tunnel_mouth", "floor", "the mouth's packing meets the tunnel's low roof"],
	["gallery_set", "wall", "the gallery's timber set frames its mouth, in the wall's opening"],
	["mine_track", "door", "the rail runs on through the doorway into the tunnel"],
	["mine_track", "coal_cart", "the cart stands on its rails"],
	# The hatch's collar lines the hole through the ground's thickness, between the two trimmer joists, in the
	# corner against the freezer's wall; the ladder hooks over its rim, under the leaf.
	["hatch_collar", "ceiling", "the collar lines the hatch's hole through the slab"],
	["hatch_collar", "wall", "the hatch is cut against the cellar's wall"],
	["hatch_collar", "cellar_joist", "the collar is framed by its two trimmer joists"],
	["cobweb_corner", "cellar_joist", "a cobweb clings to the joist it hangs from"],
	["*_bulb", "float", "the bulbs hang from the cellar's ceiling panel (HSCellarArt.CEIL, 5 cm under the slab)"],
	# Loose fill and rough rock: heaps, spills and rubble are modelled 2-4 cm into the floor so no edge
	# floats, the cave-in chokes the gallery wall to wall and the bank's footing is poured across it.
	["coal_spill", "floor", "loose coal is bedded in the floor"],
	["coal_spill", "mine_track", "loose coal lies over the rail"],
	["coal_spill", "tunnel_lump", "loose coal lies against the rock"],
	["tunnel_lump", "floor", "a rock bulge is bedded in the floor"],
	["mine_bucket", "floor", "bedded in the coal floor (3 cm)"],
	["miner_helmet", "floor", "bedded in the coal floor (3 cm)"],
	["gallery_rubble", "floor", "the fall is bedded in the floor"],
	["gallery_rubble", "wall", "the fall chokes the gallery wall to wall"],
	["gallery_rubble", "bank_footing", "the footing is poured over the fall"],
	["bank_footing", "wall", "the bank's foundation wall runs across the gallery, into its sides"],
	["bank_footing", "floor", "the footing goes down into the floor"],
	["mine_cap", "mine_notice", "the notice is nailed to the cap"],
	["tunnel_post", "tunnel_cap", "a cap is notched onto its posts"],
	["DepositCash", "deposit_box", "a cash bag waits inside its box, behind the door, until the box opens (HSDepositBox)"],
	["DepositCash", "DepositBox", "a cash bag waits inside its box, behind the door, until the box opens (HSDepositBox)"],
	["CellarBoards", "door", "the boards shut the cellar's doorway"],
	["CellarBoards", "ceiling", "the boards reach the doorway's head"],
	["CellarWineRack", "door", "the wine rack hides the boarded doorway (HSCafeBack)"],
	["freezer_strip_curtain", "door", "the strip curtain hangs in the freezer's doorway"],
	["freezer_strip_curtain", "wall_head", "the strip curtain hangs from the doorway's head"],
	["kitchen_back_door", "wall_jamb", "a door pinned open hangs on its jamb"],
	["kitchen_back_door", "door", "a door pinned open: its hinge edge is in the doorway"],
	["kitchen_swing_door", "wall_jamb", "a door pinned open hangs on its jamb"],
	["freezer_door", "wall_jamb", "a door swung open hangs on its jamb"],
	["freezer_door", "wall", "a door swung open: its hinge edge is in the doorway's reveal"],
	["*door", "float", "a door's leaf clears its floor"],
	["freezer_hatch", "floor", "the hatch's leaf and rim sit in its floor opening"],
	["stair_sign", "stair_sign", "a landing's two boards share one post (HSDressing._sign_spot)"],
	# The freezer's frost lies on its lining; the vault cage's bars run into its walls and each other.
	["freezer_frost_*", "freezer_panel", "the frost lies on the freezer's lining"],
	["CageBars", "wall", "the cage's bars run into the vault's walls"],
	["CageBars", "CageBars", "the cage's sides meet at its corner"],
	# Not High Street's props: the dispatch van's map and manual hang inside the van (the base level's).
	["BankMap", "float", "hangs in the dispatch van"],
	["Manual", "float", "hangs in the dispatch van"],
	# Known, not fixed here: the base level's camera has no bracket, so a ceiling camera hangs 0.1 m under its
	# ceiling (Level._add_camera, every map).
	["Cam*", "float", "the base level's camera model has no bracket"],
]

## A finding's types.
const PROP := "prop"
const FLOAT := "float"


## Start noting pieces: call before the level is built.
## Whether the level being read is mirrored (run()).
static var _flip := false


static func begin() -> void:
	HSArtProps.audit = []


## Stop noting (call when done: the notes hold every piece's triangles).
static func end() -> void:
	HSArtProps.audit = null


## The audit of built level `lvl`. Returns {props, trim, solids, findings}; a finding is {type, room, k, a, b,
## depth, at, flux}. A mirrored layout is read back into plan space (x flipped), so its rooms, doors and
## flights are the tables' and its findings' places compare with layout 0's.
static func run(lvl: HighStreetLevel) -> Dictionary:
	_flip = lvl.mirrored
	var props := collect(lvl)
	var solids := structure(lvl)
	var found: Array[Dictionary] = []
	found.append_array(_against_shell(props, solids))
	found.append_array(_against_props(props))
	found.append_array(_in_the_way(props))
	found.append_array(_floating(props, solids))
	var out: Array[Dictionary] = []
	for f in found:
		if _allowed(str(f.a_kind), str(f.b_kind)) or _allowed(str(f.a_kind), str(f.type)):
			continue
		f["flux"] = str(f.room) in IN_FLUX
		out.append(f)
	out.sort_custom(func(p: Dictionary, q: Dictionary) -> bool:
		return str(p.room) < str(q.room) if str(p.room) != str(q.room) else float(p.depth) > float(q.depth))
	var trim := 0
	for p in props:
		if p.trim:
			trim += 1
	return {"props": props.size() - trim, "trim": trim, "solids": solids.size(), "findings": out}


## The findings as lines: room, type, the two things with where they stand, the depth.
static func report(result: Dictionary) -> String:
	var lines: PackedStringArray = []
	lines.append("[hs-clip] %d props, %d trim pieces, %d shell boxes: %d findings" % [result.props, result.trim, result.solids,
		(result.findings as Array).size()])
	for f: Dictionary in result.findings:
		lines.append("[hs-clip] %-5s %-7s %s  x  %s  depth %.3f m  at %s  box %s%s" % [f.room, f.type, f.a, f.b, f.depth,
			"(%.2f, %.2f, %.2f)" % [f.at.x, f.at.y, f.at.z], f.box, "  (room in flux)" if f.flux else ""])
	return "\n".join(lines)


# --- Gathering -----------------------------------------------------------------------------

## Every prop and trim piece: {kind, name, room, k, box, tris, trim}.
static func collect(lvl: HighStreetLevel) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dressed := {}
	var notes: Array = HSArtProps.audit if HSArtProps.audit != null else []
	for e: Dictionary in notes:
		if e.has("node"):
			if is_instance_valid(e.node):
				dressed[e.node] = e.kind
			continue
		_add(out, str(e.kind), e.tris, _matches(str(e.kind), TRIM_KINDS))
	for p: Dictionary in lvl.walls.get("placed", []):
		if not (p.piece in WALL_TRIM) or not HSWalls._kit.has(p.piece):
			continue
		var piece: Dictionary = HSWalls._kit[p.piece]
		var v: PackedVector3Array = piece.v
		var tris := PackedVector3Array()
		for i: int in (piece.i as PackedInt32Array):
			tris.append((p.xf as Transform3D) * v[i])
		_add(out, "wall_" + str(p.piece), tris, true, "", true)  # (the plan is in plan space already)
	var inv := lvl.global_transform.affine_inverse()
	var tops: Array[Node] = []
	for c in lvl.get_children():
		if c == lvl._nav:
			tops.append_array(c.get_children())
		elif _matches(_base(c.name), GROUPS):
			tops.append_array(c.get_children())
		else:
			tops.append(c)
	for top in tops:
		var base := _base(top.name)
		if top is CharacterBody3D or _matches(base, IGNORED) or _matches(base, STRUCTURE):
			continue
		var tris := PackedVector3Array()
		var kind := base
		if top.get_script() != null and (top.get_script() as Script).resource_path.ends_with("world_sign.gd"):
			kind = "stair_sign" if base.begins_with("Sign") else "sign"
		var meshes: Array[Node] = top.find_children("*", "MeshInstance3D", true, false)
		if top is MeshInstance3D:
			meshes.append(top)
		for mi: MeshInstance3D in meshes:
			if mi.mesh == null or not mi.is_visible_in_tree() or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				continue
			if dressed.has(mi):
				kind = dressed[mi]
			tris.append_array((inv * mi.global_transform) * mi.mesh.get_faces())
		if not tris.is_empty():
			_add(out, kind, tris, false, str(top.name))
	return out


static func _add(out: Array[Dictionary], kind: String, tris: PackedVector3Array, trim: bool, node := "", planned := false) -> void:
	if tris.size() < 3:
		return
	if _flip and not planned:  # back into plan space, the triangles still wound the same way
		for i in range(0, tris.size() - 2, 3):
			var a := tris[i]
			var b := tris[i + 1]
			var c3 := tris[i + 2]
			tris[i] = Vector3(-a.x, a.y, a.z)
			tris[i + 1] = Vector3(-c3.x, c3.y, c3.z)
			tris[i + 2] = Vector3(-b.x, b.y, b.z)
	var box := AABB(tris[0], Vector3.ZERO)
	for p in tris:
		box = box.expand(p)
	var c := box.get_center()
	var k := floori((c.y + 0.15) / Storey.HEIGHT)
	var room := HSRooms.room_at(k, c.x, c.z)
	out.append({"kind": kind, "room": room if room != "" else "-", "k": k, "box": box, "tris": tris, "trim": trim,
		"name": "%s%s (%.2f, %.2f, %.2f)" % [kind, "" if node == "" or node == kind else " [%s]" % node, c.x, box.position.y, c.z]})


## The shell's box colliders, axis-aligned ones only: {kind, box}.
static func structure(lvl: HighStreetLevel) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var inv := lvl.global_transform.affine_inverse()
	for body: StaticBody3D in lvl.find_children("*", "StaticBody3D", true, false):
		var base := _base(body.name)
		if not _matches(base, STRUCTURE) or _matches(base, COLLIDER_ONLY) or body.get_script() != null:
			continue
		for c in body.get_children():
			if not (c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D) or (c as CollisionShape3D).disabled:
				continue
			var size: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
			var xf: Transform3D = inv * (c as CollisionShape3D).global_transform
			var box := xf * AABB(-size / 2.0, size)
			if box.get_volume() > size.x * size.y * size.z * 1.02 + 0.0001:
				continue  # turned (a flight's ramp): the STAIRS table speaks for it
			if _flip:
				box.position.x = -box.end.x
			out.append({"kind": base, "box": box})
	return out


# --- (b) the shell -------------------------------------------------------------------------

static func _against_shell(props: Array[Dictionary], solids: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in props:
		if p.trim:
			continue
		var box: AABB = p.box
		for s in solids:
			var sb: AABB = s.box
			if _overlap(box, sb) <= DEEP:
				continue
			var hit := _into_box(p, sb)
			if hit.is_empty() or float(hit.depth) <= DEEP + EPS:
				continue
			var kind := str(s.kind)
			var type := "wall"
			if kind == "Railing":
				type = "railing"
			elif sb.size.y < 1.0:  # a slab: the floor a prop stands on, or the ceiling over it
				type = "ceiling" if box.get_center().y < sb.get_center().y else "floor"
			out.append(_finding(type, p, "%s %s" % [kind, _where(sb)], type, hit.depth, hit.at))
	return out


## How far prop `p`'s triangles reach into box `b`: {depth, at} or {} (nothing of it inside).
static func _into_box(p: Dictionary, b: AABB) -> Dictionary:
	var tris: PackedVector3Array = p.tris
	var lo := Vector3.INF
	var hi := -Vector3.INF
	var grown := b.grow(0.001)
	for i in range(0, tris.size(), 3):
		var tb := AABB(tris[i], Vector3.ZERO).expand(tris[i + 1]).expand(tris[i + 2])
		if not grown.intersects(tb.grow(0.0005)):
			continue
		for q in _clip(tris[i], tris[i + 1], tris[i + 2], b):
			lo = lo.min(q)
			hi = hi.max(q)
	if lo.x == INF:
		return {}
	var depth := INF
	for axis in 3:
		depth = minf(depth, minf(hi[axis] - b.position[axis], b.end[axis] - lo[axis]))
	return {"depth": depth, "at": (lo + hi) / 2.0}


## Triangle a-b-c cut to box `b` (Sutherland-Hodgman): the polygon's corners, [] if outside.
static func _clip(a: Vector3, c: Vector3, d: Vector3, b: AABB) -> PackedVector3Array:
	var poly := PackedVector3Array([a, c, d])
	for axis in 3:
		for side in 2:
			var limit: float = b.position[axis] if side == 0 else b.end[axis]
			var next := PackedVector3Array()
			for i in poly.size():
				var p := poly[i]
				var q := poly[(i + 1) % poly.size()]
				var p_in: bool = p[axis] >= limit if side == 0 else p[axis] <= limit
				var q_in: bool = q[axis] >= limit if side == 0 else q[axis] <= limit
				if p_in:
					next.append(p)
				if p_in != q_in:
					next.append(p.lerp(q, (limit - p[axis]) / (q[axis] - p[axis])))
			poly = next
			if poly.is_empty():
				return poly
	return poly


# --- (a) prop against prop -----------------------------------------------------------------

static func _against_props(props: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var order: Array[Dictionary] = props.duplicate()
	order.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return (p.box as AABB).position.x < (q.box as AABB).position.x)
	for i in order.size():
		var a := order[i]
		var ab: AABB = a.box
		for j in range(i + 1, order.size()):
			var b := order[j]
			var bb: AABB = b.box
			if bb.position.x > ab.end.x:
				break
			if a.trim and b.trim:
				continue
			var d1 := _overlap(ab, bb)
			if d1 <= DEEP or _allowed(str(a.kind), str(b.kind)):
				continue
			var hit := _crossing(a, b, ab.intersection(bb).grow(0.002))
			if hit.is_empty():
				continue
			var depth := minf(d1, float(hit.depth))
			if depth <= DEEP + EPS:
				continue
			var first := b if a.trim else a  # the prop first, the trim it meets second
			var second := a if a.trim else b
			out.append(_finding(PROP, first, str(second.name), str(second.kind), depth, hit.at))
	return out


## Whether the surfaces of `a` and `b` cross inside `region`, and how deep: {depth, at} or {}.
static func _crossing(a: Dictionary, b: Dictionary, region: AABB) -> Dictionary:
	var ia := _tris_in(a, region)
	var ib := _tris_in(b, region)
	if ia.is_empty() or ib.is_empty():
		return {}
	var ta: PackedVector3Array = a.tris
	var tb: PackedVector3Array = b.tris
	var boxes_a: Array[AABB] = _boxes(ta, ia)
	var boxes_b: Array[AABB] = _boxes(tb, ib)
	var hit_a := {}
	var hit_b := {}
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for m in ia.size():
		var i := ia[m]
		var box_a := boxes_a[m]
		for n in ib.size():
			if not box_a.intersects(boxes_b[n]):
				continue
			var j := ib[n]
			var touched := false
			for e in 3:
				var p: Variant = Geometry3D.segment_intersects_triangle(ta[i + e], ta[i + (e + 1) % 3], tb[j], tb[j + 1], tb[j + 2])
				if p != null:
					lo = lo.min(p)
					hi = hi.max(p)
					touched = true
				p = Geometry3D.segment_intersects_triangle(tb[j + e], tb[j + (e + 1) % 3], ta[i], ta[i + 1], ta[i + 2])
				if p != null:
					lo = lo.min(p)
					hi = hi.max(p)
					touched = true
			if touched:
				hit_a[i] = true
				hit_b[j] = true
	if hit_a.is_empty():
		return {}
	var span := hi - lo
	var depth := minf(span.x, minf(span.y, span.z))  # the crossing line's own width
	depth = maxf(depth, _behind(ta, ia, tb, hit_b.keys(), _facing(b)))
	depth = maxf(depth, _behind(tb, ib, ta, hit_a.keys(), _facing(a)))
	return {"depth": depth, "at": (lo + hi) / 2.0}


## How far the corners of triangles `idx` of `tris` lie behind the crossed faces `faces` of `other` (within
## each face's own extent). `facing`: +1 if `other`'s triangles wind so their cross product points out.
static func _behind(tris: PackedVector3Array, idx: PackedInt32Array, other: PackedVector3Array, faces: Array, facing: float) -> float:
	var worst := 0.0
	var step := maxi(1, faces.size() / 120)  # a sample of the crossed faces is enough
	for f in range(0, faces.size(), step):
		var j: int = faces[f]
		var n := (other[j + 1] - other[j]).cross(other[j + 2] - other[j])
		if n.length_squared() < 1e-12:
			continue
		n = n.normalized() * facing
		var face := AABB(other[j], Vector3.ZERO).expand(other[j + 1]).expand(other[j + 2]).grow(0.005)
		for i in idx:
			for e in 3:
				var v := tris[i + e]
				var dist := n.dot(v - other[j])
				if dist < -worst and face.has_point(v - n * dist):
					worst = -dist
	return worst


## +1 if the prop's triangles wind so that (b - a) x (c - a) points out of it, else -1 (by its middle).
static func _facing(p: Dictionary) -> float:
	if p.has("facing"):
		return p.facing
	var tris: PackedVector3Array = p.tris
	var mid: Vector3 = (p.box as AABB).get_center()
	var sum := 0.0
	for i in range(0, tris.size(), 3):
		var n := (tris[i + 1] - tris[i]).cross(tris[i + 2] - tris[i])
		sum += n.dot((tris[i] + tris[i + 1] + tris[i + 2]) / 3.0 - mid)
	p["facing"] = 1.0 if sum >= 0.0 else -1.0
	return p.facing


## The first corners' indices of the prop's triangles that reach into `region`.
static func _tris_in(p: Dictionary, region: AABB) -> PackedInt32Array:
	var tris: PackedVector3Array = p.tris
	var out := PackedInt32Array()
	for i in range(0, tris.size(), 3):
		if region.intersects(AABB(tris[i], Vector3.ZERO).expand(tris[i + 1]).expand(tris[i + 2]).grow(0.0005)):
			out.append(i)
	return out


static func _boxes(tris: PackedVector3Array, idx: PackedInt32Array) -> Array[AABB]:
	var out: Array[AABB] = []
	for i in idx:
		out.append(AABB(tris[i], Vector3.ZERO).expand(tris[i + 1]).expand(tris[i + 2]).grow(0.0005))
	return out


# --- (c) doors and stairs ------------------------------------------------------------------

static func _in_the_way(props: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d: Array in HSRooms.DOORS:
		var span := HSShell.door_span(d)
		var c := HSShell.door_centre(d)
		var half := float(span[1]) / 2.0 - DOOR_JAMB
		var y := Storey.y(int(d[0]))
		var size := Vector3(DOOR_DEPTH * 2.0, DOOR_HEIGHT - 0.05, half * 2.0) if span[2] else Vector3(half * 2.0, DOOR_HEIGHT - 0.05, DOOR_DEPTH * 2.0)
		var way := AABB(Vector3(c.x, y + 0.05 + size.y / 2.0, c.y) - size / 2.0, size)
		var label := "door %s-%s %s" % [d[1], d[2] if d[2] != "" else "outside", _where(way)]
		for p in props:
			if p.trim or _overlap(p.box, way) <= DEEP:
				continue
			var hit := _into_box(p, way)
			if not hit.is_empty() and float(hit.depth) > DEEP:
				out.append(_finding("door", p, label, "door", hit.depth, hit.at))
	var flights: Array = HSLinks.STAIRS.duplicate()
	for inc: Array in HSMineBreach.INCLINES:  # #863: the mine's inclines are walked like any flight
		flights.append({"id": inc[0], "low": inc[2], "high": inc[1], "w": inc[3]})
	for s: Dictionary in flights:
		var low: Vector3 = s.low
		var high: Vector3 = s.high
		var half := float(s.w) / 2.0 - STAIR_SIDE
		var along_x := absf(high.x - low.x) > absf(high.z - low.z)
		var foot := Rect2(Vector2(low.x, low.z), Vector2.ZERO).expand(Vector2(high.x, high.z))
		foot = foot.grow_individual(0.0 if along_x else half, half if along_x else 0.0, 0.0 if along_x else half, half if along_x else 0.0)
		var way := AABB(Vector3(foot.position.x, low.y, foot.position.y), Vector3(foot.size.x, high.y - low.y + STAIR_HEAD, foot.size.y))
		for p in props:
			if p.trim or _overlap(p.box, way) <= DEEP:
				continue
			var hit := _on_flight(p, way, low, high, along_x)
			if not hit.is_empty() and float(hit.depth) > DEEP:
				out.append(_finding("stair", p, "flight %s" % s.id, "stair", hit.depth, hit.at))
	return out


## How far prop `p` stands in the walking space over the flight low -> high (inside `way`): {depth, at} or {}.
static func _on_flight(p: Dictionary, way: AABB, low: Vector3, high: Vector3, along_x: bool) -> Dictionary:
	var tris: PackedVector3Array = p.tris
	var worst := 0.0
	var at := Vector3.ZERO
	for i in range(0, tris.size(), 3):
		if not way.intersects(AABB(tris[i], Vector3.ZERO).expand(tris[i + 1]).expand(tris[i + 2]).grow(0.0005)):
			continue
		var poly := _clip(tris[i], tris[i + 1], tris[i + 2], way)
		if poly.is_empty():
			continue
		var mid := Vector3.ZERO
		for q in poly:
			mid += q / float(poly.size())
		poly.append(mid)
		for n in poly.size() - 1:
			poly.append((poly[n] + mid) / 2.0)
		for q in poly:
			var t := (q.x - low.x) / (high.x - low.x) if along_x else (q.z - low.z) / (high.z - low.z)
			var ramp := lerpf(low.y, high.y, clampf(t, 0.0, 1.0))
			var inside := minf(q.y - (ramp + STAIR_FOOT), (ramp + STAIR_HEAD) - q.y)
			if inside > worst:
				worst = inside
				at = q
	return {} if worst <= 0.0 else {"depth": worst, "at": at}


# --- (d) floating --------------------------------------------------------------------------

static func _floating(props: Array[Dictionary], solids: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in props:
		if p.trim:
			continue
		var box: AABB = p.box
		var feel := box.grow(TOUCH)
		var held := false  # touches something other than under it: a wall, a ceiling, what it is mounted on
		var floor_y := -INF  # the shell's highest top under it
		var under := -INF  # the highest top of anything under it
		for s in solids:
			var sb: AABB = s.box
			if _over(box, sb):
				floor_y = maxf(floor_y, sb.end.y)
			elif feel.intersects(sb):
				held = true
		under = floor_y
		for q in props:
			if q == p:
				continue
			var qb: AABB = q.box
			if not q.trim and _over(box, qb):
				under = maxf(under, qb.end.y)
			elif feel.intersects(qb):
				held = true
		var gap := box.position.y - under
		if gap <= DEEP + 0.005:
			continue  # it rests on something
		if held and not (under == floor_y and gap <= HOVER and box.size.y > HOVER):
			continue  # hung on a wall, from a ceiling or on another thing (and not a floor piece hovering)
		out.append(_finding(FLOAT, p, "nothing under it for %.2f m" % gap if under > -INF else "nothing under it", FLOAT, gap if under > -INF else 99.0,
			Vector3(box.get_center().x, box.position.y, box.get_center().z)))
	return out


## Whether `top` has part of `under` beneath its base (their plans overlap and `under` starts below it).
static func _over(top: AABB, under: AABB) -> bool:
	return under.position.y < top.position.y - 0.001 and under.end.y <= top.position.y + TOUCH + 0.5 * top.size.y \
		and minf(top.end.x, under.end.x) - maxf(top.position.x, under.position.x) > 0.01 \
		and minf(top.end.z, under.end.z) - maxf(top.position.z, under.position.z) > 0.01


# --- helpers -------------------------------------------------------------------------------

static func _finding(type: String, p: Dictionary, other: String, other_kind: String, depth: float, at: Vector3) -> Dictionary:
	var b: AABB = p.box
	return {"type": type, "room": p.room, "k": p.k, "a": p.name, "a_kind": p.kind, "b": other, "b_kind": other_kind, "depth": depth, "at": at,
		"box": "x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f" % [b.position.x, b.end.x, b.position.y, b.end.y, b.position.z, b.end.z]}


## How deep two boxes overlap: the least of the three axes' overlaps (<= 0: apart).
static func _overlap(a: AABB, b: AABB) -> float:
	return minf(minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x), minf(minf(a.end.y, b.end.y) - maxf(a.position.y, b.position.y),
		minf(a.end.z, b.end.z) - maxf(a.position.z, b.position.z)))


static func _where(b: AABB) -> String:
	var c := b.get_center()
	return "(%.2f, %.2f, %.2f)" % [c.x, c.y, c.z]


## A node's name without its trailing number.
static func _base(n: StringName) -> String:
	return str(n).rstrip("0123456789")


static func _matches(s: String, globs: Array[String]) -> bool:
	for g in globs:
		if s.match(g):
			return true
	return false


static func _allowed(a: String, b: String) -> bool:
	for row: Array in ALLOWED:
		if (a.match(row[0]) and b.match(row[1])) or (b.match(row[0]) and a.match(row[1])):
			return true
	return false
