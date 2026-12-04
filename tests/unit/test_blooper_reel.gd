extends GutTest
## The blooper reel and crew awards (blooper_reel.gd): recorded event lists in,
## the reel's lines and one title per player out.

const MO := 1
const ACE := 2
const ROOK := 3
const MOUSE := 4


func _players(n := 4) -> Array:
	var all := [{"id": MO, "name": "Mo"}, {"id": ACE, "name": "Ace"}, {"id": ROOK, "name": "Rook"}, {"id": MOUSE, "name": "Mouse"}]
	return all.slice(0, n)


func _ctx(n := 4, extra := {}) -> Dictionary:
	var c := {"players": _players(n), "duration": 200.0, "cash": 4000, "left": 14000, "escaped_ids": [MO, ACE, ROOK, MOUSE].slice(0, n),
		"cuffed_ids": [], "has_drill": true}
	c.merge(extra, true)
	return c


## Facts from [[seconds, kind, data], ...].
func _facts(events: Array) -> Dictionary:
	var f := BlooperReel.new_facts()
	for e: Array in events:
		BlooperReel.record(f, e[1], e[2], float(e[0]))
	return f


## A loud heist: Mo trips the alarm early, Ace is cuffed three times and freed
## twice, Rook throws bags, Mouse carries the loot.
func _loud() -> Array:
	return [
		[5, "tool_picked", {"by": ROOK, "tool": "drill"}],
		[12, "alarm_raised", {"by": MO}],
		[20, "caught", {"id": ACE}], [40, "freed", {"id": ACE, "by": ROOK}],
		[50, "caught", {"id": ACE}], [70, "freed", {"id": ACE, "by": ROOK}],
		[90, "caught", {"id": ACE}],
		[60, "bag_grabbed", {"by": ROOK, "value": 1000}], [61, "bag_thrown", {"by": ROOK, "value": 1000}],
		[62, "bag_grabbed", {"by": ROOK, "value": 1000}], [63, "bag_thrown", {"by": ROOK, "value": 1000}],
		[80, "bag_grabbed", {"by": MOUSE, "value": 2000}], [100, "bag_secured", {"by": MOUSE, "value": 2000}],
		[110, "bag_grabbed", {"by": MOUSE, "value": 2000}], [120, "bag_secured", {"by": MOUSE, "value": 2000}],
		[130, "assault_started", {}],
	]


func _shown(lines: PackedStringArray) -> Array:
	var out := []
	for l in lines:
		out.append(I18n.show(l))
	return out


# --- The reel ----------------------------------------------------------------

func test_a_loud_heist_tells_its_story_and_names_who_did_it() -> void:
	var lines := _shown(BlooperReel.build(_facts(_loud()), _ctx(4, {"cuffed_ids": [ACE], "escaped_ids": [MO, ROOK, MOUSE]})).lines)
	assert_eq(lines.size(), BlooperReel.MAX_LINES)
	assert_has(lines, "Mo set off the alarm 12 seconds in.")
	assert_has(lines, "Ace got cuffed 3 times and freed 2 times.")
	assert_has(lines, "The van left without Ace.")
	assert_has(lines, "Rook got teammates out of cuffs 2 times.")


func test_rare_moments_come_before_common_ones() -> void:
	var lines := _shown(BlooperReel.build(_facts(_loud()), _ctx()).lines)
	assert_eq(lines[0], "Mo set off the alarm 12 seconds in.", "an alarm 12 s in tops the reel")
	assert_does_not_have(lines, "The whole thing took 3:20.", "fillers lose to real moments")
	assert_does_not_have(lines, "The crew left $14,000 behind.")


func test_the_reel_spreads_across_players() -> void:
	# Ace does everything; Mo knocks one thing over. Mo still gets a line.
	var events := [[10, "caught", {"id": ACE}], [30, "freed", {"id": ACE, "by": 0}], [31, "caught", {"id": ACE}],
		[40, "warning_shot", {"by": ACE}], [41, "warning_shot", {"by": ACE}], [50, "lasers_tripped", {"by": ACE}],
		[55, "bag_thrown", {"by": ACE}], [56, "drill_jammed", {"by": ACE}], [57, "takedown", {"by": ACE}],
		[58, "tased", {"by": ACE}], [60, "prop_knocked", {"by": MO}]]
	var f := _facts(events)
	var picked := BlooperReel.pick_lines(BlooperReel.candidates(f, _ctx(2)))
	var ace := 0
	for l in _shown(picked):
		if l.contains("Ace"):
			ace += 1
	assert_has(_shown(picked), "Mo knocked something over.", "Mo's one moment makes it in")
	assert_lt(ace, BlooperReel.MAX_LINES, "not every line is about Ace")


