extends RefCounted
## The staff lockers (LOK, ground floor; vault routes #474, spec section 3a):
## twelve locker doors on the four locker banks along the back wall, numbered 1
## to 12 left to right. One (`badge_locker` choice k: locker k+1) has a staff
## badge in it, key `badge`, which cycles the man-trap. Opening a locker: 2 s
## and a clang of 4 m; the rest hold gym socks. With the break room's rota
## (note `locker_no`) the right locker says so in its prompt, so the crew opens
## one locker instead of twelve.
##
## The saboteur can clang lockers on purpose; with the rota there's no reason to.

const OPEN_TIME := 2.0
const CLANG := 4.0
const COUNT := 12
## The four locker banks' centres (GBDressing, 2 m wide each), three doors per bank.
const BANKS: Array[float] = [-6.6, -4.4, 4.4, 6.6]
const DOOR_Z := -47.31
const DOOR := Vector3(0.6, 1.8, 0.06)


## A locker door: its number, and whether the badge is behind it.
class LockerDoor:
	extends GBRoomSpot

	var number := 0
	var badge := false

	func _offer(peer: int) -> Dictionary:
		if searched or lvl == null or not badge or not lvl.keyring.has_note("locker_no"):
			return super._offer(peer)
		return {"prompt": I18n.t("Locker %d: the rota said this one") % number, "time": use_time}


## Locker `i`'s door centre (0-based, left to right), unmirrored.
static func door_at(i: int) -> Vector3:
	@warning_ignore("integer_division")
	var bank := BANKS[i / 3]
	return Vector3(bank + (i % 3 - 1) * 0.66, 0.95, DOOR_Z)


static func build(lvl: GrandBankLevel) -> void:
	var badge := lvl.choice("badge_locker", GBRoomRoles.CHOICES.badge_locker)
	for i in COUNT:
		var n := i + 1
		var s := GBRoomSpot.add(lvl, LockerDoor.new(), "lok_locker_%d" % n, "Locker%d" % n, door_at(i), DOOR,
			Color(0.36, 0.42, 0.5)) as LockerDoor
		s.number = n
		s.action_text = I18n.t("Open locker %d") % n
		s.use_time = OPEN_TIME
		s.noise = CLANG
		if i == badge:
			s.badge = true
			s.key_id = "badge"
			s.after_text = I18n.t("Locker %d: empty now") % n
		else:
			s.after_text = I18n.t("Gym socks")
		WorldSign.flat(s, "Number", str(n), Vector3(0, 0.6, DOOR.z / 2.0), 0.0, 28, Color(0.1, 0.1, 0.1), Color(0.85, 0.85, 0.8))  # a number plate (i18n-ignore: node name)


## The scripted route run (--dev-vault-route-run): the rota's locker if the crew
## read it, otherwise one locker after another until the badge turns up.
static func drive(run, _step: Dictionary) -> void:
	var lvl: GrandBankLevel = run._lvl()
	var badge := lvl.choice("badge_locker", GBRoomRoles.CHOICES.badge_locker) + 1
	if lvl.keyring.has_note("locker_no"):
		await GBRoomSpot.drive_use(run, "lok_locker_%d" % badge, "LOK")
		return
	for n in range(1, COUNT + 1):
		if lvl.keyring.has_key("badge"):
			return
		await GBRoomSpot.drive_use(run, "lok_locker_%d" % n, "LOK")
