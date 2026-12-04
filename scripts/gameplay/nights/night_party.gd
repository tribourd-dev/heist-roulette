class_name NightParty
extends BankNight
## Bank night: the birthday party. A table with a cake and balloons on the
## mezzanine's west wing; the bank's three customers and the executive floor's
## guard are up there round it instead of at their usual posts (the hall has
## no customers, the offices upstairs no guard).
##
## - Balloons (BALLOONS: four at the party, two down in the hall): hold E for
##   POP_TIME, or hit one with a thrown item (HIT_RADIUS), and it goes BANG:
##   a noise of BANG_RADIUS that guards come to look at (a lure, anyone's),
##   and everyone idle within STARTLE_RADIUS turns to stare at it for
##   STARTLE_TIME. Each pops once a heist (`marks`); everyone hears it and the
##   event names who did it, so a saboteur's bang isn't free.
## - The cake (party_cake.gd): carryable, worth CAKE_VALUE. Pointless.
## Nothing is timed. Play again blows the balloons back up (marks cleared).

const CakeScript := preload("res://scripts/gameplay/nights/party_cake.gd")

const UP := Storey.HEIGHT
const CAKE_VALUE := 50
const POP_TIME := 0.4
const HIT_RADIUS := 0.6
const BANG_RADIUS := 12.0
const STARTLE_RADIUS := 7.0
const STARTLE_TIME := 4.0
const TABLE_AT := Vector3(-11.8, UP + 0.4, -6.0)
const TABLE_SIZE := Vector3(1.4, 0.8, 0.9)
## Unmirrored. Party: the table's ends, the bench, the railing. Hall: the end
## of the teller counter and the foot of the grand stair.
const BALLOONS: Array[Vector3] = [
	Vector3(-12.6, UP + 1.75, -6.0), Vector3(-11.0, UP + 1.9, -6.0), Vector3(-13.9, UP + 1.8, -4.0),
	Vector3(-9.2, UP + 1.7, -3.2), Vector3(-3.3, 1.9, -6.5), Vector3(2.0, 1.8, -0.5),
]
const COLORS: Array[Color] = [Color(0.9, 0.2, 0.25), Color(0.2, 0.55, 0.9), Color(0.95, 0.8, 0.2), Color(0.3, 0.75, 0.4)]
## Who's at the party and where they mill about (unmirrored).
const GUESTS := {
	"Customer1": [Vector3(-12.7, UP, -4.4), Vector3(-13.3, UP, -7.5)],
	"Customer2": [Vector3(-11.0, UP, -4.3), Vector3(-12.4, UP, -2.6)],
	"Customer4": [Vector3(-12.9, UP, -7.9), Vector3(-11.2, UP, -7.8)],
}
## The executive floor's guard keeps an eye on the party: down the railing side.
const GUARD := "GuardUpper"
const GUARD_BEAT: Array[Vector3] = [Vector3(-10.1, UP, -8.8), Vector3(-10.1, UP, -1.6)]

var balloons: Array[Area3D] = []
var cake: Node3D


func id() -> String:
	return "party"


func brief() -> String:
	return tr("TONIGHT: a staff birthday on the mezzanine — fewer eyes downstairs, and balloons go bang")


func setup() -> void:
	level._box(level._nav, "PartyTable", TABLE_AT, TABLE_SIZE, Color(0.85, 0.85, 0.9)).set_meta("no_batch", true)
	# A banner on a pole from the table (#574: it used to float over it).
	WorldSign.standing(level, "PartyBanner", tr("HAPPY BIRTHDAY"), m(TABLE_AT + Vector3(0, 1.6, 0)), TABLE_AT.y + TABLE_SIZE.y / 2.0, 0.0,
		40, Color(0.9, 0.2, 0.5), Color(1.0, 0.95, 0.98))
	cake = CakeScript.new()
	cake.name = "Cake"
	cake.heist = level.heist
	cake.value = CAKE_VALUE
	cake.kind = "cake"
	cake.light = true
	cake.position = m(TABLE_AT + Vector3(0, TABLE_SIZE.y / 2.0 + 0.25, 0))
	cake.set_meta("bonus", true)
	level.add_child(cake)
	level.bags.append(cake)
	balloons.clear()
	for i in BALLOONS.size():
		balloons.append(_add_balloon(i))
	for c in level.civilians:
		if GUESTS.has(str(c.name)):
			c.send_to(_points(GUESTS[str(c.name)]), true)
	for g in level.guards:
		if g.name == GUARD:
			g.waypoints = _points(GUARD_BEAT)
			g.position = g.waypoints[0]
			g.net_position = g.position
			g._home = g.position


func _points(from: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p: Vector3 in from:
		out.append(m(p))
	return out


func _add_balloon(i: int) -> Area3D:
	var b := Area3D.new()
	b.name = "Balloon%d" % i
	b.position = m(BALLOONS[i])
	b.collision_layer = 4  # "interactables"
	b.collision_mask = 0
	b.monitoring = false
	b.set_meta("interact_id", "balloon:%d" % i)
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.32
	shape.shape = sphere
	b.add_child(shape)
	var ball := SphereMesh.new()
	ball.radius = 0.26
	ball.height = 0.62
	mesh(b, ball, Vector3.ZERO, COLORS[i % COLORS.size()], 0.15)
	var string := BoxMesh.new()
	string.size = Vector3(0.015, 0.9, 0.015)
	mesh(b, string, Vector3(0, -0.76, 0), Color(0.9, 0.9, 0.9))
	level.add_child(b)
	return b


func tick(_delta: float) -> void:
	for item in heist().get_items():
		if not is_instance_valid(item) or not item.flying:
			continue
		for i in balloons.size():
			if not nights.is_marked(i) and balloons[i].global_position.distance_to(item.global_position) <= HIT_RADIUS:
				pop(i, int(item.thrown_by))


func show(_delta: float) -> void:
	for i in balloons.size():
		var gone := nights.is_marked(i)
		balloons[i].visible = not gone
		balloons[i].collision_layer = 0 if gone else 4


static func index_of(target: String) -> int:
	return target.substr(8).to_int() if target.begins_with("balloon:") and target.substr(8).is_valid_int() else -1


func offer(target: String, _peer: int) -> Dictionary:
	var i := index_of(target)
	if i < 0 or i >= balloons.size() or nights.is_marked(i):
		return {}
	return {"prompt": "Pop the balloon (BANG: guards come to look)", "time": POP_TIME}


func use(target: String, peer: int) -> void:
	pop(index_of(target), peer)


func target_position(target: String):
	var i := index_of(target)
	return balloons[i].global_position if i >= 0 and i < balloons.size() else null


## Host: balloon `i` bursts (`by` = who did it, 0 if nobody in particular).
func pop(i: int, by: int) -> void:
	if i < 0 or i >= balloons.size() or nights.is_marked(i):
		return
	var marks := nights.marks.duplicate()
	marks.append(i)
	nights.marks = marks
	var at := balloons[i].global_position - Vector3(0, 1.7, 0)  # the floor under it: storeys go by height
	print("[night] balloon %d popped by %d: BANG" % [i, by])
	heist().heist_event.emit("balloon_popped", {"by": by, "balloon": str(balloons[i].name)})
	heist().make_noise(at, BANG_RADIUS)
	for c in level.civilians:
		if is_instance_valid(c) and Storey.near(c.global_position, at, STARTLE_RADIUS):
			c.startle(at, STARTLE_TIME)