func test_picking_takes_the_best_and_charges_for_repeats() -> void:
	var cands: Array[Dictionary] = [
		{"score": 9.0, "by": 1, "text": "a"}, {"score": 8.0, "by": 1, "text": "b"}, {"score": 6.0, "by": 2, "text": "c"},
		{"score": 1.0, "by": 0, "text": "d"},
	]
	# b (8) drops to 5 once a is in, so c (6) comes first.
	assert_eq(BlooperReel.pick_lines(cands), PackedStringArray(["a", "c", "b", "d"]))


func test_a_quiet_heist_still_gets_a_reel() -> void:
	var lines := _shown(BlooperReel.build(BlooperReel.new_facts(), _ctx(1, {"left": 0, "cash": 0})).lines)
	assert_between(lines.size(), BlooperReel.MIN_LINES, BlooperReel.MAX_LINES)
	assert_has(lines, "Nobody tripped the alarm.")
	assert_has(lines, "Nobody touched the drill.")
	assert_has(lines, "Nobody got cuffed.")


func test_an_empty_heist_still_gets_a_reel() -> void:
	# Nothing at all: no players, no time on the clock.
	var out := BlooperReel.build(BlooperReel.new_facts(), {})
	assert_gt(out.lines.size(), 0)
	assert_eq(out.awards, {})
	# A failed heist where nobody got out, with players.
	var lines := _shown(BlooperReel.build(_facts([[30, "alarm_raised", {"by": 0}]]), _ctx(2, {"escaped_ids": []})).lines)
	assert_between(lines.size(), BlooperReel.MIN_LINES, BlooperReel.MAX_LINES)
	assert_has(lines, "Nobody made it out.")
	assert_has(lines, "The alarm went off 30 seconds in.")


func test_every_line_is_short() -> void:
	# The kitchen sink, with long names and big numbers: every candidate at once.
	var events := []
	for kind: String in BlooperReel.COUNTS:
		for i in 12:
			events.append([100 + i, kind, {"by": MO, "id": MO, "on": MO, "from": ACE, "value": 250000}])
	events.append([3599, "alarm_raised", {"by": MO}])
	for i in 12:
		events.append([10, "civilian_screamed", {}])
	events.append([20, "assault_started", {}])
	var long := [{"id": MO, "name": "The Extremely Sneaky Player 1"}, {"id": ACE, "name": "Another Very Long Steam Name"}]
	for early in [true, false]:
		var f := _facts(events)
		if early:
			f.alarm_at = 12.0
		for c in BlooperReel.candidates(_facts([[0.5, "alarm_raised", {"by": MO}]]), {"players": long}):
			assert_lte(I18n.show(c.text).length(), BlooperReel.LINE_MAX, I18n.show(c.text))
		for by_someone in [true, false]:
			f.alarm_by = MO if by_someone else 0
			var ctx := {"players": long, "duration": 3599.0, "cash": 9999999, "left": 9999999, "escaped_ids": [MO],
				"cuffed_ids": [MO, ACE], "has_drill": true}
			var cands := BlooperReel.candidates(f, ctx)
			assert_gt(cands.size(), 20, "the scan built the lines")
			for c in cands:
				var text := I18n.show(c.text)
				assert_lte(text.length(), BlooperReel.LINE_MAX, text)
				assert_false(text.contains("%"), "every placeholder filled: " + text)
	# The lines only quiet heists get.
	for c in BlooperReel.candidates(BlooperReel.new_facts(), _ctx(1, {"escaped_ids": []})):
		assert_lte(I18n.show(c.text).length(), BlooperReel.LINE_MAX, I18n.show(c.text))


