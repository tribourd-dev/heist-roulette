class_name SellBell
extends GBSetPiece
## The trading floor's set piece (Grand Bank, #430): the floor's middle has to
## stay a walkway (a way in, a patrol and the loot all cross it), so the
## walkway is the show. A stock ticker runs round the room's straight walls,
## and a big brass SELL! bell hangs on the east wall where anyone can ring it
## (RING_TIME). Ringing it sets off a trader stampede: RUNNERS traders burst
## out of the curved west side and rush across the floor and back, shouting,
## for RUSH_TIME. The bell is loud (BELL_NOISE: guards within earshot come to
## look at the bell), and the stampede bowls over anyone in its lanes: a
## player stumbles and drops what they carry (Punches.stumble), a guard is
## shaken off his feet (Guard.shake_off), a civilian tumbles. Each victim once
## a rush. Then the bell needs COOLDOWN before it rings again.
##
## Blooper events: `sell_bell` {by}, `stampede_bowled` {by, id | guard | civ}.
##
## Host-authoritative: `rang_at` (heist seconds of the last ring, -1: never)
## and `rung_by` are synced; every peer places the runners from the same pure
## rules (runner_pos), so a rush looks the same everywhere.

const ONE := 3.7
## The bell on the trading floor's east wall (unmirrored), between its tickers.
const BELL_AT := Vector3(-12.45, ONE + 1.7, -10.5)
const RING_TIME := 0.6
const RUSH_TIME := 7.0
const COOLDOWN := 45.0
const BELL_NOISE := 16.0
const RUNNERS := 6
## The rush crosses from the curved west side to the east wall and back: lanes
## (unmirrored z) and where they turn (x).
const LANE_Z: Array[float] = [-6.5, -8.0, -9.5, -11.0, -12.5, -14.0]
const FROM_X := -25.5
const TO_X := -14.0
const STAGGER := 0.35
## They hop as they go (over the desks in their lanes): this high, this often.
const HOP_H := 0.45
const HOPS_PER_S := 1.6
const BOWL_R := 0.75
const STUMBLE_TIME := 1.6
const SHAKE_TIME := 2.0
## The ticker: straight walls (unmirrored centre, facing), the text scrolled
## TICK_EVERY seconds a character.
## [centre (unmirrored), facing (yaw, degrees), length (m)]. Under the
## ceiling, above the floor's own ticker boards (their tops at 3.0 m) and
## between them on the east wall (they hang at z -5 and -16.5, 3.6 m wide),
## clear of every sign, board and picture on those walls (a test checks the
## strips against everything the polish pass saw: GBPolish.last_taken).
const TICKERS := [[Vector3(-12.2, ONE + 3.22, -10.75), -90.0, 7.4], [Vector3(-16.0, ONE + 3.22, -17.8), 0.0, 6.6]]
const TICKER_H := 0.28
## Characters a strip shows: its length over a character's width.
const CHAR_W := 0.13
const TICK_EVERY := 0.12
const TICK_WIDTH := 34  # (the shortest strip's characters; ticker_text's default)

# Synced
var rang_at := -1.0
var rung_by := 0

var _runners: Array[Node3D] = []
var _shouts: Array[Label3D] = []
var _tickers: Array[Label3D] = []
var _bowled := {}  # host: victim key -> true, this rush
var _tick_t := 0.0
var _tick_i := 0
var _bell_shell: Node3D
var _clapper: Node3D


func _ready() -> void:
	super._ready()
	NetUtil.add_sync(self, [".:rang_at", ".:rung_by"])


func reset() -> void:
	rang_at = -1.0
	rung_by = 0
	_bowled.clear()


