class_name Unlocks
extends RefCounted
## The cosmetic unlock catalogue (#78) and its rules. Pure data and functions.
## Prices and ranks: docs/superpowers/specs/2026-11-29-progression-economy-design.md
##
## Every look here is programmer art (a shape, a colour, a shine). The M7
## character and prop work (#68, #69) replaces the meshes behind the same ids, so
## saves and the shop don't change. Nothing here affects gameplay.

const KINDS: Array[String] = ["mask", "outfit", "van", "tool_skin", "perk"]
const KIND_NAMES := {"mask": "Masks", "outfit": "Outfits", "van": "Van paint", "tool_skin": "Tool skins", "perk": "Perks"}

## id -> {kind, name, rank, price, look}
##   mask look: {model (a generated mask, #282), shape: box|sphere|prism|capsule (the
##     fallback), color, metal, glow}
##   outfit look: {color}; van look: {color}; tool_skin look: {tool, color, metal}
const CATALOGUE := {
	"mask_plain": {"kind": "mask", "name": "Plain", "rank": 1, "price": 0, "look": {"model": "mask_plain", "shape": "box", "color": Color(0.1, 0.1, 0.1)}},
	"mask_clown": {"kind": "mask", "name": "Clown", "rank": 2, "price": 2000, "look": {"model": "mask_clown", "shape": "sphere", "color": Color(0.95, 0.95, 0.95), "nose": Color(0.9, 0.1, 0.1)}},
	"mask_skull": {"kind": "mask", "name": "Skull", "rank": 5, "price": 6000, "look": {"model": "mask_skull", "shape": "box", "color": Color(0.92, 0.9, 0.82), "eyes": true}},
	"mask_fox": {"kind": "mask", "name": "Fox", "rank": 8, "price": 10000, "look": {"model": "mask_fox", "shape": "prism", "color": Color(0.95, 0.45, 0.1)}},
	"mask_gold": {"kind": "mask", "name": "Gold", "rank": 14, "price": 20000, "look": {"model": "mask_gold", "shape": "box", "color": Color(1.0, 0.78, 0.25), "metal": 0.9}},
	"mask_mirror": {"kind": "mask", "name": "Mirror", "rank": 20, "price": 32000, "look": {"model": "mask_mirror", "shape": "sphere", "color": Color(0.85, 0.88, 0.95), "metal": 1.0}},
	"mask_neon": {"kind": "mask", "name": "Neon", "rank": 28, "price": 45000, "look": {"model": "mask_neon", "shape": "box", "color": Color(0.1, 0.95, 0.9), "glow": 2.0}},
	"mask_graduate": {"kind": "mask", "name": "Graduate", "rank": 1, "price": 0, "reward": "tutorial",
		"look": {"model": "mask_graduate", "shape": "box", "color": Color(0.95, 0.95, 0.95), "crown": true}},
	"mask_crown": {"kind": "mask", "name": "Crown", "rank": 40, "price": 75000, "look": {"model": "mask_crown", "shape": "box", "color": Color(1.0, 0.8, 0.2), "metal": 0.9, "crown": true}},
	"mask_copper_owl": {"kind": "mask", "name": "Copper Owl", "rank": 1, "price": 0,
		"look": {"design": "copper_owl", "shape": "sphere", "color": Color("#ab5b39")}},
	"mask_night_courier": {"kind": "mask", "name": "Night Courier", "rank": 1, "price": 0,
		"look": {"design": "night_courier", "shape": "sphere", "color": Color("#22544e")}},
	"mask_tin_grin": {"kind": "mask", "name": "Tin Grin", "rank": 1, "price": 0,
		"look": {"design": "tin_grin", "shape": "box", "color": Color("#677487")}},
	"mask_domino_jester": {"kind": "mask", "name": "Domino Jester", "rank": 1, "price": 0,
		"look": {"design": "domino_jester", "shape": "sphere", "color": Color("#552443")}},
	"outfit_charcoal": {"kind": "outfit", "name": "Charcoal", "rank": 1, "price": 0, "look": {"color": Color(0.18, 0.18, 0.2)}},
	"outfit_navy": {"kind": "outfit", "name": "Navy", "rank": 1, "price": 0, "look": {"color": Color(0.12, 0.16, 0.32)}},
	"outfit_olive": {"kind": "outfit", "name": "Olive", "rank": 3, "price": 1500, "look": {"color": Color(0.3, 0.34, 0.18)}},
	"outfit_maroon": {"kind": "outfit", "name": "Maroon", "rank": 6, "price": 4000, "look": {"color": Color(0.38, 0.1, 0.14)}},
	"outfit_white": {"kind": "outfit", "name": "White", "rank": 10, "price": 8000, "look": {"color": Color(0.88, 0.88, 0.86)}},
	"outfit_camo": {"kind": "outfit", "name": "Camo", "rank": 16, "price": 15000, "look": {"color": Color(0.36, 0.4, 0.26), "metal": 0.0}},
	"outfit_gold_trim": {"kind": "outfit", "name": "Gold trim", "rank": 24, "price": 30000, "look": {"color": Color(0.1, 0.1, 0.12), "trim": Color(1.0, 0.8, 0.25)}},
	"outfit_holo": {"kind": "outfit", "name": "Holo", "rank": 35, "price": 60000, "look": {"color": Color(0.6, 0.5, 0.95), "metal": 0.8, "glow": 0.4}},
	# The starter paint: the Pigeon Parcel jade (#395; the id is older than the van).
	"van_white": {"kind": "van", "name": "Pigeon jade", "rank": 1, "price": 0, "look": {"color": Color(0.13725, 0.32549, 0.27843)}},
	"van_black": {"kind": "van", "name": "Black", "rank": 4, "price": 5000, "look": {"color": Color(0.08, 0.08, 0.1)}},
	"van_flower": {"kind": "van", "name": "Flower power", "rank": 12, "price": 15000, "look": {"color": Color(0.95, 0.55, 0.8)}},
	"van_armoured": {"kind": "van", "name": "Armoured grey", "rank": 30, "price": 40000, "look": {"color": Color(0.38, 0.4, 0.42)}},
	"skin_gold_drill": {"kind": "tool_skin", "name": "Gold drill", "rank": 18, "price": 25000, "look": {"tool": "drill", "color": Color(1.0, 0.78, 0.25), "metal": 0.9}},
	"skin_rainbow_laptop": {"kind": "tool_skin", "name": "Rainbow laptop", "rank": 22, "price": 20000, "look": {"tool": "laptop", "color": Color(0.9, 0.3, 0.9)}},
	"skin_chrome_lockpicks": {"kind": "tool_skin", "name": "Chrome lockpicks", "rank": 9, "price": 8000, "look": {"tool": "lockpicks", "color": Color(0.9, 0.92, 0.95), "metal": 1.0}},
	"skin_camo_jammer": {"kind": "tool_skin", "name": "Camo jammer", "rank": 26, "price": 22000, "look": {"tool": "jammer", "color": Color(0.36, 0.4, 0.26)}},
	# Gear perks (#231): one equipped; they change how you play (Perks has the numbers).
	"perk_soft_soles": {"kind": "perk", "name": "Soft soles", "rank": 3, "price": 3000,
		"text": "Your walk is heard 1.5 m away instead of 3 m", "look": {"color": Color(0.35, 0.6, 0.85)}},
	"perk_cool_head": {"kind": "perk", "name": "Cool head", "rank": 5, "price": 5000,
		"text": "Civilians take 25% longer to notice you", "look": {"color": Color(0.4, 0.8, 0.7)}},
	"perk_smooth_talker": {"kind": "perk", "name": "Smooth talker", "rank": 7, "price": 7000,
		"text": "Casing: staff-only rooms draw half the usual suspicion", "look": {"color": Color(0.85, 0.7, 0.35)}},
	"perk_quick_hands": {"kind": "perk", "name": "Quick hands", "rank": 11, "price": 12000,
		"text": "Pick up loot 30% faster", "look": {"color": Color(0.85, 0.45, 0.35)}},
	"perk_pack_mule": {"kind": "perk", "name": "Pack mule", "rank": 15, "price": 16000,
		"text": "Faster with heavy loot (3.7 m/s instead of 3.4)", "look": {"color": Color(0.55, 0.5, 0.4)}},
}