func test_an_alarm_in_the_first_second_has_no_odd_count() -> void:
	assert_has(_shown(BlooperReel.build(_facts([[1.2, "alarm_raised", {"by": MO}]]), _ctx(2)).lines), "Mo set off the alarm straight away.")
	assert_has(_shown(BlooperReel.build(_facts([[0.0, "alarm_raised", {"by": 0}]]), _ctx(2)).lines), "The alarm went off straight away.")
	assert_has(_shown(BlooperReel.build(_facts([[125.0, "alarm_raised", {"by": MO}]]), _ctx(2)).lines), "Mo set off the alarm 2:05 in.")


func test_long_names_are_cut() -> void:
	assert_eq(BlooperReel.short_name("Mo"), "Mo")
	assert_eq(BlooperReel.short_name("The Extremely Sneaky Player 1").length(), BlooperReel.NAME_MAX)
	assert_false(BlooperReel.short_name("100% Mo\nx").contains("%"), "nothing that would break the line's format")


func test_time_cuffed_counts_to_the_end_of_the_heist() -> void:
	var f := _facts([[10, "caught", {"id": ACE}], [40, "freed", {"id": ACE, "by": MO}], [100, "caught", {"id": ACE}]])
	assert_almost_eq(BlooperReel.cuffed_seconds(f, ACE, 200.0), 130.0, 0.01)
	assert_eq(BlooperReel.cuffed_seconds(f, MO, 200.0), 0.0)
	assert_eq(BlooperReel.clock(130.0), "2:10")
	var lines := _shown(BlooperReel.build(f, _ctx(2, {"cuffed_ids": [ACE]})).lines)
	assert_has(lines, "Ace got cuffed 2 times and freed once.")
	# Mouse sat in cuffs from 20 s to the end: worth a line of its own.
	var g := _facts([[20, "caught", {"id": MOUSE}], [30, "caught", {"id": ACE}], [35, "freed", {"id": ACE, "by": MO}], [40, "caught", {"id": ACE}]])
	assert_has(_shown(BlooperReel.build(g, _ctx(4, {"cuffed_ids": [ACE, MOUSE]})).lines), "Mouse spent 3:00 in handcuffs.")


func test_freeing_yourself_is_not_a_rescue() -> void:
	var f := _facts([[10, "caught", {"id": ACE}], [40, "freed", {"id": ACE, "by": ACE}]])
	assert_eq(int(f.n[ACE].get("rescues", 0)), 0)
	assert_eq(int(f.n[ACE].freed), 1)


func test_someone_who_left_is_not_named() -> void:
	# Peer 9 set off the alarm, then left: no name to put on it.
	var lines := _shown(BlooperReel.build(_facts([[12, "alarm_raised", {"by": 9}], [20, "bag_thrown", {"by": 9}]]), _ctx(2)).lines)
	assert_has(lines, "The alarm went off 12 seconds in.")
	for l: String in lines:
		assert_false(l.contains("threw"), l)


func test_grabs_wriggles_and_bonks_make_the_reel() -> void:
	var f := _facts([
		[10, "nabbed", {"id": ACE}], [12, "wriggled_free", {"id": ACE}],
		[20, "nabbed", {"id": ACE}], [22, "wriggled_free", {"id": ACE}],
		[30, "nabbed", {"id": ACE}], [31, "guard_bonked", {"by": ROOK, "id": ACE}],
	])
	var out := BlooperReel.build(f, _ctx())
	var lines := _shown(out.lines)
	assert_has(lines, "Ace got nabbed 3 times and wriggled free 2 times.")
	assert_has(lines, "Rook threw something at a guard. It worked.")
	assert_eq(out.awards[ACE], "Escape Artist")
	assert_eq(out.awards[ROOK], "Suspiciously Helpful")
	var once := _facts([[10, "nabbed", {"id": MO}], [12, "wriggled_free", {"id": MO}]])
	assert_has(_shown(BlooperReel.build(once, _ctx()).lines), "Mo wriggled out of a guard's arms.")
	assert_ne(BlooperReel.awards(_facts([[10, "nabbed", {"id": MO}], [11, "tool_picked", {"by": MO, "tool": "drill"}]]), _ctx())[MO],
		"Ghost", "grabbed by a guard is seen")


# --- The awards --------------------------------------------------------------

