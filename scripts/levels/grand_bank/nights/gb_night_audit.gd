class_name GBNightAudit
extends GBNight
## Grand Bank night: the audit. From minute 4 to minute 6 (OPEN_AT, OPEN_FOR)
## the vault door stands open for the auditors: layer 5 is free for anyone who
## gets that far in time. The cost: the vault clerk (counting the cash) and the
## lower floor's rover guard are inside the vault while it's open, and leave
## when it shuts. The door shuts again only once nobody's in the vault or in
## its swing (and it has its inside release anyway); opened by the crew's own
## means meanwhile, it stays open.

const OPEN_AT := 240.0
const OPEN_FOR := 120.0
const CLERK := "VaultClerk"
const GUARD := "GuardRover"
## The vault and the door's swing (unmirrored, level space).
const VAULT := AABB(Vector3(-8, -7.6, -27.5), Vector3(16, 3.4, 19.5))
const CLERK_AT: Array[Vector3] = [Vector3(3.5, -7.4, -16.5), Vector3(-3.5, -7.4, -16.5)]
const GUARD_AT: Array[Vector3] = [Vector3(-5.0, -7.4, -13.5), Vector3(5.0, -7.4, -13.5)]

var _guard_route: Array[Vector3] = []
var _guard_was := Vector3.ZERO
var _clerk_was := Vector3.ZERO
var _clerk_wander: Array[Vector3] = []
var _closing := false


func id() -> String:
	return "audit"


func brief() -> String:
	return tr("TONIGHT: the audit — the vault door stands open from minute 4 to 6, with an auditor and a guard inside")


func duration() -> float:
	return OPEN_FOR


func start(_rng: RandomNumberGenerator) -> void:
	fire_at = OPEN_AT
	_closing = false
	print("[night] the auditors open the vault at %d s" % int(fire_at))


func tick(delta: float) -> void:
	tick_timeline(delta)
	if _closing:
		_try_close()


func begin() -> bool:
	var door := gb().vault_door
	if door == null or door.open or heist().is_alarm():
		return false
	door.open = true
	door.how = "audit"
	var g := guard_named(GUARD)
	if g != null and not g.is_out() and not g.off_duty:
		_guard_was = g.position
		_guard_route = repost(g, GUARD_AT, true)
	var c := civilian_named(CLERK)
	if c != null and not c.is_out():
		_clerk_was = c.position
		_clerk_wander.assign(c.wander)
		var w: Array[Vector3] = [m(CLERK_AT[0]), m(CLERK_AT[1])]
		c.position = w[0]
		c.wander = w
	heist().heist_event.emit("night_audit_open", {})
	print("[night] audit: the vault door stands open for %d s" % int(OPEN_FOR))
	return true


func end() -> void:
	_closing = true
	_try_close()


## Host: shut the door once nobody's in the vault or its swing; the auditors leave.
func _try_close() -> void:
	var door := gb().vault_door
	if door == null or door.how != "audit":
		_closing = false
		_send_back()
		return
	if player_in(mbox(VAULT)):
		return
	door.open = false
	door.how = ""
	_closing = false
	_send_back()
	heist().heist_event.emit("night_audit_shut", {})
	print("[night] audit over: the vault door shuts")


func _send_back() -> void:
	var g := guard_named(GUARD)
	if g != null and not _guard_route.is_empty():
		if not g.is_out():
			g.position = _guard_was
			g.net_position = _guard_was
		restore(g, _guard_route)
		g._home = _guard_route[0]
		_guard_route = []
	var c := civilian_named(CLERK)
	if c != null and not _clerk_wander.is_empty():
		if not c.is_out():
			c.position = _clerk_was
		c.wander = _clerk_wander
		_clerk_wander = []


func cleanup() -> void:
	fire_at = -1.0
	_closing = false
	_send_back()


func banner() -> String:
	if not is_on():
		return ""
	return tr("AUDIT — the vault door is open (%d s)") % ceili(nights.left)
