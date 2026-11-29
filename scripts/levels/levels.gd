class_name Levels
extends RefCounted
## The registry of heist targets, in job-board order. Adding a target = one
## Level script plus a line here (levels + hostages spec).

const ALL := {
	"bank": preload("res://scripts/levels/bank_level.gd"),
}
const ORDER: Array[String] = ["bank"]
const DEFAULT := "bank"


static func has(id: String) -> bool:
	return ALL.has(id)


## A new, unbuilt Level for `id` (the default level for an unknown id).
static func create(id: String) -> Level:
	return ALL.get(id, ALL[DEFAULT]).new()


## The next target on the job board after `id`, wrapping around.
static func next_id(id: String) -> String:
	var i := ORDER.find(id)
	return ORDER[(i + 1) % ORDER.size()]
