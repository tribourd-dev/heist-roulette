class_name MomentReplay
extends Node
## The slow-mo replay's recorder (#426): the host keeps a few seconds of where
## everyone and everything was, and when something funny happens (a statue
## crash, a bonk, a trip, a grab…) it cuts the seconds around it into a clip.
## At heist end Roles asks build_for() for the best clip and sends it inside
## the reveal, so every peer replays the same moment (replay_view.gd); what
## travels is transforms and pose names, not video.
##
## Cheap by design: host only, RATE samples a second (not every frame), a ring
## buffer of PRE + POST seconds, and only the best clip kept. A clip holds at
## most MAX_ENTS things near the moment.
##
## The rules that shape a clip (moment_for, cut, sample_at, play_speed) are
## pure, so tests run them on made-up frames.

const PlayerScript := preload("res://scripts/gameplay/player.gd")

## Samples a second, and the seconds kept before and after a moment.
const RATE := 10.0
## Frames before the moment where playback starts slowing down.
const SLOW_FROM := -8.0
const PRE := 2.5
const POST := 1.5
## Things further than this from the moment (m) aren't in the clip, and at most MAX_ENTS are.
const RADIUS := 14.0
const MAX_ENTS := 16
## Moments still waiting for their POST seconds, at most.
const MAX_PENDING := 4
## Funny moments: event kind -> score (caption() has their lines).
const MOMENTS := {
	"statue_crashed": 10.0,
	"teammate_bonked": 9.0,
	"bag_burst": 9.0,
	"guard_bonked": 9.0,
	"guard_staggered": 8.0,
	"tripped": 7.5,
	"wriggled_free": 7.0,
	"civilian_bonked": 7.0,
	"statue_clang": 6.5,
	"cart_lurched": 6.0,
	"lasers_tripped": 6.0,
	"nabbed": 6.0,
	"laptop_smacked": 5.5,
	"lemon_snapped": 5.5,
	"caught": 5.0,
	"takedown": 5.0,
	"warning_shot": 5.0,
	"door_broken": 4.0,
	"alarm_raised": 4.0,
	"bag_thrown": 3.0,
	"prop_knocked": 3.0,
}
## Where an event names its player, for kinds the blooper reel doesn't count.
const WHO_KEY := {"alarm_raised": "by", "statue_crashed": "by", "bag_burst": "by"}

var _level: Node
var _ring: Array = []  # [{t, e: {key: [pos, yaw, pose]}}], oldest first
var _meta := {}  # key -> what it is: {t: "p"|"n"|"i", ...}
var _clock := 0.0
var _acc := 0.0
var _pending: Array[Dictionary] = []
var _best := {}
## Sampling cost, for the log and the perf check.
var cost_us := 0
var samples := 0


func _ready() -> void:
	add_to_group("moment_replay")
	_attach.call_deferred()


func _attach() -> void:
	_level = get_tree().get_first_node_in_group("heist")
	if _level:
		_level.heist_started.connect(reset)
		_level.heist_event.connect(_on_heist_event)


func reset() -> void:
	_ring.clear()
	_meta.clear()
	_pending.clear()
	_best = {}
	_clock = 0.0
	_acc = 0.0
	cost_us = 0
	samples = 0


func _process(delta: float) -> void:
	if _level == null or not multiplayer.has_multiplayer_peer() or not multiplayer.is_server() or not _level.is_active():
		return
	_clock += delta
	_acc += delta
	if _acc < 1.0 / RATE:
		return
	_acc = fmod(_acc, 1.0 / RATE)
	var t0 := Time.get_ticks_usec()
	_sample()
	_cut_due(false)
	cost_us += Time.get_ticks_usec() - t0
	samples += 1


func _on_heist_event(kind: String, data: Dictionary) -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server() or _level == null:
		return
	var m := moment_for(kind, data)
	if m.is_empty() or float(m.score) <= float(_best.get("score", 0.0)):
		return
	var who := int(m.who)
	m["t"] = _clock
	m["focus"] = "p%d" % who if who != 0 else ""
	m["caption"] = caption(kind, BlooperReel.short_name(PlayerScript.name_for(who)) if who != 0 else "")
	_pending.append(m)
	if _pending.size() > MAX_PENDING:  # keep the best few
		_pending.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.score) > float(b.score))
		_pending.resize(MAX_PENDING)


