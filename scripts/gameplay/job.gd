class_name Job
extends Node
## The job (#227, docs/superpowers/specs/2026-11-29-the-job-design.md): one
## public main objective per real heist, picked from the layout seed when the
## level is built, so every peer gets the same one and the brief can name it
## at staging. Each level lists four (Level.jobs()); each sends the crew
## somewhere they'd otherwise skip. A child of heist.gd.
##
## Kinds: "item" (a job bag to secure), "frisk" (a job bag frisked off a guard),
## "case" (the marked display case's bag), "crate" (one of the loaded truck's
## crates) and "action" (hold E at a place).

const NetUtil := preload("res://scripts/net_util.gd")
## Seconds of holding E for an action job.
const ACTION_TIME := 3.0
const ACTION_RANGE := 3.5
## Where a frisk job's item waits, out of sight, until the guard is frisked.
const HIDDEN := Vector3(0, -20, 0)

var heist: Node
## The picked job ({} = none: training, the tutorial). Same on every peer.
var current := {}

## The job bag for item-like jobs (null for actions, or before it exists).
var bag: Node3D

# Synced
var done := false
var lost := false


func _ready() -> void:
	add_to_group("interaction_providers")  # action jobs: hold E at the spot
	NetUtil.add_sync(self, [".:done", ".:lost"])


# --- Pure rules (unit-tested) -------------------------------------------------------

## Which of `count` jobs a layout gets: the first on seed 0, otherwise from the seed.
static func pick_index(layout_seed: int, count: int) -> int:
	if count <= 0:
		return -1
	if layout_seed == 0:
		return 0
	return absi(hash(layout_seed)) % count


# --- Every peer ---------------------------------------------------------------------

## The level was just built from `layout_seed`: pick its job.
func setup(level: Node, layout_seed: int) -> void:
	done = false
	lost = false
	current = {}
	bag = null
	if level == null or not level.has_method("jobs"):
		return
	var jobs: Array[Dictionary] = level.jobs()
	var i := pick_index(layout_seed, jobs.size())
	if i >= 0:
		setup_index(level, i)


## Set the job to `level`'s job number `i` (setup's pick; tests force one).
func setup_index(level: Node, i: int) -> void:
	done = false
	lost = false
	if bag != null and is_instance_valid(bag) and bag.name == "JobItem":
		level.bags.erase(bag)
		for o in level.obstacles.values():
			if o.get("locked_bags") is Array:
				o.locked_bags.erase(bag)  # it was behind an obstacle ("locked_by")
		bag.free()
	bag = null
	var old := level.get_node_or_null("JobSpot")
	if old:
		old.free()
	current = level.jobs()[i]
	match current.kind:
		"item":
			bag = _spawn_bag(level, current.pos)
			# Behind an obstacle (the Grand Bank's bond plate, in the bullion cage):
			# locked until it opens, like the loot in a safe.
			var by = level.obstacles.get(current.get("locked_by", ""))
			if by != null and by.get("locked_bags") is Array:
				bag.starts_locked = true
				bag.locked = not by.open
				by.locked_bags.append(bag)
		"frisk":
			bag = _spawn_bag(level, HIDDEN)
			bag.starts_locked = true
			bag.locked = true
		"case":
			var case = level.obstacles.get(current.case)
			if case:
				case.mark_job()
				bag = case.locked_bags[0]
				bag.mark_job()
		"crate":
			bag = level.find_child(current.crate, true, false)
			if bag:
				bag.mark_job()
		"action":
			_spawn_spot(level, current.pos)


## A job bag in `level` at `pos` (already mirrored), built the same way on every peer.
func _spawn_bag(level: Node, pos: Vector3) -> Node3D:
	var b = level.LootScript.new()
	b.name = "JobItem"
	b.heist = heist
	b.value = int(current.get("value", 0))
	b.kind = "job"
	b.light = bool(current.get("light", true))
	b.job = true
	b.position = pos
	level.add_child(b)
	level.bags.append(b)
	return b


## The thing to hold E on for an action job (a small box the interact ray finds).
func _spawn_spot(level: Node, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "JobSpot"
	body.collision_layer = 4  # "interactables": the player's interact ray finds it
	body.collision_mask = 0
	body.set_meta("interact_id", "job")
	body.position = pos + Vector3(0, 1.1, 0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 0.4, 0.5)
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box.size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0.8, 0.2)
	bm.material = mat
	mesh.mesh = bm
	body.add_child(mesh)
	level.add_child(body)


## Host: the frisk job's guard was frisked: drop the item at his feet.
func drop_frisk_item(guard: Node3D, by := 0) -> void:
	if bag == null or not multiplayer.is_server() or current.get("kind", "") != "frisk":
		return
	bag.locked = false
	bag.global_position = guard.global_position + Vector3(0.4, 0.25, 0.4)
	bag.home = bag.position  # lost over an edge, it comes back here, not under the floor
	print("[heist] frisked the job's item off %s" % guard.name)
	heist.heist_event.emit("job_frisked", {"by": by, "guard": str(guard.name)})


## Has the frisk job's guard been frisked yet? (Synced through the bag.)
func frisked() -> bool:
	return bag != null and not bag.locked


# --- Interaction provider: action jobs ----------------------------------------------

func get_interaction(target: String, peer: int) -> Dictionary:
	if target != "job" or current.get("kind", "") != "action" or done or heist == null \
			or not heist.is_active() or not heist.can_act(peer):
		return {}
	var p: Node3D = heist.get_player(peer)
	if p == null or not Storey.near(p.global_position, current.pos, ACTION_RANGE):
		return {}
	return {"prompt": current.action, "time": ACTION_TIME}  # each action job names its own prompt


@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = multiplayer.get_unique_id()
	var info := get_interaction(target, sender)
	if info.is_empty() or not heist.hold_ok(sender, target, float(info.get("time", 0.0))):
		return  # nothing to do, or the hold wasn't really held (K15)
	mark_done(sender)


func reset() -> void:
	done = false
	lost = false
	if bag != null and is_instance_valid(bag) and current.get("kind", "") == "frisk":
		bag.home = HIDDEN  # hidden again until the guard is frisked


## Host: the job is done (`by` secured its item or finished its action).
func mark_done(by: int) -> void:
	if done or lost or current.is_empty() or not multiplayer.is_server():
		return
	done = true
	print("[heist] the job is done: %s" % current.id)
	heist.heist_event.emit("job_done", {"by": by, "job": current.id})


## Host: the job can't be done any more (the Star cracked).
func mark_lost() -> void:
	if done or lost or current.is_empty() or not multiplayer.is_server():
		return
	lost = true
	print("[heist] the job is lost: %s" % current.id)
	heist.heist_event.emit("job_lost", {"job": current.id})


## The HUD's stats line: "Job: ✓" / "Job: ✗", or "" without a job.
func stat_line() -> String:
	if current.is_empty():
		return ""
	return I18n.t("Job: %s") % ("✓" if done else "✗")


## The results line (packed), or "" without a job.
func result_line() -> String:
	if current.is_empty():
		return ""
	return I18n.pack("The job: %s %s", [current.name, "✓" if done else "✗"])  # i18n-ignore (marks)


## Banner warnings: the job is off.
func banner_lines() -> PackedStringArray:
	var out := PackedStringArray()
	if lost and heist != null and heist.is_active():
		out.append(I18n.pack("The Star cracked: the job is off"))
	return out


## The brief's first line (packed, translated where shown), or "" for no job.
func brief_line() -> String:
	if current.is_empty():
		return ""
	return I18n.pack("MAIN JOB: %s, %s", [current.name, current.where])
