class_name ManualWatch
extends Node
## Guards and Heisting for Dummies (vault routes, #470; spec section 6): a calm
## guard who sees the manual lying loose within SEE_RANGE walks over, picks it
## up (PICK_TIME), and hands it in at the security lobby's lost-property tray
## (Level.role_spot "SEC"), where the crew can take it back. The banner says
## "A guard found a copy of Heisting for Dummies!" and every guard is on their
## toes for TOES_TIME: view range x TOES_BOOST (heist.guard_view_boost). Not in
## the alarm (they're chasing people, not books), never a book someone holds,
## never one in the van.
##
## Host-authoritative; `toes_left` and `banner_left` are synced for the HUD.
## A child of the level, made with the manual (ManualItem.place).

const NetUtil := preload("res://scripts/net_util.gd")
const STEP_HZ := 4.0
const SEE_RANGE := 8.0
const PICK_RANGE := 1.6
const PICK_TIME := 2.0
const TOES_TIME := 60.0
const TOES_BOOST := 1.2
const BANNER_TIME := 6.0
const FOUND_TEXT := "A guard found a copy of Heisting for Dummies!"
const TOES_TEXT := "Every guard is on their toes"

var heist: Node

# Synced
var toes_left := 0.0
var banner_left := 0.0

## Host: the guard on his way to the book, and how long he's been picking it up.
var fetcher: Node3D = null
var _pick := 0.0
var _acc := 0.0


## The level's watch (made with its manual), or null.
static func of(h: Node) -> ManualWatch:
	var lvl = h.get("level") if h != null else null
	return lvl.get_node_or_null("ManualWatch") as ManualWatch if lvl != null and is_instance_valid(lvl) else null


static func ensure(h: Node) -> ManualWatch:
	var w := of(h)
	if w == null:
		w = ManualWatch.new()
		w.name = "ManualWatch"
		w.heist = h
		h.level.add_child(w)  # in the level: its sync waits until a client has built it
	return w


func _ready() -> void:
	NetUtil.add_sync(self, [".:toes_left", ".:banner_left"])
	if heist != null and heist.has_signal("restarting"):
		heist.restarting.connect(reset)


func reset() -> void:
	toes_left = 0.0
	banner_left = 0.0
	fetcher = null
	_pick = 0.0


## The guards' view factor now (heist.guard_view_boost).
func boost() -> float:
	return TOES_BOOST if toes_left > 0.0 else 1.0


func banner_lines() -> PackedStringArray:
	var out := PackedStringArray()
	if banner_left > 0.0:
		out.append(tr(FOUND_TEXT))
	elif toes_left > 0.0:
		out.append(tr(TOES_TEXT) + "  (%d s)" % ceili(toes_left))  # i18n-ignore (a number)
	return out


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server():
		return
	_acc += delta
	if _acc < 1.0 / STEP_HZ:
		return
	step(_acc)
	_acc = 0.0


## Host: one round (tests call it).
func step(dt: float) -> void:
	toes_left = maxf(0.0, toes_left - dt)
	banner_left = maxf(0.0, banner_left - dt)
	var m := ManualItem.of(heist)
	if m == null or heist.state != heist.State.CASING:
		fetcher = null
		_pick = 0.0
		return
	if not loose(m):
		fetcher = null
		_pick = 0.0
		return
	var at := m.global_position
	if fetcher != null:
		if not is_instance_valid(fetcher) or not _calm(fetcher):
			fetcher = null
			_pick = 0.0
			return
		if Storey.same(fetcher.global_position, at) and Vector2(fetcher.global_position.x - at.x, fetcher.global_position.z - at.z).length() <= PICK_RANGE:
			_pick += dt
			if _pick >= PICK_TIME:
				confiscate(fetcher)
		else:
			fetcher.investigate(at)
		return
	for g in heist.get_guards():
		if _calm(g) and g.global_position.distance_to(at) <= SEE_RANGE and g.sees(at + Vector3(0, 0.2, 0)):
			fetcher = g
			_pick = 0.0
			g.investigate(at)
			print("[manual] %s spotted Heisting for Dummies" % g.name)
			return


## Lying about: nobody holds it, it isn't flying, it isn't in the van.
func loose(m: ManualItem) -> bool:
	return m.carried_by == 0 and not m.flying and not heist.VAN_CARGO.has_point(m.global_position + Vector3(0, 0.3, 0))


func _calm(g: Node3D) -> bool:
	return is_instance_valid(g) and not g.is_out() and g.get("alerted") != true and g.get("police") != true \
		and g.get("surrendered") != true


## Host: `g` takes the book to the lost-property tray.
func confiscate(g: Node3D) -> void:
	var m := ManualItem.of(heist)
	if m == null:
		return
	m.reading = false
	var lvl = heist.level
	var spot: Vector3 = lvl.role_spot("SEC") if lvl is Level else Vector3.INF
	var tray: Vector3 = lvl.to_global(spot) if spot != Vector3.INF else m.home
	m.global_position = tray + Vector3(0, m.REST_HEIGHT, 0)
	fetcher = null
	_pick = 0.0
	toes_left = TOES_TIME
	banner_left = BANNER_TIME
	if lvl is Level:
		(lvl as Level).send_errand(g, lvl.to_local(tray), 4.0, "lost property")  # he hands it in (i18n-ignore: a log tag)
	print("[manual] %s confiscated Heisting for Dummies: on the lost-property tray" % g.name)
	heist.heist_event.emit("manual_confiscated", {"guard": str(g.name)})