## Host, at heist end (Roles): the best clip, or {} when nothing funny happened.
func build_for(_outcome: Dictionary) -> Dictionary:
	_cut_due(true)
	if _level == null or str(_level.get("level_id")) == "training":
		return {}  # the tutorial's practice warehouse has its own words on the results
	if Network.dev_log_positions:
		print("[replay] sampling: %d samples, avg %.1f us; best: %s" % [samples, float(cost_us) / maxi(1, samples),
			summary(_best) if not _best.is_empty() else "none"])
	return _best


## Cuts every pending moment whose POST seconds are up (all of them at the end).
func _cut_due(all: bool) -> void:
	var keep: Array[Dictionary] = []
	for m in _pending:
		if all or _clock >= float(m.t) + POST:
			var clip := cut(_ring, _meta, m)
			if not clip.is_empty() and float(clip.score) > float(_best.get("score", 0.0)):
				_best = clip
		else:
			keep.append(m)
	_pending = keep


func _sample() -> void:
	var e := {}
	var prev: Dictionary = _ring.back().e if not _ring.is_empty() else {}
	var crew := PackedVector3Array()  # only what's near a player can be in a clip
	for p in _level.get_players():
		var key := "p" + str(p.name)
		var pos: Vector3 = p.global_position
		crew.append(pos)
		var st: Dictionary = p.body_state() if p.has_method("body_state") else {}
		if prev.has(key):
			st["speed"] = Vector2(pos.x - prev[key][0].x, pos.z - prev[key][0].z).length() * RATE
		e[key] = [pos, p.global_rotation.y, ToonBody.pose_for(st)]
		if not _meta.has(key):
			var prof: Dictionary = p.get("public_profile") if p.get("public_profile") is Dictionary else {}
			_meta[key] = {"t": "p", "id": str(p.name).to_int(), "outfit": str(prof.get("outfit", "")), "mask": str(prof.get("mask", ""))}
	var npcs: Array = _level.get_guards() + _level.get_civilians()
	var lvl = _level.get("level")
	if lvl != null and lvl.get("keyholder") != null and is_instance_valid(lvl.keyholder):
		npcs.append(lvl.keyholder)
	for n in npcs:
		if not is_instance_valid(n) or not n.is_inside_tree():
			continue
		var body = n.get("npc_body")
		if body == null:
			continue
		if not near(n.global_position, crew):
			continue
		var key := "n%d" % n.get_instance_id()
		e[key] = [n.global_position, (body as Node3D).global_rotation.y, str(body.get_pose())]
		if not _meta.has(key):
			_meta[key] = {"t": "n", "role": str(body.role), "name": str(n.name), "color": body._color}
	for b in _level.get_bags() + _level.get_tools():
		if not is_instance_valid(b) or not b.is_inside_tree() or not near(b.global_position, crew):
			continue
		var key := "i%d" % b.get_instance_id()
		var rot: Vector3 = b.global_basis.get_euler()  # items tumble and tilt (a crashed statue): all three
		e[key] = [b.global_position, rot.y, "show" if b.is_visible_in_tree() else "none", rot]
		if not _meta.has(key):
			var model := str(b.get("tool_id")) if b.get("tool_id") != null else ("statue" if b.get("kind") == "statue" else "bag")
			# The path finds the same item on every peer, to copy its real look (replay_view.gd).
			_meta[key] = {"t": "i", "model": model, "path": str(_level.get_path_to(b))}
	_ring.append({"t": _clock, "e": e})
	while _ring.size() > ring_size():
		_ring.pop_front()


## Pure: is `pos` within RADIUS of any of `crew`?
static func near(pos: Vector3, crew: PackedVector3Array) -> bool:
	for c in crew:
		if pos.distance_squared_to(c) <= RADIUS * RADIUS:
			return true
	return false


static func ring_size() -> int:
	return int(ceil((PRE + POST) * RATE)) + 2


# --- Pure (unit-tested) ------------------------------------------------------------

## A heist event as a moment: {kind, score, who (peer, 0 = nobody)}, or {} if it isn't one.
static func moment_for(kind: String, data: Dictionary) -> Dictionary:
	if not MOMENTS.has(kind):
		return {}
	var key: String = WHO_KEY.get(kind, "")
	if key == "":
		var counts: Array = BlooperReel.COUNTS.get(kind, [])
		key = counts[0][1] if not counts.is_empty() else "by"
	var who := int(data.get(key, 0))
	if who == 0 and caption(kind, "") == "":
		return {}  # a line that needs a name, and nobody to name
	return {"kind": kind, "score": float(MOMENTS[kind]), "who": who}


