class_name HSYardArt
extends RefCounted
## High Street's street and yard props at the art bar: the yard's and the
## alley's fence (#806), the yard's roll-up gate (#805), the fire escape (#809),
## the flagpole (#798), the news van (#801), the courier van (#807) and the
## cash cart (#808).
##
## They were greybox: HSOutdoors' fence slabs and gate box, Level._add_stairs'
## bare ramp up the east wall, a plain pole, and three boxes for the vans and
## the cart. The pieces are tools/blender/build_hs_street_props.py's
## (hs_street_props.glb, read by HSArtProps on the props' painted sheet: one
## material). Visual only: every collider, the navmesh, every id and every
## behaviour is as its own builder left it.
## - build() lays the fence in 2 m bays over HSOutdoors.FENCES, the fire escape
##   over HSLinks' FireEscape flight and the flagpole on the pavement, merged
##   into one mesh each (the yard, the escape, the street), no shadow: the
##   fence's slabs and the flight's ramp stay as shadow casters only, so the
##   yard's shadows are the ones it had.
## - the gate, the vans and the cart are single bodies that hide or are built
##   by a night: their own builders swap the box's mesh (HSArtProps.dress) with
##   the names below.
## Without the file (a checkout without LFS) everything stays as it was.

const FENCE := "yard_fence"
const POST := "yard_fence_post"
const GATE := "yard_gate"
const ESCAPE := "fire_escape"
const FLAGPOLE := "flagpole"
const NEWS_VAN := "news_van"
const COURIER_VAN := "courier_van"
const CART := "cash_cart"
## A fence bay's length (m): every run of HSOutdoors.FENCES is a whole number of them.
const BAY := 2.0
## The flight the kit's fire escape is modelled to (run and rise, m) and its id in HSLinks.STAIRS.
const ESCAPE_ID := "FireEscape"
const ESCAPE_RUN := 14.0
const ESCAPE_RISE := 7.4

## The last build's counts (tests, the level's log).
static var last_counts := {}
## Tests: leave the greybox as its builders made it.
static var greybox_only := false


## Whether `kind` is drawn from the kit.
static func has(kind: String) -> bool:
	return not greybox_only and HSArtProps.has(kind)


## Lays the fence, the fire escape and the flagpole. Call after the level's own builders (and after
## HSRailings: it emits what HSArtProps has gathered). Returns the counts.
static func build(lvl: Level) -> Dictionary:
	var counts := {"bays": 0, "posts": 0, "escape": 0, "flagpole": 0, "meshes": 0, "triangles": 0}
	last_counts = counts
	if greybox_only:
		return counts
	var k := Storey.of(0.0)
	if has(FENCE) and has(POST):
		for f: Array in HSOutdoors.FENCES:
			var a := lvl._m(Vector3(f[0].x, 0.0, f[0].y))
			var b := lvl._m(Vector3(f[1].x, 0.0, f[1].y))
			var along := (b - a).normalized()
			var turn := Basis(along, Vector3.UP, along.cross(Vector3.UP))
			for i in bays(f[0], f[1]):
				HSArtProps.place("%d:yard" % k, FENCE, Transform3D(turn, a + along * (BAY * (float(i) + 0.5))), false)
				counts.bays += 1
			HSArtProps.place("%d:yard" % k, POST, Transform3D(turn, b), false)
			counts.posts += 1
		for c in lvl._nav.get_children():
			if c is StaticBody3D and str(c.name).begins_with("Fence"):  # i18n-ignore (a node name)
				_shadow_only(c)
	var s := escape_row()
	var ramp := lvl._nav.get_node_or_null(ESCAPE_ID) as StaticBody3D
	if has(ESCAPE) and ramp != null and fits_escape(s):
		# the kit's flight climbs toward +z with the wall at -x, as the row does; a mirror flips x only
		HSArtProps.place("%d:escape" % k, ESCAPE, Transform3D(Basis.IDENTITY, lvl._m(s.low)), lvl.mirrored)
		_shadow_only(ramp)
		counts.escape = 1
	if has(FLAGPOLE):
		HSArtProps.place("%d:street" % k, FLAGPOLE, Transform3D(Basis.IDENTITY, lvl._m(Vector3(HSStreet.FLAG_X, 0.0, HSStreet.FLAG_Z))), false)
		counts.flagpole = 1
	for mi in HSArtProps.emit(lvl):
		mi.name = "YardArt"  # i18n-ignore (a node name)
		mi.set_meta("no_batch", true)  # taller than a storey's batch
		counts.meshes += 1
		counts.triangles += (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return counts


## The whole bays in a fence run from `a` to `b` (x/z). Pure.
static func bays(a: Vector2, b: Vector2) -> int:
	return roundi(a.distance_to(b) / BAY)


## HSLinks' fire escape row ({} if it is gone).
static func escape_row() -> Dictionary:
	for s: Dictionary in HSLinks.STAIRS:
		if String(s.id) == ESCAPE_ID:
			return s
	return {}


## Whether flight `s` is the one the kit's fire escape is modelled to: straight up +z, its run and rise.
static func fits_escape(s: Dictionary) -> bool:
	if s.is_empty():
		return false
	var d: Vector3 = s.high - s.low
	return is_zero_approx(d.x) and is_equal_approx(d.z, ESCAPE_RUN) and is_equal_approx(d.y, ESCAPE_RISE)


## A body's box mesh casts its shadow and is not drawn; its collider is not touched.
static func _shadow_only(body: Node) -> void:
	for c in body.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