func test_everyone_gets_exactly_one_award_and_they_differ() -> void:
	var aw: Dictionary = BlooperReel.build(_facts(_loud()), _ctx()).awards
	assert_eq(aw.size(), 4)
	assert_eq(aw[ACE], "Escape Artist")
	assert_eq(aw[MO], "Loudest")
	assert_eq(aw[MOUSE], "Pack Mule")
	assert_eq(aw[ROOK], "Suspiciously Helpful")


func test_awards_differ_even_when_everyone_did_the_same() -> void:
	for n in [1, 2, 3, 4]:
		# Nobody did anything.
		var idle: Dictionary = BlooperReel.awards(BlooperReel.new_facts(), _ctx(n))
		assert_eq(idle.size(), n)
		assert_eq(_distinct(idle), n, "%d idle players: %s" % [n, idle])
		assert_eq(idle[MO], "Bystander")
		# Everyone secured one bag.
		var events := []
		for id in [MO, ACE, ROOK, MOUSE].slice(0, n):
			events.append([10, "bag_secured", {"by": id, "value": 500}])
		var same: Dictionary = BlooperReel.awards(_facts(events), _ctx(n))
		assert_eq(same.size(), n)
		assert_eq(_distinct(same), n, "%d equal players: %s" % [n, same])


func test_more_players_than_titles_still_get_one_each() -> void:
	var players := []
	for i in 12:
		players.append({"id": i + 1, "name": "P%d" % i})
	var aw: Dictionary = BlooperReel.awards(BlooperReel.new_facts(), {"players": players})
	assert_eq(aw.size(), 12)


func _distinct(aw: Dictionary) -> int:
	var seen := {}
	for t in aw.values():
		seen[t] = true
	return seen.size()


func test_award_rules() -> void:
	var f := _facts([
		[10, "bag_dropped", {"by": MO}], [11, "tool_dropped", {"by": MO}], [12, "prop_knocked", {"by": MO}],
		[20, "takedown", {"by": ACE}], [21, "hostage_tied", {"by": ACE}],
		[30, "tool_picked", {"by": ROOK, "tool": "lockpicks"}],
		[40, "caught", {"id": MOUSE}],
	])
	var aw: Dictionary = BlooperReel.awards(f, _ctx())
	assert_eq(aw[MO], "Butterfingers")
	assert_eq(aw[ACE], "The Muscle")
	assert_eq(aw[ROOK], "Ghost", "did something and was never seen")
	assert_eq(aw[MOUSE], "Jailbird")
	# Seen once: no Ghost.
	BlooperReel.record(f, "witnessed", {"on": ROOK}, 50.0)
	assert_ne(BlooperReel.awards(f, _ctx())[ROOK], "Ghost")


func test_every_award_title_is_translatable_text() -> void:
	var titles := []
	for a: Dictionary in BlooperReel.AWARDS + BlooperReel.SPARE_ACTIVE + BlooperReel.SPARE_IDLE:
		assert_false(a.title in titles, "one of a kind: " + a.title)
		titles.append(a.title)
		assert_lte(a.title.length(), 22, a.title)


# --- The saboteur isn't leaked ----------------------------------------------

func test_awards_ignore_what_only_the_saboteur_can_do() -> void:
	var plain := _loud()
	var with_tricks := plain.duplicate()
	for id in [MO, ACE, ROOK, MOUSE]:
		# Whoever the saboteur is, their tricks change nobody's award.
		var events := with_tricks.duplicate()
		events.append([140, "van_stalled", {"by": id}])
		events.append([150, "lemon_swapped", {"by": id}])
		assert_eq(BlooperReel.awards(_facts(events), _ctx()), BlooperReel.awards(_facts(plain), _ctx()), "saboteur %d" % id)


func test_no_award_reads_a_saboteur_only_counter() -> void:
	# A player whose only deeds are the saboteur's is an idle player to the awards.
	var f := _facts([[10, "van_stalled", {"by": ACE}], [20, "lemon_swapped", {"by": ACE}]])
	assert_eq(BlooperReel.activity(f, ACE), 0)
	for a: Dictionary in BlooperReel.AWARDS:
		if a.id != "ghost":
			assert_eq(BlooperReel.award_score(a.id, f, ACE, 200.0), 0.0, a.id)
	assert_eq(BlooperReel.award_score("ghost", f, ACE, 200.0), 0.0, "nor Ghost: they did nothing the crew could see")
	for k in BlooperReel.SABOTEUR_ONLY:
		assert_false(k in BlooperReel.ACTIVE, k)
	assert_eq(BlooperReel.awards(f, _ctx())[ACE], BlooperReel.awards(BlooperReel.new_facts(), _ctx())[ACE])


