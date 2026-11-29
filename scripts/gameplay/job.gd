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

var heist: Node
## The picked job ({} = none: training, the tutorial). Same on every peer.
var current := {}

## The job bag for item-like jobs (null for actions, or before it exists).
var bag: Node3D

# Synced
var done := false
var lost := false


func _ready() -> void:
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
	if i < 0:
		return
	current = jobs[i]
	if current.kind == "item":
		bag = _spawn_bag(level, current.pos)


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


func reset() -> void:
	done = false
	lost = false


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
