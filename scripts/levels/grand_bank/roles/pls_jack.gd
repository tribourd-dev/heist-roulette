class_name GBPlsJack
extends RefCounted
## PLS, the pallet store (vault routes, #506; spec section 3c): the pallet
## jack. A tool found on site (GBSiteTool, tool id BullionCart.JACK_ID): it
## costs your one hand like any tool, goes back where it lay on Play again, and
## with it in hand you can wheel the bullion cart. Loaded, the cart is heavy
## for one pusher (BullionCart.pace): the jack keeps a lone pusher at
## BullionCart.JACK_SHARE of the pair's pace, but it clatters (a 6 m noise every
## 2 s while the cart rolls). Two pairs of hands are still faster and quiet:
## the jack is the answer for a crew that can't spare a second player.

const NODE_NAME := "PalletJack"
## What players call it (the tag over it, the HUD, the route board).
const NAME_TEXT := "Pallet jack"


static func build(lvl: GrandBankLevel) -> void:
	var at: Vector3 = GBRoomRoles.ROWS.PLS.spot
	GBSiteTool.place(lvl, BullionCart.JACK_ID, NODE_NAME, at, 0.0, GBSiteTool.PICKUP_TIME, Jack.new())


## --dev-vault-route-run (the PLS step): take the jack.
static func drive(run, _step: Dictionary) -> void:
	if await GBSiteTool.take_for_run(run, NODE_NAME) == null:
		run.teleport(GBRoomRoles.spot(run._lvl(), "PLS"))
		await run._frames(2)


## The jack: a site tool drawn as forks and a handle (placeholder, docs/ASSET_MANIFEST.md).
class Jack extends GBSiteTool:
	func display_name() -> String:
		return tr(NAME_TEXT)

	func _build_visual() -> void:
		_mat = StandardMaterial3D.new()
		_base_color = Color(0.9, 0.62, 0.1)  # warehouse yellow
		_mat.albedo_color = _base_color
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.1, 0.1, 0.1)
		for x in [-0.12, 0.12]:
			_box(Vector3(x, 0.05, -0.25), Vector3(0.1, 0.06, 0.7), _mat)  # the forks
		_box(Vector3(0, 0.15, 0.12), Vector3(0.3, 0.22, 0.14), _mat)  # the pump
		_box(Vector3(0, 0.05, 0.12), Vector3(0.12, 0.1, 0.1), dark)  # the wheel
		_box(Vector3(0, 0.45, 0.2), Vector3(0.04, 0.5, 0.04), dark)  # the handle
		_box(Vector3(0, 0.7, 0.2), Vector3(0.2, 0.04, 0.04), dark)
		var tag := Label3D.new()
		tag.text = tr(NAME_TEXT)
		tag.font_size = 32
		tag.outline_size = 8
		tag.visibility_range_end = 4.0
		tag.visible = false  # shown while aimed at (ToolItem._update_tag)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position.y = 0.9
		add_child(tag)
		_tag = tag

	func _box(at: Vector3, size: Vector3, mat: Material) -> void:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		bm.material = mat
		mi.mesh = bm
		mi.position = at
		add_child(mi)