func test_the_reel_and_awards_never_take_the_saboteur() -> void:
	# The saboteur's identity isn't an input: build() gets facts and a context
	# that has no role in it, and the "Suspiciously Helpful" title is earned by
	# public deeds alone.
	var f := _facts([[10, "freed", {"id": MO, "by": ACE}], [20, "cameras_disabled", {"by": ACE}]])
	assert_eq(BlooperReel.awards(f, _ctx(2))[ACE], "Suspiciously Helpful")
	for key: String in _ctx().keys():
		assert_false(key.contains("saboteur") or key.contains("role"), key)


func test_the_saboteurs_tricks_can_make_the_reel() -> void:
	var lines := _shown(BlooperReel.build(_facts([[100, "alarm_raised", {"by": 0}], [140, "van_stalled", {"by": ACE}]]), _ctx()).lines)
	assert_has(lines, "Ace stalled the van.")


# --- With the reveal ---------------------------------------------------------

func test_the_award_sits_beside_the_name_in_the_reveal() -> void:
	var players := [{"id": MO, "name": "Mo", "status": I18n.pack("escaped")}, {"id": ACE, "name": "Ace", "status": I18n.pack("caught")}]
	var reveal := {"saboteur": ACE, "objectives": {}, "winner": "crew", "reel": {"lines": [], "awards": {MO: "Pack Mule", ACE: "Jailbird"}}}
	var lines := ResultsScreen.format_reveal(reveal, players)
	assert_eq(lines[0], "Mo “Pack Mule” — escaped")
	assert_eq(lines[1], "Ace “Jailbird” — caught · INFORMANT")


# --- The Founder's Statue (#342) ----------------------------------------------

func _texts(f: Dictionary, ctx := _ctx()) -> Array:
	var out := []
	for c: Dictionary in BlooperReel.candidates(f, ctx):
		out.append(I18n.show(c.text))
	return out


func test_statue_clangs_tell_what_was_hit() -> void:
	var t := _texts(_facts([[100, "statue_clang", {"by": MO, "what": "door"}]]))
	assert_has(t, "Mo clipped the door frame with the statue.")
	t = _texts(_facts([[100, "statue_clang", {"by": MO, "what": "door"}], [104, "statue_clang", {"by": MO, "what": "door"}]]))
	assert_has(t, "Mo clipped the door frame with the statue. Twice.")
	var three := []
	for i in 3:
		three.append([100 + i, "statue_clang", {"by": ACE, "what": "column"}])
	assert_has(_texts(_facts(three)), "Ace banged the statue into things 3 times.")


func test_statue_crash_steady_secured_and_left_behind() -> void:
	var f := _facts([[100, "statue_clang", {"by": MO, "what": "door"}], [101, "statue_steadied", {"by": ACE, "carrier": MO}],
		[103, "statue_crashed", {"by": MO, "value": 6000, "dents": 1}],
		[110, "statue_secured", {"by": ROOK, "value": 6000, "dents": 1}]])
	var t := _texts(f)
	assert_has(t, "Mo crashed the statue.")
	assert_has(t, "Ace steadied the statue for a friend.")
	assert_has(t, "Rook got the statue to the van, dented once.")
	assert_false(t.has("The crew left the Founder's Statue behind."))
	assert_has(_texts(_facts([[110, "statue_secured", {"by": ROOK, "value": 6000, "dents": 0}]])),
		"Rook got the statue into the van without a scratch.")
	assert_has(_texts(_facts([[100, "statue_clang", {"by": MO, "what": "door"}]])), "The crew left the Founder's Statue behind.")
	assert_false(_texts(_facts([])).has("The crew left the Founder's Statue behind."), "never touched: not worth a line")


