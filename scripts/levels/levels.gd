class_name Levels
extends RefCounted
## The registry of heist targets, in job-board order. Adding a target = one
## Level script plus a line here (levels + hostages spec).

const ALL := {
	"grand_bank": preload("res://scripts/levels/grand_bank/grand_bank_level.gd"),
	"high_street": preload("res://scripts/levels/high_street/high_street_level.gd"),
	"bank": preload("res://scripts/levels/bank_level.gd"),
	"jewelry": preload("res://scripts/levels/jewelry_level.gd"),
	"casino": preload("res://scripts/levels/casino_level.gd"),
	"depot": preload("res://scripts/levels/depot_level.gd"),
	"chemical": preload("res://scripts/levels/chemical_level.gd"),
	"museum": preload("res://scripts/levels/museum_level.gd"),
	"mansion": preload("res://scripts/levels/mansion_level.gd"),
	"marina": preload("res://scripts/levels/marina_level.gd"),
	# Not on the job board (ORDER): the tutorial's practice warehouse (#151).
	"training": preload("res://scripts/levels/training_level.gd"),
}
## Targets being built in stages: reachable only with --level=ID, never on the
## job board, and not in ALL (so the tests that hold every finished target to
## its rules leave them alone until they ship). Empty since the High Street
## Branch shipped (epic #586, #624).
const IN_CONSTRUCTION := {}
## The board's order: the headline job first (the Head Office, stage 6), the
## High Street Branch between the two banks (#624: the ten-minute job), then
## the Branch Office (the small bank: the five-minute quick job), then the rest.
const ORDER: Array[String] = ["grand_bank", "high_street", "bank", "jewelry", "casino", "depot", "chemical", "museum", "mansion", "marina"]
## A session opens on the Branch Office: the five-minute first heist, the demo's
## map, and the one every scripted dev run and scenario is written for. The
## Head Office is one pick away on the ride's job board (stage 6's decision).
const DEFAULT := "bank"
## Launch scope (owner, 2026-12-01: "focus on just the bank map for now and leave
## the other maps for post launch"; stage 6, #356: both banks, the Head Office
## as the headline, the small bank as the Branch Office quick job): the job
## board offers these; the other targets stay built and tested (--level=, the
## dev runs, the route and job checks) for after launch. `--all-levels` (dev)
## puts them all back on the board.
const LAUNCH: Array[String] = ["grand_bank", "high_street", "bank"]
## Every target on the job board (dev: `--all-levels`; tests and scenarios set it).
static var all_levels := false


static func has(id: String) -> bool:
	if IN_CONSTRUCTION.has(id):
		return not Demo.is_demo()
	return ALL.has(id) and (not Demo.is_demo() or id in Demo.LEVELS)


## The job board's targets in this build: the launch roster (LAUNCH), every
## target with `--all-levels`, just the bank in the demo (#89).
static func available() -> Array[String]:
	if Demo.is_demo():
		return ORDER.filter(func(id: String) -> bool: return id in Demo.LEVELS)
	if all_levels:
		return ORDER
	return ORDER.filter(func(id: String) -> bool: return id in LAUNCH)


## The level a new session should switch to, or "" to keep `current` (#406).
## `--level` (`dev_level`) wins. Otherwise a normal session starts on a job
## board target: the heist node outlives a session, so after the tutorial (the
## training warehouse) a game would start there too, where the board is off.
## The tutorial sets its own warehouse.
static func session_level(current: String, dev_level: String, tutorial: bool) -> String:
	if dev_level != "":
		return dev_level
	if not tutorial and current not in available():
		return DEFAULT
	return ""


## A new, unbuilt Level for `id` (the default level for an unknown id).
static func create(id: String) -> Level:
	if IN_CONSTRUCTION.has(id):
		return IN_CONSTRUCTION[id].new()
	return ALL.get(id, ALL[DEFAULT]).new()


## The display name of target `id`, e.g. for the job board's prompt.
static func display_name_of(id: String) -> String:
	var lvl := create(id)
	var n := I18n.t(lvl.display_name())
	lvl.free()
	return n


## The next target on the job board after `id`, wrapping around.
static func next_id(id: String) -> String:
	var order := available()
	var i := order.find(id)
	return order[(i + 1) % order.size()]
