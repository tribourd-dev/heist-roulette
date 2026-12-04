class_name VaultDial
extends Safe
## The vault door's combination dial (Grand Bank layer 5, the "dial" lock;
## stage 2, #352): a safe cracked by ear (SafeEar: listen, catch the tumblers,
## the crew keeps quiet). Cracked, it unlocks the door (GBVaultDoor); the wheel
## still has to be turned.
##
## The crew's notebook helps (vault routes, #471): each digit of the
## combination they found (the VPs' desks, the Founder's plaque) pre-sets one
## tumbler, and the maker's manual (the reading room) one more. With all three
## digits there's nothing to listen for: "Dial in the combination", 3 s, no
## noise rules.

const DIGITS: Array[String] = ["digit_1", "digit_2", "digit_3"]
const DIAL_IN_TIME := 3.0

var door: GBVaultDoor


## Tumblers still to catch by ear, given the crew's notes: 3 minus each known
## digit, minus 1 for the maker's manual, never below 0. Pure.
static func tumblers_needed(notes: PackedStringArray) -> int:
	var n := SafeEar.TUMBLERS
	for d in DIGITS:
		if d in notes:
			n -= 1
	if "dial_manual" in notes:
		n -= 1
	return maxi(n, 0)


## Tumblers the notebook sets before anyone listens.
func preset() -> int:
	return SafeEar.TUMBLERS - tumblers_needed(_notes())


func _offer(peer: int) -> Dictionary:
	if tumblers_needed(_notes()) == 0:
		return {"prompt": I18n.t("Dial in the combination"), "time": DIAL_IN_TIME}
	var out := super._offer(peer)
	var known := preset()
	if known > 0 and not out.get("info_only", false):
		out.merge({"hint": I18n.t("Your notebook sets %d of 3 tumblers") % known}, true)
	return out


func _use(peer: int) -> void:
	if tumblers_needed(_notes()) == 0:
		print("[heist] the vault dial dialled in from the notebook")
		cracked(peer)
		return
	super._use(peer)


func cracked(by: int) -> void:
	if open:
		return
	super.cracked(by)
	if door != null:
		door.unlock("dial", by)


## The branch manager (stage 3) knows the combination.
func open_by_keyholder(by: int) -> void:
	super.open_by_keyholder(by)
	if door != null:
		door.unlock("keyholder", by)


## Listening starts with the notebook's tumblers already set (kept if more were caught by ear).
@rpc("any_peer", "call_local", "reliable")
func request_action_start(kind: String, target_id: int) -> void:
	super.request_action_start(kind, target_id)
	var ear := _ear()
	if not multiplayer.is_server() or ear == null or not ear._state.has(interact_id):
		return
	var st: Dictionary = ear._state[interact_id]
	st.set = maxi(int(st.set), mini(preset(), SafeEar.TUMBLERS - 1))
	ear._publish()


func _notes() -> PackedStringArray:
	var lvl: Node = heist.level if heist != null else null
	var ring = lvl.get("keyring") if lvl != null else null
	return ring.notes if ring is GBKeyring else PackedStringArray()
