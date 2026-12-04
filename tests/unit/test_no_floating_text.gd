extends "res://tests/unit/gb_room_harness.gd"
## No floating text in the world (#574): every permanent name or notice on the
## Grand Bank is a sign on something (WorldSign: on a wall, a post, a desk, a
## lid). The only labels that still turn to face you are live feedback: an
## alert mark over a person, a found box's contents, a price, a speech bubble.
## And a sign that looks for its wall finds one, or stands on a post.

## Nodes under which a billboarded label is feedback, not a sign.
const FEEDBACK := ["Civilian", "Guard", "Teller", "Manager", "Customer", "Police", "GoldBar", "LootBag", "DepositRoulette",
	"Founder", "Statue", "Party", "Cake", "Sabot", "Hood", "Tape", "Voice", "Bubble", "Tool", "Jack", "Manual"]


func after_all() -> void:
	await unmake()


func _floating() -> Array[String]:
	var out: Array[String] = []
	for n in lvl.find_children("*", "Label3D", true, false):
		var l := n as Label3D
		if l.billboard == BaseMaterial3D.BILLBOARD_DISABLED or l.text == "":
			continue
		var path := str(lvl.get_path_to(l))
		if FEEDBACK.any(func(f: String) -> bool: return path.contains(f)) or _carried(l.get_parent()):
			continue
		out.append("%s (%s)" % [path, l.text.replace("\n", " ")])
	return out


## Loot and tools: their marks ($, JOB, a tool's name on aim) are feedback.
func _carried(n: Node) -> bool:
	var s: Script = n.get_script() if n != null else null
	while s != null:
		if s.resource_path.ends_with("carryable.gd"):
			return true
		s = s.get_base_script()
	return false


func test_no_floating_names_seed_0() -> void:
	await make(0)
	assert_eq(_floating(), [] as Array[String], "seed 0: labels floating in the air")


func test_no_floating_names_seed_1() -> void:
	await make(1)
	assert_eq(_floating(), [] as Array[String], "seed 1: labels floating in the air")


func test_wall_signs_find_their_wall() -> void:
	await make(0)
	await wait_physics_frames(6)
	var clocks := lvl.clock.faces
	assert_gte(clocks.size(), 8)
	var mounted := 0
	for c: Node3D in clocks:
		var s := c as WorldSign
		assert_not_null(s)
		var on_post := s.get_node_or_null("Post") != null or s.get_node_or_null("Rod") != null
		var one_face := s.find_children("Face*", "Label3D", false, false).size() == 1
		assert_true(on_post or one_face, "%s: on a wall, a post or rods" % s.name)
		if one_face:
			mounted += 1
	assert_gte(mounted, clocks.size() - 1, "the wall clocks are on walls (%d of %d)" % [mounted, clocks.size()])


func test_sign_text_follows() -> void:
	var s := WorldSign.make("ONE")
	add_child_autofree(s)
	var w := s.size().x
	s.text = "A MUCH LONGER LINE"
	assert_gt(s.size().x, w, "the board grows with its text")
	for l: Label3D in s.find_children("Face*", "Label3D", false, false):
		assert_eq(l.text, "A MUCH LONGER LINE", "both faces")
		assert_eq(l.billboard, BaseMaterial3D.BILLBOARD_DISABLED, "printed on the board, not turning")
