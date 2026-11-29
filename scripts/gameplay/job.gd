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

# Synced
var done := false


func _ready() -> void:
	NetUtil.add_sync(self, [".:done"])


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
	current = {}
	if level == null or not level.has_method("jobs"):
		return
	var jobs: Array[Dictionary] = level.jobs()
	var i := pick_index(layout_seed, jobs.size())
	if i >= 0:
		current = jobs[i]


## The brief's first line (packed, translated where shown), or "" for no job.
func brief_line() -> String:
	if current.is_empty():
		return ""
	return I18n.pack("MAIN JOB: %s, %s", [current.name, current.where])