## The moment's line (packed): `who` named, or "" for nobody.
static func caption(kind: String, who: String) -> String:
	if who == "":
		match kind:
			"statue_crashed":
				return I18n.pack("The statue crashed.")
			"bag_burst":
				return I18n.pack("A bag burst into confetti.")
			"alarm_raised":
				return I18n.pack("The alarm went off.")
		return ""
	match kind:
		"statue_crashed":
			return I18n.pack("%s crashed the statue.", [who])
		"teammate_bonked":
			return I18n.pack("%s bonked a teammate.", [who])
		"bag_burst":
			return I18n.pack("%s's bag burst into confetti.", [who])
		"guard_bonked":
			return I18n.pack("%s bonked a guard off a teammate.", [who])
		"guard_staggered":
			return I18n.pack("%s bonked a guard.", [who])
		"tripped":
			return I18n.pack("%s went flat on their face.", [who])
		"wriggled_free":
			return I18n.pack("%s wriggled out of a guard's arms.", [who])
		"civilian_bonked":
			return I18n.pack("%s knocked a customer flat.", [who])
		"statue_clang":
			return I18n.pack("%s clanged the statue into something.", [who])
		"cart_lurched":
			return I18n.pack("%s lost control of the gold cart.", [who])
		"lasers_tripped":
			return I18n.pack("%s walked into the lasers.", [who])
		"nabbed":
			return I18n.pack("%s got grabbed by a guard.", [who])
		"laptop_smacked":
			return I18n.pack("%s fixed the laptop with a slap.", [who])
		"lemon_snapped":
			return I18n.pack("%s snapped the lockpicks.", [who])
		"caught":
			return I18n.pack("%s got cuffed.", [who])
		"takedown":
			return I18n.pack("%s knocked someone out cold.", [who])
		"warning_shot":
			return I18n.pack("%s fired a warning shot.", [who])
		"door_broken":
			return I18n.pack("%s broke a door down.", [who])
		"alarm_raised":
			return I18n.pack("%s set off the alarm.", [who])
		"bag_thrown":
			return I18n.pack("%s threw the loot.", [who])
		"prop_knocked":
			return I18n.pack("%s knocked something over.", [who])
	return ""


## The clip for moment `m` ({kind, score, t, focus (a ring key or ""), caption})
## from the ring's frames: the frames PRE before to POST after, and the things
## near the moment. -> {kind, caption, score, rate, event (frame index),
## focus, poses (names), ents: [{m: meta, p: positions, y: yaws, s: pose ids}]}
static func cut(frames: Array, meta: Dictionary, m: Dictionary, radius := RADIUS, max_ents := MAX_ENTS) -> Dictionary:
	var t := float(m.get("t", 0.0))
	var picked: Array = frames.filter(func(f: Dictionary) -> bool: return float(f.t) >= t - PRE - 0.001 and float(f.t) <= t + POST + 0.001)
	if picked.size() < 2:
		return {}
	var event := 0
	for i in picked.size():
		if absf(float(picked[i].t) - t) < absf(float(picked[event].t) - t):
			event = i
	var focus := _focus(picked[event].e, str(m.get("focus", "")))
	# Who's in it: anything that comes within `radius`, nearest first.
	var near := {}
	for f: Dictionary in picked:
		for key: String in f.e:
			var d: float = (f.e[key][0] as Vector3).distance_to(focus)
			if d <= radius and d < float(near.get(key, INF)):
				near[key] = d
	var keys: Array = near.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return near[a] < near[b] or (near[a] == near[b] and a < b))
	keys = keys.slice(0, max_ents)
	var poses := PackedStringArray()
	var ents: Array = []
	for key: String in keys:
		var p := PackedVector3Array()
		var y := PackedByteArray()
		var s := PackedByteArray()
		var tilt := PackedByteArray()  # items only: pitch and roll bytes, in pairs
		var last: Array = _first_seen(picked, key)
		for f: Dictionary in picked:
			var row: Array = f.e.get(key, [last[0], last[1], "none"] + ([last[3]] if last.size() > 3 else []))
			if f.e.has(key):
				last = row
			p.append(row[0])
			y.append(yaw_byte(float(row[1])))
			if row.size() > 3:
				tilt.append(yaw_byte((row[3] as Vector3).x))
				tilt.append(yaw_byte((row[3] as Vector3).z))
			var pose := str(row[2])
			var idx := poses.find(pose)
			if idx < 0:
				poses.append(pose)
				idx = poses.size() - 1
			s.append(idx)
		var ent := {"m": meta.get(key, {"t": "i", "model": "bag"}), "p": p, "y": y, "s": s}
		if tilt.size() == 2 * p.size():
			ent["r"] = tilt
		ents.append(ent)
	return {"kind": str(m.get("kind", "")), "caption": str(m.get("caption", "")), "score": float(m.get("score", 0.0)),
		"rate": RATE, "event": event, "focus": focus, "poses": poses, "ents": ents}


