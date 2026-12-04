class_name CrewPhoto
extends RefCounted
## The crew photo (#424): at the end of a heist the crew poses for a photo on
## the results screen, posed by how the run went. Smug and cash-rich after a
## clean run, singed and dizzy after a loud one, cuffed, tied up or lined up
## against a height chart after a disaster; whoever got the Founder's Statue
## into the van holds it, and the saboteur is caught on the phone.
##
## The host decides everything here (build_for, from the heist and the blooper
## reel's facts) and the photo travels inside the reveal Roles broadcasts, so
## every peer shows the same picture. Peers only draw it (crew_photo_view.gd).
## Spectators aren't in it: only the heist's players (they have a body).
##
## The rules are pure (pose_for, caption_for, build), so tests run them on
## plain dictionaries.

## The mood of the photo, which sets the backdrop and everyone's default pose.
const CLEAN := "clean"  # got away, no alarm
const LOUD := "loud"  # got away, but the alarm rang
const BUSTED := "busted"  # the heist failed

const HeistScript := preload("res://scripts/gameplay/heist.gd")

## Default poses for players who got away, by mood, handed out in id order so
## a crew of four don't all stand alike. Every one is a ToonBody pose.
const ESCAPED_POSES := {
	CLEAN: ["arms_folded", "hands_up", "lean", "arms_folded"],
	LOUD: ["stagger", "lean", "shocked", "stagger"],
	BUSTED: ["no", "arms_folded", "no", "lean"],
}
## Props a pose can carry (crew_photo_view.gd builds them).
const PROPS: Array[String] = ["cash", "bag", "statue", "cuffs", "rope", "phone", "placard", "soot"]


## Host, at heist end (Roles calls it after the reel): the photo for the
## reveal, or {} where there is none (the tutorial's practice warehouse).
## `reveal` gives the saboteur and the winner; `reel` is the BlooperReel node
## (its facts say who carried what), or null.
static func build_for(level: Node, outcome: Dictionary, reveal: Dictionary, reel: Node) -> Dictionary:
	if level == null or str(level.get("level_id")) == "training":
		return {}
	var restraints := level.get_tree().get_first_node_in_group("restraints") if level.is_inside_tree() else null
	var players: Array = []
	for p in level.get_players():
		var id: int = p.name.to_int()
		var prof: Dictionary = p.get("public_profile") if p.get("public_profile") is Dictionary else {}
		players.append({
			"id": id, "name": str(p.call("display_name")) if p.has_method("display_name") else str(id),
			"escaped": id in Array(outcome.get("escaped_ids", level.get("escaped_ids"))),
			"cuffed": level.has_method("is_cuffed") and level.is_cuffed(id),
			"tied": restraints != null and restraints.has_method("is_tied") and restraints.is_tied(id),
			"outfit": str(prof.get("outfit", "")), "mask": str(prof.get("mask", "")),
			"look": prof.get("toon_look") if prof.get("toon_look") is Dictionary else {},  # their saved face (#423)
		})
	var facts: Dictionary = reel.facts() if reel != null and reel.has_method("facts") else {}
	var winner := str(reveal.get("winner", "none"))
	var state := int(outcome.get("state", -1))
	var escaped_ok := state == HeistScript.State.ESCAPED if state >= 0 else not Array(outcome.get("escaped_ids", [])).is_empty()
	var success := escaped_ok and bool(outcome.get("haul_ok", true)) and winner != "saboteur"
	return build(facts, {
		"players": players, "success": success, "alarm": bool(level.get("alarm_rang")),
		"assault": level.has_method("is_assault") and level.is_assault(),
		"saboteur": int(reveal.get("saboteur", -1)), "left": _loot_left(level),
	})


static func _loot_left(level: Node) -> int:
	if not level.has_method("get_bags"):
		return 0
	var left := 0
	for b in level.get_bags():
		if is_instance_valid(b) and not b.secured and b.get("kind") != "statue":
			left += int(b.value)
	return left


# --- Pure (unit-tested) ------------------------------------------------------------

## The photo. ctx: players [{id, name, escaped, cuffed, tied, outfit, mask}],
## success, alarm, assault, saboteur (-1 = none), left ($
## not secured). f: the blooper reel's facts ({} is fine).
## -> {mood, caption (packed), crew: [{id, name, pose, props, singed, outfit, mask}]}
static func build(f: Dictionary, ctx: Dictionary) -> Dictionary:
	var mood := mood_for(bool(ctx.get("success", false)), bool(ctx.get("alarm", false)) or bool(ctx.get("assault", false)))
	var players: Array = ctx.get("players", []).duplicate()
	players.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.id) < int(b.id))
	var statue_by := int(f.get("statue", {}).get("by", 0))
	var mule := _top_carrier(f, players)
	var crew: Array = []
	var nth := 0  # escaped players posed so far, for variety
	for p: Dictionary in players:
		var id := int(p.id)
		var n: Dictionary = f.get("n", {}).get(id, {})
		var info := {
			"escaped": bool(p.get("escaped", false)), "cuffed": bool(p.get("cuffed", false)),
			"tied": bool(p.get("tied", false)), "saboteur": id == int(ctx.get("saboteur", -1)),
			"statue": id == statue_by and statue_by != 0, "mule": id == mule and mule != 0,
			"nabbed": int(n.get("nabbed", 0)) + int(n.get("caught", 0)), "bonked": int(n.get("bonked", 0)),
			"nth": nth, "van_left": _anyone_escaped(players),
		}
		var pick := pose_for(info, mood)
		if info.escaped:
			nth += 1
		crew.append({"id": id, "name": BlooperReel.short_name(str(p.get("name", ""))), "pose": pick.pose,
			"props": pick.props, "singed": pick.singed, "outfit": str(p.get("outfit", "")), "mask": str(p.get("mask", "")),
			"look": p.get("look", {}) if p.get("look") is Dictionary else {}})
	return {"mood": mood, "caption": caption_for(mood, crew, statue_by != 0, int(ctx.get("left", 0))), "crew": crew}


