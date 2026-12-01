extends "res://scripts/gameplay/carryable.gd"
## A knocked-over prop you can pick up, carry and throw (#335): a bin, a plant,
## a chair. Each Prop has one, lying where the prop falls (Level._add_prop);
## it can only be picked up once the prop is down. While it's carried, flying
## or lying somewhere else, the prop itself (its fallen mesh and model) follows
## it (Prop._process), so everyone sees the bin on your back or in the air.
## Play again puts it back and the prop stands up again. It isn't loot and
## isn't a tool: it's for throwing (Bonk).

## The Prop this is the carryable half of.
var prop: Node3D


func _ready() -> void:
	super._ready()
	collision_layer = 0  # the interact ray finds it only once the prop is down (_process)


func is_pickable() -> bool:
	return super.is_pickable() and prop != null and is_instance_valid(prop) and bool(prop.get("knocked"))


func pickup_prompt() -> String:
	return tr("Pick it up (throw it with Q)")


func describe() -> String:
	return tr("a knocked-over prop")


## Away from where the prop fell: carried, in the air, or thrown somewhere.
func moved() -> bool:
	return carried_by != 0 or flying or position.distance_squared_to(home) > 0.0001


func _process(delta: float) -> void:
	super._process(delta)
	var down: bool = prop != null and is_instance_valid(prop) and bool(prop.get("knocked"))
	collision_layer = 4 if down and carried_by == 0 else 0
