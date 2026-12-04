class_name TargetLoad
extends CanvasLayer
## Building the target at the brake (#555). While the crew rides to the job
## (Ride), every peer holds only the van-only level (Level.build_ride): no
## freeze on a job-board pick, a tier change, Play again or joining. Between the
## driver's "Hold on to something!" and the arrival, at the brake's black, each
## peer shows this loading card, lets it draw, then builds the target in full
## (heist._swap_level -> Level.build). The build is synchronous, so the card is
## still while it runs; the freeze happens under it.
##
## The host arrives (starts CASING) once its own build is done and every
## connected player has acked the full build (heist.crew_loading), or after
## LOAD_WAIT seconds: a slow client then catches up like a late joiner.
##
## Everything else builds in full at once, as before: no ride (the tutorial,
## --one-more-thing), offline (unit tests), any state past STAGING (mid-heist
## joiners), start_heist without a brake (--start-heist, dev runs) and
## --dev-walk-run, which measures the target in STAGING.
##
## A child of the Ride (above its fade); the Ride asks it at the black.

## Seconds the host waits at the black for the crew's builds before arriving anyway.
const LOAD_WAIT := 20.0
## Frames the card is up before the build starts: it has to be drawn first.
const DRAW_FRAMES := 2

var ride: Node
var _card: ColorRect
var _title: Label
var _line: Label
var _frames := 0
var _waited := 0.0


## Pure: should a peer hold the full target now? `ride_on`: this session rides
## (Ride.enabled); `online`: in a session; `staging`; `due`: the brake has
## reached the black with the card drawn, or the van has arrived.
static func wants_full_for(ride_on: bool, online: bool, staging: bool, due: bool) -> bool:
	return not ride_on or not online or not staging or due


## Pure: may the host arrive? Its own target built, and the crew's builds
## acked (`loading`: players still building) or LOAD_WAIT gone by.
static func may_arrive(built: bool, loading: int, waited: float) -> bool:
	return built and (loading == 0 or waited >= LOAD_WAIT)


## Should this peer hold the full target now (heist._load_level, heist._process)?
static func wants_full(heist: Node) -> bool:
	var r = heist.get("_ride") if heist != null else null
	if r == null or Network.dev_walk_run:
		return true  # --dev-walk-run measures the target itself while in STAGING
	return wants_full_for(r.enabled(), Network.is_online(), heist.is_staging(), r.target_due())


func _ready() -> void:
	layer = 61  # above the ride's fade (60)
	_card = ColorRect.new()
	_card.color = Color(0.02, 0.02, 0.03, 1.0)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_card)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.anchor_left = 0.12  # a long name (the Head Office) wraps inside these margins
	box.anchor_right = 0.88
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	_card.add_child(box)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.add_theme_font_size_override("font_size", 40)
	box.add_child(_title)
	_line = Label.new()
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.add_theme_font_size_override("font_size", 22)
	_line.modulate = Color(1, 1, 1, 0.7)
	box.add_child(_line)
	_card.visible = false


## The card is up (at the black, until the arrival).
func showing() -> bool:
	return _card.visible


## Has the card been drawn (DRAW_FRAMES frames up), so the build may start?
func drawn() -> bool:
	return _card.visible and _frames >= DRAW_FRAMES


## Seconds the card has been up (the host's wait for the crew).
func waited() -> float:
	return _waited if _card.visible else 0.0


## Every peer, at the black: the card for `target` (its display name, translated here).
func show_for(target: String) -> void:
	if _card.visible:
		return
	_title.text = tr("Pulling up at %s") % tr(target)
	_line.text = tr("The driver is parking. Badly.")
	_card.visible = true
	_frames = 0
	_waited = 0.0


## The arrival (or a reset): the card goes; the ride's fade comes up on the target.
func hide_card() -> void:
	_card.visible = false
	_frames = 0
	_waited = 0.0


## One frame with the card up (the Ride's tick).
func step(delta: float) -> void:
	if _card.visible:
		_frames += 1
		_waited += delta