static func _focus(e: Dictionary, key: String) -> Vector3:
	if key != "" and e.has(key):
		return e[key][0]
	for k: String in e:  # nobody named: the first player in the frame
		if k.begins_with("p"):
			return e[k][0]
	return Vector3.ZERO


static func _first_seen(frames: Array, key: String) -> Array:
	for f: Dictionary in frames:
		if f.e.has(key):
			return f.e[key]
	return [Vector3.ZERO, 0.0, "none"]


## A yaw in one byte (1.4° steps), and back.
static func yaw_byte(yaw: float) -> int:
	return int(round(fposmod(yaw, TAU) / TAU * 256.0)) % 256


static func byte_yaw(b: int) -> float:
	return float(b) / 256.0 * TAU


## Entity `ent` at fractional frame `f`: {pos, yaw, pose (an index into the clip's poses)}.
static func sample_at(ent: Dictionary, f: float) -> Dictionary:
	var p: PackedVector3Array = ent.p
	var n := p.size()
	var fc := clampf(f, 0.0, float(n - 1))
	var i := mini(int(fc), n - 1)
	var j := mini(i + 1, n - 1)
	var k := fc - i
	var out := {"pos": p[i].lerp(p[j], k), "yaw": lerp_angle(byte_yaw(ent.y[i]), byte_yaw(ent.y[j]), k),
		"pose": int(ent.s[j if k >= 0.5 else i])}
	if ent.has("r"):  # an item's pitch and roll
		var r: PackedByteArray = ent.r
		out["pitch"] = lerp_angle(byte_yaw(r[2 * i]), byte_yaw(r[2 * j]), k)
		out["roll"] = lerp_angle(byte_yaw(r[2 * i + 1]), byte_yaw(r[2 * j + 1]), k)
	return out


## The frame where the replay starts slowing down (the slow-mo whoosh plays there, #444).
static func slow_from(event: int) -> float:
	return maxf(0.0, event + SLOW_FROM)


## Playback speed (clip frames a second) at frame `f`: real time leading in,
## slowed to a crawl around the moment, easing back after.
static func play_speed(f: float, event: int, rate := RATE) -> float:
	var d := f - event
	if d < SLOW_FROM:
		return rate
	if d < -2.0:
		return rate * lerpf(1.0, 0.25, (d - SLOW_FROM) / (-2.0 - SLOW_FROM))
	if d < 4.0:
		return rate * 0.25
	return rate * 0.5


## Seconds the whole clip takes to play (for tests and the hold at the end).
static func play_length(frames: int, event: int, rate := RATE) -> float:
	var f := 0.0
	var secs := 0.0
	var dt := 1.0 / 60.0
	while f < frames - 1 and secs < 60.0:
		f += play_speed(f, event, rate) * dt
		secs += dt
	return secs


## One line about a clip, the same on every peer.
static func summary(clip: Dictionary) -> String:
	var n := 0
	for e: Dictionary in clip.get("ents", []):
		n += e.p.size()
	return "%s \"%s\" frames=%d ents=%d event=%d samples=%d" % [clip.get("kind", "?"), I18n.show(str(clip.get("caption", ""))),  # i18n-ignore (a log line)
		clip.get("ents", [{}])[0].get("p", PackedVector3Array()).size() if not clip.get("ents", []).is_empty() else 0,
		clip.get("ents", []).size(), int(clip.get("event", 0)), n]
