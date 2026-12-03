class_name GBColliderFold
extends RefCounted
## The Grand Bank's shell colliders without a node each (performance headroom
## before stage 4).
##
## The shell, the stairs, the links, the outdoors and the silhouette are each
## one StaticBody3D holding over a thousand box, cylinder and convex shapes
## between them, one CollisionShape3D node per shape. A CollisionShape3D is only
## a holder: it hands its shape and transform to its body as a "shape owner".
## fold() does that directly (CollisionObject3D.create_shape_owner) and frees the
## holders, so the physics server gets exactly the same shapes, transforms,
## bodies, layers and masks, and the scene tree loses ~1,100 nodes.
##
## It runs after the navmesh bake (GrandBankLevel._bake_navigation); a re-parse
## (bake_whole_ms) reads shape owners too, so it bakes the same mesh. Build-time
## code that reads CollisionShape3D children (Arch.wall_boxes, Level._ceiling_boxes)
## has run by then, and warns if it ever runs on a folded body (meta FOLDED).
## Doors, gates and every other body keep their nodes.

## The merged-collider bodies (direct children of the level's Nav) whose shapes
## are folded: GBShell's storeys ("Shell0", "ShellB1"), its stairs, GBLinks,
## GBOutdoors and GBSilhouette; stage 5's furniture (GBDressing).
const PREFIXES: Array[String] = ["Shell", "Silhouette", "Dressing"]  # i18n-ignore (node names)

## Meta on a folded body: its shapes have no CollisionShape3D nodes any more.
const FOLDED := "shapes_folded"

## How many holders the last fold freed (tests, the perf notes).
static var last_folded := 0


## Is `body` one of the merged-collider bodies (see PREFIXES)? Pure.
static func foldable(body: Node) -> bool:
	if not body is StaticBody3D or body.get_script() != null or body.has_meta("interact_id"):
		return false
	for p in PREFIXES:
		if String(body.name).begins_with(p):  # i18n-ignore (node names)
			return true
	return false


## Moves every plain CollisionShape3D child of `body` into a shape owner of its
## own on `body` (same shape, transform and disabled flag) and frees it.
## Returns how many it moved.
static func fold_body(body: StaticBody3D) -> int:
	var n := 0
	for c in body.get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.get_script() != null or cs.get_child_count() > 0 or cs.shape == null:
			continue
		var owner := body.create_shape_owner(body)
		body.shape_owner_add_shape(owner, cs.shape)
		body.shape_owner_set_transform(owner, cs.transform)
		body.shape_owner_set_disabled(owner, cs.disabled)
		body.remove_child(cs)  # removes the holder's own owner from the body
		cs.free()
		n += 1
	if n > 0:
		body.set_meta(FOLDED, true)  # build-time readers of holder nodes warn (Arch.wall_boxes)
	return n


## Folds every merged-collider body under `nav`.
static func fold(nav: Node) -> int:
	var n := 0
	for c in nav.get_children():
		if foldable(c):
			n += fold_body(c as StaticBody3D)
	last_folded = n
	return n
