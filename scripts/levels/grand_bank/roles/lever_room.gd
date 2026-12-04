class_name GBLeverRoom
extends RefCounted
## Shared helpers for the Grand Bank's LURE and POWER rooms (vault routes,
## spec section 3b; plan room-roles-levers): every room's lever script under
## roles/ uses these, so each room stays a few lines of numbers and effect.
##
## - gather(): an errand for several people to one room, each to his own spot
##   a step apart (a crowd at one point never "arrives", GBErrands.ARRIVE).
## - banners(): the public HUD line of every lever that is running (spec
##   section 8: the crew always knows a lever was pulled). Computed on every
##   peer from the synced `active_until`, translated where shown.
## - guard(): a guard by name.

## How far apart the people an errand gathers stand (m).
const SPREAD := 1.4


## Host: send each of `names` (guards or staff) to his own spot around
## unmirrored `center` for `seconds`. Returns how many went.
static func gather(lvl: GrandBankLevel, names: Array[String], center: Vector3, seconds: float, why: String) -> int:
	if lvl == null or lvl.errands == null:
		return 0
	var sent := 0
	for i in names.size():
		var one: Array[String] = [names[i]]
		lvl.errands.send(one, snap(lvl, lvl._m(center + offset(i))), seconds, why)
		var who := person(lvl, names[i])
		if who != null and lvl.errands.on_errand(who):
			sent += 1
			if who is Civilian:
				var c := who as Civilian
				c._pause = 0.0  # the bell rang: go now, not after this stop's dawdle
				c._curious_point = null
				c.set_sleeping(false)  # far from the crew: awake for the walk (Civilian.can_sleep)
				if c.chat_left > 0.0:
					c.end_chat()
	return sent


## Host: the errands for `why` whose people never got there (a spot behind
## furniture, a blocked door) end with the lever's window, so nobody waits
## for an errand for ever.
static func release(lvl: GrandBankLevel, why: String) -> void:
	if lvl == null or lvl.errands == null:
		return
	for who in lvl.errands._jobs.keys():
		var job: Dictionary = lvl.errands._jobs[who]
		if job.why == why and not job.arrived:
			lvl.errands.end(who)


## `p` (level space) on the navmesh, if it's within a step of it.
static func snap(lvl: Level, p: Vector3) -> Vector3:
	if not lvl.is_inside_tree():
		return p
	var map := lvl.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return p
	var q := NavigationServer3D.map_get_closest_point(map, p)
	return q if q.distance_to(p) <= 1.5 else p


## The i-th person's spot around a gathering's centre (unmirrored offset). Pure.
static func offset(i: int) -> Vector3:
	if i == 0:
		return Vector3.ZERO
	var a := TAU * float(i - 1) / 6.0
	return Vector3(cos(a), 0.0, sin(a)) * SPREAD * (1.0 + float((i - 1) / 6))


## A guard or member of staff by name, or null.
static func person(lvl: Level, n: String) -> Node3D:
	for p in lvl.guards + lvl.civilians:
		if is_instance_valid(p) and str(p.name) == n:
			return p
	return null


## Every peer: "<banner> (N s)" for every lever running now, translated.
static func banners(lvl: Level) -> PackedStringArray:
	var out := PackedStringArray()
	if lvl == null or not lvl.is_inside_tree() or lvl.heist == null or not lvl.heist.is_active():
		return out
	for l in lvl.get_tree().get_nodes_in_group("gb_levers"):
		if not l is GBLever or not lvl.is_ancestor_of(l):
			continue
		var text = l.get("banner_text")
		if text is String and text != "" and (l as GBLever).active():
			out.append("%s (%s)" % [I18n.t(text), I18n.t("%d s") % ceili((l as GBLever).seconds_left())])
	return out