func build_look() -> void:
	var brass := Color(0.78, 0.6, 0.22)
	boxes("BellBracket", [[BELL_AT + Vector3(0.12, 0.55, 0), Vector3(0.24, 0.08, 0.5)]], brass)
	var pivot := BELL_AT + Vector3(-0.15, 0.46, 0)
	_bell_shell = Node3D.new()
	_bell_shell.position = m(pivot)
	add_child(_bell_shell)
	var shell := Arch.buf(lvl)
	for step in [[-0.60, 0.34, 0.27, 0.115], [-0.485, 0.27, 0.14, 0.27], [-0.215, 0.14, 0.09, 0.19]]:
		shell.cylinder(Vector3(0, step[0], 0), step[1], step[2], step[3], 28, false, false)
	# A rolled mouth and independent striker are visible from the trading floor.
	shell.cylinder(Vector3(0, -0.62, 0), 0.35, 0.35, 0.027, 28, false, false)
	var bell := MeshInstance3D.new()
	bell.mesh = shell.to_mesh(Arch.mat(brass, 0.36, 0.65))
	_bell_shell.add_child(bell)
	_clapper = Node3D.new()
	_clapper.position = m(pivot)
	add_child(_clapper)
	var striker := Arch.buf(lvl)
	striker.cylinder(Vector3(0, -0.65, 0), 0.027, 0.027, 0.59, 10)
	striker.cylinder(Vector3(0, -0.70, 0), 0.074, 0.068, 0.092, 14, true, true)
	striker.cylinder(Vector3(0, -1.24, 0), 0.014, 0.014, 0.57, 8)
	var clang := MeshInstance3D.new()
	clang.mesh = striker.to_mesh(Arch.mat(Color("#7b453e"), 0.6, 0.28))
	_clapper.add_child(clang)
	target_body("sell_bell", "SellBellGrip", BELL_AT + Vector3(-0.2, -0.6, 0), Vector3(0.6, 1.4, 0.8))
	WorldSign.on_wall(self, "SellBellSign", tr("SELL!"), m(BELL_AT + Vector3(0.1, 0.95, 0)), BELL_AT.y - 1.7, 1.0, 64,
		Color(1.0, 0.3, 0.2), Color(0.1, 0.08, 0.06))  # on the wall over the bell
	for t: Array in TICKERS:
		var l := Label3D.new()
		l.name = "Ticker%d" % _tickers.size()
		l.font_size = 40
		l.pixel_size = 0.006
		l.outline_size = 6
		l.modulate = Color(1.0, 0.85, 0.2)
		l.outline_modulate = Color(0.05, 0.05, 0.05)
		var inward := Vector3(-1, 0, 0) if is_equal_approx(float(t[1]), -90.0) else Vector3(0, 0, 1)
		l.position = m(t[0] + inward * 0.03)  # in front of its band
		l.rotation.y = deg_to_rad(-t[1] if mirrored else t[1])
		l.visibility_range_end = 40.0
		add_child(l, true)
		_tickers.append(l)
		l.set_meta("chars", int(float(t[2]) / CHAR_W))
		var band := ticker_box(t)
		boxes("TickerBand%d" % (_tickers.size() - 1), [[band.get_center(), band.size]], Color(0.06, 0.06, 0.08), false, 40.0)
	if DisplayServer.get_name() == "headless":
		return  # nobody to show the runners to
	for i in RUNNERS:
		var root := Node3D.new()
		root.name = "Trader%d" % i
		root.visible = false
		root.set_meta("gb_moving", true)  # GBDistricts: drawn wherever it runs, not where it was built
		add_child(root, true)
		var t := ToonBody.new()
		t.force_build = true
		root.add_child(t)
		t.set_look({"color": Color(0.2, 0.25, 0.4).lerp(Color(0.45, 0.2, 0.2), float(i) / RUNNERS)}, Color(0.9, 0.9, 0.95), {})
		ToonKitSkin.attach(t, 7001 + i)
		var s := Label3D.new()
		s.name = "Shout"
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.font_size = 36
		s.outline_size = 8
		s.modulate = Color(1, 0.35, 0.25)
		s.position = Vector3(0, 2.1, 0)
		s.visibility_range_end = 30.0
		root.add_child(s)
		_runners.append(root)
		_shouts.append(s)


## Ticker strip `t`'s dark band (unmirrored, level space): 4 cm deep, a
## couple of centimetres proud of its wall's face. Pure.
static func ticker_box(t: Array) -> AABB:
	var east := is_equal_approx(float(t[1]), -90.0)
	var size := Vector3(0.04, TICKER_H, float(t[2])) if east else Vector3(float(t[2]), TICKER_H, 0.04)
	var c: Vector3 = t[0]
	return AABB(c - size / 2.0, size)


# --- Pure (tested) ----------------------------------------------------------------------------

## Seconds into the rush at heist time `now` (-1: none running).
static func rush_t(rang: float, now: float) -> float:
	if rang < 0.0 or now < rang or now - rang > RUSH_TIME:
		return -1.0
	return now - rang


## Can the bell ring at heist time `now`?
static func ready_at(rang: float, now: float) -> bool:
	return rang < 0.0 or now - rang >= COOLDOWN


## Runner `i`'s floor point (unmirrored, storey 1) `t` seconds into the rush:
## out from the west, across to TO_X, back again; null before it sets off or
## once it's home.
static func runner_pos(i: int, t: float) -> Variant:
	var s := t - i * STAGGER
	var leg := (RUSH_TIME - (RUNNERS - 1) * STAGGER) / 2.0
	if s < 0.0 or s > leg * 2.0:
		return null
	var k := s / leg if s <= leg else 2.0 - s / leg
	var hop := absf(sin(s * PI * HOPS_PER_S)) * HOP_H  # leaping the desks in their way
	return Vector3(lerpf(FROM_X, TO_X, k), ONE + hop, LANE_Z[i % LANE_Z.size()])


## The ticker's text at scroll step `i`. Pure.
static func ticker_text(lines: PackedStringArray, i: int, width := TICK_WIDTH) -> String:
	var tape := "  ·  ".join(lines) + "  ·  "
	var out := ""
	for k in width:
		out += tape[(i + k) % tape.length()]
	return out


# --- Interaction ---------------------------------------------------------------------------------