static func get_def(id: String) -> Dictionary:
	return CATALOGUE.get(id, {})


## Ids of one kind, cheapest first.
static func ids_of(kind: String) -> Array[String]:
	var ids: Array[String] = []
	for id: String in CATALOGUE:
		if CATALOGUE[id].kind == kind:
			ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool: return CATALOGUE[a].rank < CATALOGUE[b].rank)
	return ids


## Why `profile` can't buy `id`, or "" if it can. Pure.
static func can_buy(profile: Dictionary, id: String) -> String:
	var d := get_def(id)
	if d.is_empty():
		return I18n.t("Unknown item")
	if id in profile.get("owned", []):
		return I18n.t("Owned")
	if d.has("reward"):
		return I18n.t("Earned in the training heist")
	var rank := Progression.rank_for(int(profile.get("xp", 0)))
	if rank < int(d.rank):
		return I18n.t("Reach rank %d") % d.rank
	if int(profile.get("cash", 0)) < int(d.price):
		return I18n.t("Need $%s") % _money(int(d.price) - int(profile.get("cash", 0)))
	return ""


## The equip slot for a kind (tool skins: a list of equipped ids).
static func slot_for(kind: String) -> String:
	return "tool_skins" if kind == "tool_skin" else kind


## The skin look the local player wears for `tool_id`, or {}.
static func tool_skin_look(equipped_skins: Array, tool_id: String) -> Dictionary:
	for id in equipped_skins:
		var d := get_def(id)
		if not d.is_empty() and d.look.get("tool", "") == tool_id:
			return d.look
	return {}


static func _money(v: int) -> String:
	var s := str(v)
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out
