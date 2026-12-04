extends RefCounted
## The pavilion room (PAV, first floor, over the front steps; vault routes
## #484, spec section 3a): the lookout. A crew member standing at the window
## (within SPOT_RADIUS of the room's spot) watches the street, and the whole
## crew's HUD banner gets what he sees:
## - in the alarm, the police coming, LOOKOUT_LEAD seconds before anyone would
##   otherwise know ("Lookout: police in 52 s!"), from WARN_AT seconds out;
## - on the delivery night, the armoured car coming, CAR_LEAD seconds before
##   the bay's roller door goes up (GBNightArmouredCar).
## It costs a player standing still at a window. The line is computed from the
## clock, so a saboteur lookout can't fake it.
##
## Host: who the lookout is (`lookout_by`, synced) and the car's countdown
## (`car_in`, synced: the night's timing is the host's); every peer formats the
## lines from those and the heist's synced police timer.

const SPOT_RADIUS := 1.5
const CHECK_HZ := 4.0
const POLICE_WARN := 30.0
const LOOKOUT_LEAD := 30.0
## The lookout's police line shows from this many seconds out.
const WARN_AT := POLICE_WARN + LOOKOUT_LEAD
const CAR_LEAD := 30.0


## Seconds out the police line shows from, with or without a lookout (0: never). Pure.
static func police_warn_at(lookout: bool) -> float:
	return WARN_AT if lookout else 0.0


## The window, its lookout, and the banner lines.
class Lookout:
	extends Node3D

	const NetUtil := preload("res://scripts/net_util.gd")

	var lvl: GrandBankLevel
	var heist: Node
	## The window spot (level space, mirrored).
	var spot := Vector3.ZERO
	var _acc := 0.0

	# Synced
	var lookout_by := 0
	## Seconds until the armoured car's door goes up (-1: not coming, or nobody's looking).
	var car_in := -1.0

	func _ready() -> void:
		add_to_group("gb_banner_lines")
		NetUtil.add_sync(self, [".:lookout_by", ".:car_in"])
		if heist != null:
			heist.heist_started.connect(reset)

	func reset() -> void:
		lookout_by = 0
		car_in = -1.0

	func _physics_process(delta: float) -> void:
		if heist == null or not multiplayer.is_server():
			return
		_acc += delta
		if _acc < 1.0 / CHECK_HZ:
			return
		_acc = 0.0
		step()

	## Host: who's at the window, and how far off the car is (public for tests).
	func step() -> void:
		if not heist.is_active():
			reset()
			return
		var who := 0
		if lookout_by != 0:
			var p: Node3D = heist.get_player(lookout_by)
			if p != null and Storey.near(p.global_position, spot, SPOT_RADIUS):
				who = lookout_by  # the same lookout stays
		if who == 0:
			for p: Node3D in heist.get_players():
				if Storey.near(p.global_position, spot, SPOT_RADIUS) and heist.can_act(p.name.to_int()):
					who = p.name.to_int()
					break
		lookout_by = who
		car_in = _car_in() if who != 0 else -1.0

	## Host: seconds until the delivery night's roller door goes up, or -1.
	func _car_in() -> float:
		var nights = heist.get_nights() if heist.has_method("get_nights") else null
		if nights == null or nights.night == null or nights.night.id() != "armoured_car":
			return -1.0
		if nights.stage != BankNights.Stage.WAIT and nights.stage != BankNights.Stage.WARN:
			return -1.0
		var left: float = nights.night.fire_at - heist.heist_seconds
		return left if left > 0.0 else -1.0

	## Every peer: the lookout's lines for the HUD banner (the whole crew's).
	func banner_lines(_peer: int) -> PackedStringArray:
		var out := PackedStringArray()
		if lookout_by == 0 or heist == null or not heist.is_active():
			return out
		var left: float = heist.time_left
		if heist.is_alarm() and left > 0.0 and left <= WARN_AT:
			out.append(I18n.t("Lookout: police in %d s!") % ceili(left))
		elif car_in > 0.0 and car_in <= CAR_LEAD:
			out.append(I18n.t("Lookout: the armoured car is coming, the bay door opens in %d s") % ceili(car_in))
		return out


static func build(lvl: GrandBankLevel) -> void:
	var node := Lookout.new()
	node.name = "PavLookout"
	node.lvl = lvl
	node.heist = lvl.heist
	node.spot = GBRoomRoles.spot(lvl, "PAV")
	lvl.add_child(node, true)
	var l := Label3D.new()
	l.name = "LookoutTag"
	l.text = I18n.t("LOOKOUT")
	l.font_size = 22
	l.outline_size = 8
	l.modulate = Color(1, 0.92, 0.6)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = node.spot + Vector3(0, 2.2, 0)
	l.visibility_range_end = 12.0
	node.add_child(l, true)
