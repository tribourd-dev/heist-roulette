class_name NpcMind
extends RefCounted
## One talking NPC's mind on the host (#383, spec §5.1): its role and goal, its
## mood, how suspicious it is of each player, and what it knows.
##
## Memory entries: {kind, t, text, about_peer, source, overheard}
## - SEEN: it perceived it itself (source "self").
## - CLAIM: a player said it to this NPC, or in its earshot (overheard = true).
##   source = the speaker's peer id; about_peer = whom the claim is about.
## - HEARSAY: another NPC told it (source = that NPC's id).
## A ring keeps the RING newest; contradiction verdicts are pinned and never
## drop out. Only TalkWitness and TalkDirector write here, and only after a
## perception check (the whole "each character knows only what it could see or
## hear" guarantee).

const SEEN := "SEEN"
const CLAIM := "CLAIM"
const HEARSAY := "HEARSAY"
const RING := 12
## Pinned entries kept at most (contradictions, the suspicion summary).
const PIN_MAX := 4

var npc_id := ""
var role := "customer"
var goal := ""
var mood := "calm"
## peer id -> -3..3 (negative trusting, positive suspicious).
var suspicion := {}
var memories: Array[Dictionary] = []
var pinned: Array[Dictionary] = []
## "a:b" pairs (sorted peer ids) already judged for contradiction.
var judged := {}


func _init(id := "", role_id := "customer") -> void:
	npc_id = id
	role = NpcRoles.normalise(role_id)
	goal = NpcRoles.get_role(role).goal


## Adds an entry to the ring (dropping the oldest past RING). Returns it.
func remember(kind: String, text: String, about_peer: int, source: String, t: float, overheard := false) -> Dictionary:
	var e := {"kind": kind, "t": t, "text": text, "about_peer": about_peer, "source": source, "overheard": overheard}
	memories.append(e)
	while memories.size() > RING:
		memories.pop_front()
	return e


## Adds a pinned entry (a contradiction verdict): it never drops out of the ring.
func pin(kind: String, text: String, about_peer: int, source: String, t: float) -> Dictionary:
	var e := {"kind": kind, "t": t, "text": text, "about_peer": about_peer, "source": source, "overheard": false, "pinned": true}
	pinned.append(e)
	while pinned.size() > PIN_MAX:
		pinned.pop_front()
	return e


## Everything it knows, pinned first, oldest to newest.
func all_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append_array(pinned)
	out.append_array(memories)
	return out


## Peer id -> [claim texts] it holds, in order (said to it or overheard).
func claims_by_peer() -> Dictionary:
	var out := {}
	for e in memories:
		if e.kind == CLAIM:
			var peer := int(e.source)
			if not out.has(peer):
				out[peer] = []
			out[peer].append(e.text)
	return out


## The latest claim each of two different players made, if it holds claims
## from at least two players and that pair hasn't been judged: [a, text_a, b, text_b], else [].
func unjudged_pair() -> Array:
	var by := claims_by_peer()
	var peers: Array = by.keys()
	peers.sort()
	for i in peers.size():
		for j in range(i + 1, peers.size()):
			var key := pair_key(peers[i], peers[j])
			if not judged.has(key):
				return [peers[i], by[peers[i]][-1], peers[j], by[peers[j]][-1]]
	return []


static func pair_key(a: int, b: int) -> String:
	return "%d:%d" % [mini(a, b), maxi(a, b)]


func adjust_suspicion(peer: int, delta: int) -> void:
	suspicion[peer] = clampi(int(suspicion.get(peer, 0)) + delta, -3, 3)


## One entry as prompt text. `names`: peer id -> display name; `npc_names`: npc id -> "the janitor".
static func render_entry(e: Dictionary, names: Dictionary, npc_names: Dictionary) -> String:
	var who := str(names.get(int(e.get("source", 0)), "Player %s" % e.get("source", "?")))
	match e.kind:
		SEEN:
			return "You saw: %s" % e.text if not str(e.text).begins_with("You ") else str(e.text)
		CLAIM:
			if e.get("overheard", false):
				return "You overheard %s say: \"%s\"" % [who, e.text]
			return "%s told you: \"%s\"" % [who, e.text]
		HEARSAY:
			var npc := str(npc_names.get(str(e.source), "someone"))
			return "%s told you: %s" % [npc.left(1).to_upper() + npc.substr(1), e.text]
	return str(e.text)


## Every memory as prompt lines, pinned first.
func render(names: Dictionary, npc_names: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for e in all_entries():
		out.append(render_entry(e, names, npc_names))
	return out


## A one-line summary for a bystander block (spike: keep bystanders short).
func summary(names: Dictionary, npc_names: Dictionary) -> String:
	if memories.is_empty() and pinned.is_empty():
		return "Nothing unusual so far."
	var all := all_entries()
	return render_entry(all[-1], names, npc_names)
