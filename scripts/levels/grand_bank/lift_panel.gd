class_name LiftPanel
extends Obstacle
## A loot lift's panel at one of its stops (Grand Bank stage 2, #352; LootLift:
## the cash hoist and the dumbwaiter). What it offers, in order:
## - carrying a bag and the lift is here with room: put it in;
## - the lift is here: send it on (LootLift.send_to);
## - the lift is elsewhere: call it here.
## Anyone can do any of these, from any stop: the saboteur too.

const USE_TIME := 0.8

var lift: LootLift
## Which of the lift's stops this panel is at.
var stop := 0


func _offer(peer: int) -> Dictionary:
	if lift == null:
		return {}
	if lift.moving:
		return {"prompt": I18n.t("The %s is on its way") % lift.label, "time": 0.0, "info_only": true}
	var here := lift.at_stop() == stop
	var bag = heist.carried_bag(peer)
	if here and bag != null:
		if bag.get("kind") == "gold" and not lift.physical:
			if lift.lift_name != "dumbwaiter":  # High Street's old coal hoist (#830)
				return {"prompt": I18n.t("A gold bar is too heavy for the %s") % lift.label, "time": 0.0, "info_only": true}
			return {"prompt": "A gold bar is too heavy for the dumbwaiter", "time": 0.0, "info_only": true}
		if bag.get("bonus"):  # the Founder's Statue
			return {"prompt": "Not that: carry it out yourself", "time": 0.0, "info_only": true}
		if not lift.has_room():
			return {"prompt": I18n.t("The %s is full") % lift.label, "time": 0.0, "info_only": true}
		return {"prompt": I18n.t("Put it in the %s") % lift.label, "time": USE_TIME}
	if here:
		var to := LootLift.send_to(stop, lift.stops.size(), lift.home_stop)
		return {"prompt": I18n.t("Send the %s to %s") % [lift.label, I18n.t(lift.stop_names[to])], "time": USE_TIME,
			"hint": "It carries loot, not people"}
	return {"prompt": I18n.t("Call the %s") % lift.label, "time": USE_TIME}


func _use(peer: int) -> void:
	if lift == null or lift.moving:
		return
	var here := lift.at_stop() == stop
	var bag = heist.carried_bag(peer)
	if here and bag != null:
		if not (bag.get("kind") == "gold" and not lift.physical):
			lift.put_in(bag, stop, peer)
		return
	var to := LootLift.send_to(stop, lift.stops.size(), lift.home_stop) if here else stop
	var why := lift.go(to, peer)
	if why == "aboard":
		print("[heist] the %s won't go with someone on it" % lift.lift_name)
		heist.heist_event.emit("lift_refused", {"by": peer, "lift": lift.lift_name})


## A panel: always solid, never "opens".
func _process(_delta: float) -> void:
	collision_layer = 1
