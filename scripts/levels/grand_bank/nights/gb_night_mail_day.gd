class_name GBNightMailDay
extends GBNight
## Grand Bank night: mail day. The Royal-ish Mail's van is parked in the west
## alley by the mail cage, its driver's key card on the dashboard: lift it (a
## short hold at the cab) and the crew has a staff badge (GBKeyring "badge":
## the man-trap cycles for it). At minute 10 (EMPTY_AT) the van empties the
## mail cage and drives off: any loot the crew stashed in the cage goes back
## where it came from ("return to sender"). Don't stash there tonight.

const EMPTY_AT := 600.0
## The banner's warning before the van empties the cage (s).
const WARN := 60.0
const TAKE_TIME := 1.5
const TARGET := "mail_van_card"
## The van (unmirrored): at the kerb by the alley's mouth (the alley itself is a
## lane and the scaffolding's), its cab towards the alley.
const VAN_AT := Vector3(-38.5, 1.1, 1.6)
const VAN_SIZE := Vector3(4.6, 2.2, 1.6)
const CAB_AT := Vector3(-35.9, 1.2, 1.6)
## The mail cage (unmirrored, level space): MailConveyor.CAGE and round it.
const CAGE_BOX := AABB(Vector3(-30.0, -0.3, -35.3), Vector3(1.9, 1.8, 2.6))

var cab: Area3D


func id() -> String:
	return "mail_day"


func brief() -> String:
	return tr("TONIGHT: mail day — the van empties the mail cage at minute 10 (its driver's key card is on the dashboard)")


func setup() -> void:
	var van := solid("MailVan", VAN_AT, VAN_SIZE, Color(0.75, 0.12, 0.1))
	label(van, tr("MAIL"), Vector3(0, 1.4, 0), Color(1, 0.85, 0.2))
	cab = Area3D.new()
	cab.name = "MailVanCab"
	cab.position = m(CAB_AT)
	cab.collision_layer = 4  # interactables
	cab.collision_mask = 0
	cab.monitoring = false
	cab.set_meta("interact_id", TARGET)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 0.6, 0.6)
	shape.shape = box
	cab.add_child(shape)
	level.add_child(cab, true)
	mesh(cab, _card(), Vector3.ZERO, Color(0.95, 0.95, 0.9))


## The synced timeline (BankNight): WARN for the last minute (the banner reads
## `nights.left` on every peer; `heist_seconds` only counts on the host), then
## begin() empties the cage and it's over.
func start(_rng: RandomNumberGenerator) -> void:
	fire_at = EMPTY_AT
	print("[night] the mail van empties the cage at %d s" % int(EMPTY_AT))


func tick(delta: float) -> void:
	tick_timeline(delta)


func warn_time() -> float:
	return WARN


func begin() -> bool:
	empty_cage()
	return false  # straight to OVER: the van has gone


## Host: whatever lies in the mail cage goes back where it was found. Returns
## how many. Loot that started locked away (a deposit box's cash, the ATM's,
## the chandelier's crystals, a bar passed out through the bullion cage) has its
## home inside a cabinet, up in the air or behind bars, so the van leaves it in
## the cage ("not known at this address"; QA, gb-grand).
func empty_cage() -> int:
	var box := mbox(CAGE_BOX)
	var n := 0
	for b in level.bags:
		if is_instance_valid(b) and b.carried_by == 0 and not b.get("secured") and not b.get("starts_locked") and box.has_point(b.global_position):
			b.position = b.home
			n += 1
	print("[night] mail day: the van empties the cage (%d returned to sender)" % n)
	heist().heist_event.emit("night_mail_emptied", {"bags": n})
	return n


func offer(target: String, _peer: int) -> Dictionary:
	if target != TARGET or 0 in nights.marks:
		return {}
	return {"prompt": tr("Lift the driver's key card"), "time": TAKE_TIME}


func use(target: String, peer: int) -> void:
	if target != TARGET or 0 in nights.marks:
		return
	var marks := nights.marks
	marks.append(0)
	nights.marks = marks
	if gb().keyring != null:
		gb().keyring.give("badge", peer)
	heist().heist_event.emit("key_frisked", {"by": peer, "key": "badge", "from": "MailVan"})


func target_position(target: String):
	return cab.global_position if target == TARGET and is_instance_valid(cab) else null


func show(_delta: float) -> void:
	if is_instance_valid(cab):
		cab.visible = not nights.is_marked(0)


func cleanup() -> void:
	fire_at = -1.0


func banner() -> String:
	if nights.stage != BankNights.Stage.WARN:
		return ""
	return tr("MAIL DAY — the van empties the mail cage in %d s") % ceili(nights.left)


static func _card() -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(0.12, 0.02, 0.08)
	return b