func test_statue_lines_fit_and_steadying_counts_as_doing_something() -> void:
	var long_name := [{"id": MO, "name": "Maximilianus Wolfgang"}]
	var f := _facts([[100, "statue_clang", {"by": MO, "what": "door"}], [101, "statue_clang", {"by": MO, "what": "door"}],
		[110, "statue_secured", {"by": MO, "value": 6000, "dents": 3}]])
	for s: String in _texts(f, _ctx(1, {"players": long_name})):
		assert_lte(s.length(), BlooperReel.LINE_MAX, s)
	assert_has(BlooperReel.ACTIVE, "statue_steadies")


## The real statue run gave the host Ghost for clanging and crashing it (#342):
## a clang or a crash is loud, and it's butterfingers.
func test_statue_crashes_are_butterfingers_not_ghost() -> void:
	var f := _facts([[100, "statue_clang", {"by": MO, "what": "door"}], [103, "statue_crashed", {"by": MO, "value": 6000, "dents": 1}],
		[110, "statue_secured", {"by": ACE, "value": 6000, "dents": 1}], [111, "bag_secured", {"by": ACE, "value": 6000}]])
	var aw: Dictionary = BlooperReel.awards(f, _ctx(2))
	assert_eq(aw.get(MO, ""), "Butterfingers")
	assert_gt(BlooperReel.activity(f, MO), 0, "carrying the statue into things is doing something")


## Review (#342): picking the statue up counts as touching it; carried out
## cleanly and left, it's still worth its line.
func test_a_grabbed_statue_left_behind_is_told() -> void:
	var f := _facts([[100, "bag_grabbed", {"by": MO, "bag": "FounderStatue", "kind": "statue", "value": 6000}]])
	assert_has(_texts(f), "The crew left the Founder's Statue behind.")


## Review (#342): secured by someone who has since left: not "left behind".
func test_secured_by_a_leaver_isnt_left_behind() -> void:
	var f := _facts([[110, "statue_secured", {"by": 99, "value": 6000, "dents": 0}]])
	var t := _texts(f)
	assert_false(t.has("The crew left the Founder's Statue behind."))
	assert_has(t, "The statue made it to the van.")


## Review (#342): securing the statue is one line, not a mule line too.
func test_securing_the_statue_isnt_a_mule_line_too() -> void:
	var f := _facts([[110, "bag_secured", {"by": ROOK, "bag": "FounderStatue", "kind": "statue", "value": 6000}],
		[110, "statue_secured", {"by": ROOK, "value": 6000, "dents": 0}]])
	var t := _texts(f)
	assert_has(t, "Rook got the statue into the van without a scratch.")
	assert_false(t.has("Rook carried $6,000 to the van."))
	assert_eq(int(f.n.get(ROOK, {}).get("secured", 0)), 1, "still counts as securing loot")


## Review (#342): "Twice" only when both hits were the same thing.
func test_twice_only_for_the_same_thing() -> void:
	var t := _texts(_facts([[100, "statue_clang", {"by": MO, "what": "door"}], [104, "statue_clang", {"by": MO, "what": "column"}]]))
	assert_false(t.has("Mo clipped the door frame with the statue. Twice."))
	assert_has(t, "Mo banged the statue into things 2 times.")


## Review (#342): the statue left behind isn't also in "The crew left $X behind".
func test_left_money_leaves_the_statue_out() -> void:
	assert_string_contains(FileAccess.get_file_as_string("res://scripts/gameplay/blooper_reel.gd"),
		"b.get(\"kind\") != \"statue\"")


## The Informant (#517): the call (the informant's own trick), a call home and
## the pay phone's repairs make the reel.
func test_the_call_and_the_repairs_make_the_reel() -> void:
	var f := _facts([[30, "phone_repaired", {"by": ROOK, "how": "spliced"}], [60, "phone_call", {"by": ACE, "kind": "contact", "loud": false}],
		[70, "phone_call", {"by": MO, "kind": "home", "loud": false}]])
	var lines := _shown(BlooperReel.build(f, _ctx()).lines)
	assert_true(lines.any(func(l: String) -> bool: return l.contains("called the florist")), "the informant's call: %s" % [lines])
	assert_true(lines.any(func(l: String) -> bool: return l.contains("fixed the pay phone")), "a repair")
	assert_true("florist_calls" in BlooperReel.SABOTEUR_ONLY, "the call wins nobody an award")
	assert_true("phone_fixes" in BlooperReel.ACTIVE and "home_calls" in BlooperReel.ACTIVE, "fixing phones is doing something")
