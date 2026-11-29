class_name Perks
extends RefCounted
## Gear perks (#231): one per player, chosen in the locker before the heist,
## bought like cosmetics (Unlocks.CATALOGUE, kind "perk"). Each one changes how
## you play a little, rather than adding raw power, and works the same for
## everyone: the saboteur gets no hidden advantage, and since perks are public
## (synced in player.public_profile) nothing about them gives anyone away.
##
## Pure data and functions; the systems they touch ask perk_of(player).

## Footsteps: a walk with soft soles is heard this far (Footsteps.WALK_RADIUS is 3).
const SOFT_SOLES_WALK := 1.5
## Casing: a staff-only room draws this much of the usual suspicion.
const SMOOTH_TALKER := 0.5
## Picking up loot takes this much of the usual time.
const QUICK_HANDS := 0.7
## Carrying heavy loot: this speed instead of player.gd CARRY_SPEED (3.4).
const PACK_MULE_SPEED := 3.7
## Civilians take this much longer to fill their "!" meter on you.
const COOL_HEAD := 1.25

const IDS: Array[String] = ["perk_soft_soles", "perk_smooth_talker", "perk_quick_hands", "perk_pack_mule", "perk_cool_head"]


## The perk `p` (a player node) has equipped, or "". Only known perks count
## (the host can't check ownership, but a made-up id does nothing).
static func perk_of(p: Node) -> String:
	if p == null or not is_instance_valid(p):
		return ""
	var pub = p.get("public_profile")
	var id: String = str(pub.get("perk", "")) if pub is Dictionary else ""
	return id if id in IDS else ""


static func has(p: Node, id: String) -> bool:
	return perk_of(p) == id


## Pure: footstep radius for a gait (Footsteps.GAIT_*), with or without soft soles.
static func walk_radius(base: float, soft_soles: bool) -> float:
	return minf(base, SOFT_SOLES_WALK) if soft_soles else base