## The Lineup's mugshot line-up (#376 + #424): the vote's suspects
## ([{id, name, outfit?, mask?}]) against the height chart, each holding a
## placard with their name, in id order like the photo. No saboteur on the
## phone, no cuffs: nothing that gives the vote away. -> {mood, crew}
static func lineup_photo(suspects: Array) -> Dictionary:
	var sorted: Array = suspects.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.id) < int(b.id))
	var poses: Array = ESCAPED_POSES[BUSTED]
	var crew: Array = []
	for i in sorted.size():
		var p: Dictionary = sorted[i]
		crew.append({"id": int(p.id), "name": BlooperReel.short_name(str(p.get("name", ""))), "pose": poses[i % poses.size()],
			"props": ["placard"], "singed": false, "outfit": str(p.get("outfit", "")), "mask": str(p.get("mask", "")),
			"look": p.get("look", {}) if p.get("look") is Dictionary else {}})
	return {"mood": BUSTED, "crew": crew}


static func mood_for(success: bool, loud: bool) -> String:
	if not success:
		return BUSTED
	return LOUD if loud else CLEAN


## One player's pose: {pose, props, singed}. info: escaped, cuffed, tied,
## saboteur, statue (secured it), mule (carried the most), nabbed (times grabbed
## or cuffed), bonked (by a teammate), nth (their place among the escaped),
## van_left (anyone got away).
static func pose_for(info: Dictionary, mood: String) -> Dictionary:
	var singed := mood == LOUD or int(info.get("nabbed", 0)) > 0
	var placard := mood == BUSTED
	if info.get("tied", false):
		return _pick("tied", ["rope"], singed)
	if info.get("cuffed", false):
		return _pick("hands_up", ["cuffs"], singed)
	if info.get("statue", false):
		return _pick("carry", ["statue"], singed)
	if info.get("saboteur", false):
		return _pick("phone", ["phone", "placard"] if placard else ["phone"], singed)
	if not info.get("escaped", false):
		# Not in the van: the van left without them, or nobody made it.
		return _pick("shocked" if info.get("van_left", false) else "cower", ["placard"] if placard else [], singed)
	if info.get("mule", false) and mood != BUSTED:
		return _pick("carry", ["bag"], singed)
	if int(info.get("bonked", 0)) > 0 and mood != CLEAN:
		return _pick("stagger", ["placard"] if placard else [], singed)
	var poses: Array = ESCAPED_POSES[mood]
	var pose: String = poses[int(info.get("nth", 0)) % poses.size()]
	var props: Array = []
	if mood == CLEAN:
		props = ["cash"]
	elif placard and pose != "hands_up":
		props = ["placard"]
	return _pick(pose, props, singed)


static func _pick(pose: String, props: Array, singed: bool) -> Dictionary:
	var p: Array = props.duplicate()
	if singed and not "soot" in p:
		p.append("soot")
	return {"pose": pose, "props": p, "singed": singed}


## The caption under the photo (packed for I18n.show).
static func caption_for(mood: String, crew: Array, statue: bool, left: int) -> String:
	if crew.is_empty():
		return I18n.pack("The Crew, moments before anyone showed up.")
	var stuck := 0
	for c: Dictionary in crew:
		if c.pose in ["tied", "hands_up"] and ("cuffs" in c.props or "rope" in c.props):
			stuck += 1
	if statue:
		return I18n.pack("The Crew and one (1) statue, moments before the bank noticed.")
	if mood == BUSTED and stuck == crew.size():
		return I18n.pack("The Crew, moments before a very long ride.")
	if mood == BUSTED:
		return I18n.pack("The Crew, moments before their mugshots.")
	if mood == LOUD:
		return I18n.pack("The Crew, moments before anyone mentioned the sirens.")
	if left <= 0:
		return I18n.pack("The Crew, moments before retiring. Again.")
	return I18n.pack("The Crew, moments before the champagne.")


## Who secured the most loot (the reel's facts), among `players`; 0 for nobody.
static func _top_carrier(f: Dictionary, players: Array) -> int:
	var carried: Dictionary = f.get("carried", {})
	var best := 0
	var most := 0
	for p: Dictionary in players:
		var v := int(carried.get(int(p.id), 0))
		if v > most:
			best = int(p.id)
			most = v
	return best


static func _anyone_escaped(players: Array) -> bool:
	for p: Dictionary in players:
		if p.get("escaped", false):
			return true
	return false
