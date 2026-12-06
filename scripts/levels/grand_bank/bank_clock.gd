class_name BankClock
extends Node
## The Grand Bank's bank-day clock (spec section 4, "The bank-day clock"; stage
## 2, #352). The only clock on the small maps is the police timer, which starts
## at the alarm; on a 15-minute map the bank keeps time itself.
##
## Bank time starts at 4:45 when the heist does. At OPEN_END (5:00) it's
## closing time, and at NIGHT (5:04) the time lock seals for the night. The
## time-lock gate (TimeLockGate) opens by itself in the windows of tonight's
## schedule (the level's "timelock" choice), all before night.
##
## Winding the master clock (MasterClock) pushes every clock in the bank
## forward: the time lock's works catch up WIND_DELAY later and it opens (a
## wound window), and closing time comes WIND_JUMP sooner. Once a heist.
##
## Host-authoritative: the host counts `elapsed` while the heist runs; `elapsed`,
## `offset` and `wound_at` are synced, and every peer works out the rest from
## the pure rules below (the wall clocks draw it).

const NetUtil := preload("res://scripts/net_util.gd")

## The clock's face at the start: 4:45 pm.
const START_MINUTES := 16 * 60 + 45
## Bank-time seconds when it's closing time (5:00) and night (5:04).
const OPEN_END := 720.0
const NIGHT := 960.0
## The time-lock schedules ("timelock" choice): {first, every, length} in bank
## seconds. 0: 45 s every 4 min; 1: 30 s every 3 min; 2: one 90 s window at minute 6.
const SCHEDULES := [
	{"first": 240.0, "every": 240.0, "length": 45.0},
	{"first": 180.0, "every": 180.0, "length": 30.0},
	{"first": 360.0, "every": 0.0, "length": 90.0},
]
## Winding the master clock: closing time comes this much sooner, and the time
## lock opens for WIND_WINDOW once its works catch up, WIND_DELAY later (#429:
## a pacing lever; it opened at once, and a crank of 8 s skipped minutes).
const WIND_JUMP := 180.0
const WIND_WINDOW := 45.0
const WIND_DELAY := 90.0

enum Phase { OPEN, CLOSING, NIGHT }

var heist: Node
## Which schedule (an index into `schedules`), from the layout.
var schedule := 0
## The level's schedule table: SCHEDULES, or the level's own (High Street's
## HSLayers.TIME_LOCKS, #621). Same size, so a layout's choice means the same.
var schedules: Array = SCHEDULES
## The wall clocks in every district (WorldSign faces showing the time).
var faces: Array[Node3D] = []
var _face_t := 0.0

# Synced
var elapsed := 0.0
var offset := 0.0
## Seconds into the heist the master clock was wound (-1: not yet).
var wound_at := -1.0


func _ready() -> void:
	NetUtil.add_sync(self, [".:elapsed", ".:offset", ".:wound_at"])


## Host and every peer: a fresh heist (Play again).
func reset() -> void:
	elapsed = 0.0
	offset = 0.0
	wound_at = -1.0


# --- Pure rules (unit-tested) -------------------------------------------------------

## The phase at bank-time `t` seconds.
static func phase_at(t: float) -> Phase:
	if t >= NIGHT:
		return Phase.NIGHT
	if t >= OPEN_END:
		return Phase.CLOSING
	return Phase.OPEN


## Is schedule `s`'s window open at bank-time `t` (in `table`)? Never at night.
static func scheduled_open(s: int, t: float, table: Array = SCHEDULES) -> bool:
	if t >= NIGHT or t < 0.0:
		return false
	var sch: Dictionary = table[clampi(s, 0, table.size() - 1)]
	var first: float = sch.first
	if t < first:
		return false
	var since := t - first
	if sch.every > 0.0:
		since = fmod(since, sch.every)
	return since < sch.length


## Bank-time seconds until schedule `s` next opens after `t` (INF: not before night).
static func next_window(s: int, t: float, table: Array = SCHEDULES) -> float:
	var sch: Dictionary = table[clampi(s, 0, table.size() - 1)]
	var start: float = sch.first
	while start < NIGHT:
		if start + sch.length > t:
			return maxf(0.0, start - t)
		if sch.every <= 0.0:
			break
		start += sch.every
	return INF


## "4:57" for bank-time `t` seconds (a 12-hour face). The spec's table: the
## first 12 minutes of a run are the bank's last 15 (4:45 to 5:00), then a
## minute is a minute (5:04 at minute 16).
static func dial_minutes(t: float) -> int:
	t = maxf(t, 0.0)
	var face_s := t * 15.0 / 12.0 if t < OPEN_END else 900.0 + (t - OPEN_END)
	return START_MINUTES + floori(face_s / 60.0 + 0.0001)


static func face(t: float) -> String:
	var minutes := dial_minutes(t)
	@warning_ignore("integer_division")
	var h := (minutes / 60) % 12
	return "%d:%02d" % [12 if h == 0 else h, minutes % 60]


# --- Every peer -----------------------------------------------------------------------

## Bank time now (seconds since 4:45, wound included).
func bank_time() -> float:
	return elapsed + offset


func phase() -> Phase:
	return phase_at(bank_time())


## Is the time lock's window open now (the schedule, or the master clock wound)?
func window_open() -> bool:
	if wound_open(wound_at, elapsed):
		return true
	return scheduled_open(schedule, bank_time(), schedules)


## Is the wound window open `now` (heist seconds), the clock wound at `at` (-1:
## not)? It opens WIND_DELAY after the winding, for WIND_WINDOW. Pure.
static func wound_open(at: float, now: float) -> bool:
	return at >= 0.0 and now - at >= WIND_DELAY and now - at < WIND_DELAY + WIND_WINDOW


## Seconds until the next window (0 while one is open; INF if none before night).
func seconds_to_window() -> float:
	if window_open():
		return 0.0
	var next := next_window(schedule, bank_time(), schedules)
	if wound_at >= 0.0 and elapsed - wound_at < WIND_DELAY:
		next = minf(next, WIND_DELAY - (elapsed - wound_at))  # the works catching up
	return next


func was_wound() -> bool:
	return wound_at >= 0.0


## What a wall clock says: the face, and the time lock's state on the second line.
func wall_text() -> String:
	var line := I18n.t("Time lock: open")
	if not window_open():
		var wait := seconds_to_window()
		line = I18n.t("Time lock: sealed for the night") if wait == INF else I18n.t("Time lock opens in %d s") % ceili(wait)
	return "%s\n%s" % [face(bank_time()), line]


# --- Host -----------------------------------------------------------------------------

## Host: wind the master clock (MasterClock). False if it was already wound.
func wind(by := 0) -> bool:
	if was_wound():
		return false
	wound_at = elapsed
	offset += WIND_JUMP
	print("[clock] master clock wound: %s, the time lock opens in %d s" % [face(bank_time()), int(WIND_DELAY)])
	if heist != null:
		heist.heist_event.emit("clock_wound", {"by": by})
	return true


## Every peer: redraw the wall clocks twice a second.
func _process(delta: float) -> void:
	_face_t -= delta
	if _face_t > 0.0 or faces.is_empty():
		return
	_face_t = 0.5
	var text := wall_text()
	for f in faces:
		f.text = text


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not heist.is_active():
		return
	var before := phase()
	elapsed += delta
	var now := phase()
	if now != before:
		print("[clock] %s: %s" % [face(bank_time()), Phase.keys()[now]])
		heist.heist_event.emit("bank_phase", {"phase": Phase.keys()[now].to_lower()})
