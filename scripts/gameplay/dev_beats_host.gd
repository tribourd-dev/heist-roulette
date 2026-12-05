extends Node
## --dev-beats-host (#279): the host side of the `skill_beats` scenario played
## by a joined client (`--join --scenario=skill_beats`). Once the heist runs,
## the guards stand still and every free civilian is held by a stand-in crew
## member, so the client can reach the panel, the tapes and a hostage to tie
## without being caught, through the real network path (HoldGate, the knot's
## RPC). The pay phone's line is cut, for the client to splice through the
## wires puzzle (#628). Host only; prints "[dev-beats] ready" once set.

const STAND_IN := 4242  # a crew member who isn't there: "someone else holds them"

var _heist: Node
var _ready_said := false


static func start(parent: Node, heist: Node) -> void:
	var run: Node = load("res://scripts/gameplay/dev_beats_host.gd").new()
	run.name = "DevBeatsHost"
	run._heist = heist
	parent.add_child(run)


func _physics_process(_delta: float) -> void:
	if _heist == null or not _heist.is_active() or _heist.level == null:
		return
	for g: Node in _heist.level.guards:
		if is_instance_valid(g):
			g.process_mode = Node.PROCESS_MODE_DISABLED
	for c: Civilian in _heist.get_civilians():
		if is_instance_valid(c) and c.cstate != Civilian.CState.TIED and c.cstate != Civilian.CState.HELD:
			c.set_held(STAND_IN)
	if not _ready_said:
		_ready_said = true
		var phone = _heist.get_pay_phone()
		if phone != null:
			phone.open = true  # cut (bolt cutters' job): the client splices it (#628)
			phone.how = "cut"
		print("[dev-beats] ready: guards still, civilians held")
