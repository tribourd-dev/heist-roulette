class_name KeyHook
extends Obstacle
## A key or badge lying somewhere on the Grand Bank (stage 2, #352): a hook
## on the wall, a desk drawer, a cabinet. Hold E to take it onto the crew's
## keyring (GBKeyring); then it's gone from here. The level sets `key_id` and
## `keyring`. Play again puts it back (Obstacle.reset).

const TAKE_TIME := 1.0

var key_id := ""
var keyring: GBKeyring


func _offer(_peer: int) -> Dictionary:
	if keyring == null:
		return {}
	return {"prompt": I18n.t("Take %s") % GBKeyring.name_of(key_id), "time": TAKE_TIME}


func _use(peer: int) -> void:
	if keyring != null and keyring.give(key_id, peer):
		how = "taken"
		_open()
