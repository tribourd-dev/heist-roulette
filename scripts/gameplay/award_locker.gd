class_name AwardLocker
extends Node
## Earned cosmetics (#443): records the local player's crew award when the
## results arrive. Lives in main.tscn, outside any level.
##
## Every peer does this for itself only: when the reveal comes (Roles), it looks
## up its own award in it, counts the win in its own profile (AwardRewards has
## the rules) and, the first time, tells the results screen what was unlocked.
## Nobody records an award for anyone else, and nothing is sent.
##
## `--dev-award=ID`: pretend our award at the next results was ID.

## The last result of AwardRewards.record() here ({} if the last reveal gave us no award).
var last := {}


func _ready() -> void:
	add_to_group("award_locker")
	_attach.call_deferred()


func _attach() -> void:
	var roles := get_tree().get_first_node_in_group("roles")
	if roles:
		roles.reveal_received.connect(_on_reveal)


## The award this peer records for `reveal`: its own, unless the dev flag forces
## one; none in the training warehouse (the bots would hand them out). Pure.
static func award_to_record(reveal: Dictionary, peer: int, level_id: String, forced := "") -> String:
	if level_id == "training":
		return ""
	if forced != "":
		return forced if AwardRewards.items().has(forced) else ""
	return AwardRewards.award_in(reveal, peer)


func _on_reveal(reveal: Dictionary) -> void:
	var level := get_tree().get_first_node_in_group("heist")
	var level_id := str(level.get("level_id")) if level != null else ""
	var forced: String = Network.parse_dev_args(OS.get_cmdline_user_args()).dev_award
	var award := award_to_record(reveal, multiplayer.get_unique_id(), level_id, forced)
	last = AwardRewards.record(Profile.data, award) if award != "" else {}
	if last.is_empty():
		return
	Profile.save_profile()
	Profile.changed.emit()
	if Network.dev_log_positions:
		print("[awards] won %s (x%d) %s %s: %s" % [last.award, last.count, last.slot, last.item,
			"unlocked" if last.unlocked else "already unlocked"])  # i18n-ignore (debug output)
	get_tree().call_group("results_screen", "set_award_unlock", AwardRewards.unlocked_line(last))
