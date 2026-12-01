class_name BlinkingLaser
extends LaserGrid
## The cart hatch's blinking laser (Grand Bank layer 4's crawl; stage 2,
## #352): a LaserGrid that is only live ON_TIME of every ON_TIME + OFF_TIME
## seconds of the bank's clock (BankClock, synced, so every peer sees the same
## blink). Time the crawl through the dark half.

const ON_TIME := 2.0
const OFF_TIME := 2.5

var clock: BankClock


## Is the blink in its lit half at `t` seconds? Pure.
static func lit_at(t: float) -> bool:
	return fmod(maxf(t, 0.0), ON_TIME + OFF_TIME) < ON_TIME


func is_live() -> bool:
	return super.is_live() and (clock == null or lit_at(clock.elapsed))
