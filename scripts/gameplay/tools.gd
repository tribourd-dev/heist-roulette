class_name Tools
extends RefCounted
## The van's tools (M4). Pure data: each tool opens one kind of obstacle; a
## level decides which are needed (see docs/superpowers/specs/2026-11-28-van-tools-design.md).

const DEFS := {
	"drill": {"name": "Thermal drill", "color": Color(0.9, 0.45, 0.15)},
	"laptop": {"name": "Laptop", "color": Color(0.25, 0.55, 0.95)},
	"lockpicks": {"name": "Lockpicks", "color": Color(0.75, 0.75, 0.8)},
	"bolt_cutters": {"name": "Bolt cutters", "color": Color(0.85, 0.2, 0.2)},
	"glass_cutter": {"name": "Glass cutter", "color": Color(0.45, 0.9, 0.95)},
	"jammer": {"name": "Signal jammer", "color": Color(0.6, 0.35, 0.85)},
	# M9 (content complete spec):
	"keycard_cloner": {"name": "Keycard cloner", "color": Color(0.2, 0.85, 0.45)},
	"spreader": {"name": "Hydraulic spreader", "color": Color(0.95, 0.8, 0.15)},
	"emp": {"name": "EMP", "color": Color(0.35, 0.7, 1.0)},
	"smoke": {"name": "Smoke grenade", "color": Color(0.6, 0.6, 0.6)},
	# Weapons (weapons spec): used with F. Nobody gets hurt.
	"pistol": {"name": "Pistol", "color": Color(0.2, 0.2, 0.22)},
	"taser": {"name": "Taser", "color": Color(1.0, 0.85, 0.1)},
	# Big maps (#259, Desert Chemical Supply): burns through a roll-up door's padlock.
	# A game tool: no recipe, no chemistry.
	"thermal_charge": {"name": "Thermal charge", "color": Color(1.0, 0.4, 0.1)},
}

## One use each: thrown with Q, they go off where they land (then they're
## spent until Play again).
const CONSUMABLES: Array[String] = ["emp", "smoke"]


static func name_of(id: String) -> String:
	return I18n.t(DEFS.get(id, {}).get("name", id))


static func color_of(id: String) -> Color:
	return DEFS.get(id, {}).get("color", Color.WHITE)
