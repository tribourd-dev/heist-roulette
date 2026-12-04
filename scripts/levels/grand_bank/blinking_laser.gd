class_name BlinkingLaser
extends LaserGrid
## The cart hatch's blinking laser (Grand Bank layer 4's crawl; stage 2,
## #352): a LaserGrid whose beams are only lit ON_TIME of every ON_TIME +
## OFF_TIME seconds of the bank's clock (BankClock, synced, so every peer sees
## the same blink). Time the crawl through the dark half. Armed (is_live) it
## hums all the time, lit or not; only lit beams trip the alarm.
##
## A lever can switch it off for a while (vault routes, #463: GBLever.lasers_off,
## the laser switch and the breaker): `off_left` seconds, synced, never stacking.

const NetUtil := preload("res://scripts/net_util.gd")
const ON_TIME := 2.0
const OFF_TIME := 2.5

var clock: BankClock

# Synced
## Seconds the beams stay dark whatever the blink (a lever's blackout).
var off_left := 0.0


func _ready() -> void:
	super._ready()
	NetUtil.add_sync(self, [".:off_left"])


## Is the blink in its lit half at `t` seconds? Pure.
static func lit_at(t: float) -> bool:
	return fmod(maxf(t, 0.0), ON_TIME + OFF_TIME) < ON_TIME


## Armed, not switched off, and in its lit half.
func lit() -> bool:
	return is_live() and off_left <= 0.0 and (clock == null or lit_at(clock.elapsed))


## Host: dark for `seconds` (a second blackout extends to the later end, never adds).
func switch_off(seconds: float) -> void:
	off_left = maxf(off_left, seconds)


func _process(_delta: float) -> void:
	var on := lit()
	for b in _beams:
		b.visible = on


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server():
		return
	if off_left > 0.0:
		off_left = maxf(0.0, off_left - delta)
	if not lit() or heist.is_alarm():
		return
	for p: Node3D in heist.get_visible_players():
		if Storey.in_area(area, p.global_position + Vector3(0, 0.5, 0)):
			heist.heist_event.emit("lasers_tripped", {"by": p.name.to_int()})
			heist.raise_alarm(ALARM_TEXT, p.name.to_int())
			return
