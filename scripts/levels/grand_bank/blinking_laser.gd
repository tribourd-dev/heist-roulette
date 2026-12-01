class_name BlinkingLaser
extends LaserGrid
## The cart hatch's blinking laser (Grand Bank layer 4's crawl; stage 2,
## #352): a LaserGrid whose beams are only lit ON_TIME of every ON_TIME +
## OFF_TIME seconds of the bank's clock (BankClock, synced, so every peer sees
## the same blink). Time the crawl through the dark half. Armed (is_live) it
## hums all the time, lit or not; only lit beams trip the alarm.

const ON_TIME := 2.0
const OFF_TIME := 2.5

var clock: BankClock


## Is the blink in its lit half at `t` seconds? Pure.
static func lit_at(t: float) -> bool:
	return fmod(maxf(t, 0.0), ON_TIME + OFF_TIME) < ON_TIME


## Armed and in its lit half.
func lit() -> bool:
	return is_live() and (clock == null or lit_at(clock.elapsed))


func _process(_delta: float) -> void:
	var on := lit()
	for b in _beams:
		b.visible = on


func _physics_process(_delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not lit() or heist.is_alarm():
		return
	for p: Node3D in heist.get_visible_players():
		if Storey.in_area(area, p.global_position + Vector3(0, 0.5, 0)):
			heist.heist_event.emit("lasers_tripped", {"by": p.name.to_int()})
			heist.raise_alarm(ALARM_TEXT, p.name.to_int())
			return
