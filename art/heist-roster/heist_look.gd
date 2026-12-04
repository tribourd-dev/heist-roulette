extends RefCounted
## Applies the heist's replicated masked flag to a modular crew rig.

const Preview := preload("roster_preview.gd")
const STATE_KEY := &"heist_roster_look"


static func sync(kit: ToonKit, appearance: Dictionary, crew: Color, catalog: Dictionary, body_state: Dictionary) -> bool:
	var style: String = appearance.get("options", {}).get("mask", "")
	var styles: Dictionary = catalog.option_parts.mask
	if style.is_empty() or not styles.has(style):
		var defaults: Dictionary = catalog.get("default_mask_styles", catalog.mask_styles)
		style = defaults.get(appearance.get("id", ""), defaults.get("blinker", ""))
	var mask := kit.mesh("mask__" + style)
	var masked: bool = body_state.get("masked", false) and mask != null
	var state := [appearance, crew, style, masked]
	if kit.get_meta(STATE_KEY, []) == state:
		return masked
	kit.set_meta(STATE_KEY, state.duplicate(true))
	Preview.apply(kit, appearance, crew, catalog, masked)
	if masked:
		var head: String = kit.resolved.appearance.options.head
		kit.mesh("head__" + head).hide()
		mask.show()
		if style in catalog.get("goofy_shells", []):
			_show_goofy_parts(kit, appearance, catalog)
	return masked


static func _show_goofy_parts(kit: ToonKit, appearance: Dictionary, catalog: Dictionary) -> void:
	var parts: Dictionary = appearance.get("mask_parts", {})
	for slot: String in catalog.mask_parts:
		var choice: String = parts.get(slot, "none")
		if choice == "none" or choice not in catalog.mask_parts[slot]:
			continue
		var mesh := kit.mesh("mask_%s__%s" % [slot, choice])
		if mesh != null:
			mesh.show()
	var colors: Dictionary = appearance.get("mask_colors", {})
	for role: String in catalog.mask_colors:
		var fallback: String = catalog.mask_colors[role]
		var value: String = str(colors.get(role, fallback))
		var material: StandardMaterial3D = kit._mats.get("goofy_" + role)
		if material != null:
			material.albedo_color = Color.html(value if Color.html_is_valid(value) else fallback)
