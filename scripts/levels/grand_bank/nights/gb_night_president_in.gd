class_name GBNightPresidentIn
extends GBNight
## Grand Bank night: the president is in, on every tier (GBPopulation adds him
## and, to stay within the NPC budget, sends a customer home). He walks a round
## of the executive floor (WALK) with his bodyguard (the executive floor's
## guard, on the same round a step behind). His vault key is in his pocket
## (frisk him: the "keys" lock, and the signet stamp when it's the job); the
## bodyguard is the price.

const WALK: Array[Vector3] = [Vector3(17, 7.4, -12), Vector3(10, 7.4, -22.5), Vector3(-6, 7.4, -22.5), Vector3(-10, 7.4, -6),
	Vector3(6, 7.4, -2), Vector3(14, 7.4, -10)]
const GUARD := "GuardExec"


func id() -> String:
	return "president_in"


func brief() -> String:
	return tr("TONIGHT: the president is in — he walks the top floor with a bodyguard, his vault key in his pocket")


func setup() -> void:
	var pop := gb().population
	var president: Node3D = pop.president if pop != null else null
	if president != null:
		var w: Array[Vector3] = []
		for p: Vector3 in WALK:
			w.append(m(p))
		president.wander = w
	var g := guard_named(GUARD)
	if g != null:
		var behind: Array = WALK.slice(1)
		behind.append(WALK[0])
		repost(g, behind, true)