func _offer(_target: String, _peer: int) -> Dictionary:
	var now: float = heist.heist_seconds
	if not ready_at(rang_at, now):
		return {"prompt": "The bell's still ringing in everyone's ears", "info_only": true}
	return {"prompt": "Ring the SELL! bell", "time": RING_TIME, "hint": "Everyone on the floor will panic. Loudly"}


func _use(_target: String, peer: int) -> void:
	var now: float = heist.heist_seconds
	if not ready_at(rang_at, now):
		return
	rang_at = now
	rung_by = peer
	_bowled.clear()
	heist.make_noise(lvl.to_global(lvl._m(BELL_AT - Vector3(0, 1.7, 0))), BELL_NOISE)
	print("[setpiece] %d rang the SELL! bell: the traders stampede" % peer)
	heist.heist_event.emit("sell_bell", {"by": peer})


# --- Every peer: the rush and the ticker; the host bowls people over ----------------------------------

func _process(delta: float) -> void:
	if heist == null:
		return
	var t := rush_t(rang_at, heist.heist_seconds)
	if is_instance_valid(_bell_shell):
		var age := float(heist.heist_seconds) - rang_at
		var swing := exp(-3.1 * age) if rang_at >= 0.0 and age >= 0.0 and age < 2.1 else 0.0
		_clapper.rotation.z = sin(age * 13.0 + 0.85) * swing * 0.52
		_bell_shell.rotation.z = sin(age * 13.0 - 0.45) * swing * 0.16
	for i in _runners.size():
		var p: Variant = runner_pos(i, t) if t >= 0.0 else null
		var r := _runners[i]
		r.visible = p != null
		if p == null:
			continue
		var prev: Variant = runner_pos(i, maxf(t - 0.05, i * STAGGER))
		r.position = m(p)
		if prev != null and (p as Vector3).distance_to(prev) > 0.001:
			var dir: Vector3 = m(p) - m(prev)
			r.rotation.y = atan2(-dir.x, -dir.z)
		(r.get_child(0) as ToonBody).apply_state({"npc_pose": "run"}, delta)
		_shouts[i].text = _shout(i, t)
	_tick_t += delta
	if _tick_t >= TICK_EVERY:
		_tick_t = 0.0
		_tick_i += 1
		var lines := _sell_lines() if t >= 0.0 else _stock_lines()
		for l in _tickers:
			l.text = ticker_text(lines, _tick_i, int(l.get_meta("chars", TICK_WIDTH)))


func _physics_process(_delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not heist.is_active():
		return
	var t := rush_t(rang_at, heist.heist_seconds)
	if t < 0.0:
		return
	for i in RUNNERS:
		var p: Variant = runner_pos(i, t)
		if p != null:
			_bowl(lvl.to_global(lvl._m(p)))


## Host: whoever stands in a runner's way at `at` goes over (once a rush).
func _bowl(at: Vector3) -> void:
	var punches = heist.get_punches() if heist.has_method("get_punches") else null
	for p in heist.get_free_players():
		var key := "p%s" % p.name
		if not _bowled.has(key) and near(p.global_position, at, BOWL_R):
			_bowled[key] = true
			if punches != null:
				punches.stumble(p.name.to_int(), STUMBLE_TIME, p.global_position)
			heist.heist_event.emit("stampede_bowled", {"by": rung_by, "id": p.name.to_int()})
	for g in heist.get_guards():
		var key := "g%s" % g.name
		if is_instance_valid(g) and not g.is_out() and not _bowled.has(key) and near(g.global_position, at, BOWL_R):
			_bowled[key] = true
			g.shake_off(at, SHAKE_TIME, 0.8)
			heist.heist_event.emit("stampede_bowled", {"by": rung_by, "guard": str(g.name)})
	for c in heist.get_civilians():
		var key := "c%s" % c.name
		if is_instance_valid(c) and not c.is_out() and not _bowled.has(key) and near(c.global_position, at, BOWL_R):
			_bowled[key] = true
			c.tumble(SHAKE_TIME)
			heist.heist_event.emit("stampede_bowled", {"by": rung_by, "civ": str(c.name)})


func _shout(i: int, t: float) -> String:
	var lines := [tr("SELL!"), tr("SELL SELL SELL!"), tr("MY PENSION!"), tr("BUY! No — SELL!"), tr("AAAAH!"), tr("DUMP THE DONUTS!")]
	return lines[(i + int(t * 1.5)) % lines.size()]


func _stock_lines() -> PackedStringArray:
	return PackedStringArray([tr("PIGEON PARCEL ▲3"), tr("ANVIL & SONS ▼12"), tr("DONUT FUTURES ▲7"), tr("RUBBER CHICKEN CO ▲42"),
		tr("SOCK PUPPET INC ▼1"), tr("BANANA PEEL HLDGS ▼9"), tr("PROSPEROUS & UNASSAILABLE ▲ (OF COURSE)")])


func _sell_lines() -> PackedStringArray:
	return PackedStringArray([tr("SELL! SELL! SELL!"), tr("EVERYTHING ▼▼▼"), tr("PANIC ▲100")])
