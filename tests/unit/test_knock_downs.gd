extends GutTest
## Knock-downs (#416): hard hits knock a conscious character flat for a moment.
## The pure rules: a fast heavy object, the thermal charge's blast, how long,
## immunity after getting up, and who can't fall.


func test_a_fast_heavy_object_knocks_down() -> void:
	assert_eq(KnockDowns.from_object(8.0, 6.0), KnockDowns.OBJECT)
	assert_eq(KnockDowns.from_object(5.9, 6.0), 0.0, "too slow")
	assert_eq(KnockDowns.from_object(8.0, 2.0), 0.0, "a thrown tool only bonks")


func test_the_blast_within_range() -> void:
	assert_eq(KnockDowns.from_blast(3.9, 4.0), KnockDowns.BLAST)
	assert_eq(KnockDowns.from_blast(4.1, 4.0), 0.0)


func test_sprint_collisions() -> void:
	assert_eq(KnockDowns.from_sprint(6.0, true, 0.7), KnockDowns.SHORT)
	assert_eq(KnockDowns.from_sprint(6.0, false, 0.7), 0.0, "nobody sprinting")
	assert_eq(KnockDowns.from_sprint(3.0, true, 0.7), 0.0, "too slow")
	assert_eq(KnockDowns.from_sprint(6.0, true, 0.9), 0.0, "not touching")


func test_a_second_bonk_in_three_seconds() -> void:
	assert_eq(KnockDowns.from_bonks(10.0, 12.5), KnockDowns.SHORT)
	assert_eq(KnockDowns.from_bonks(10.0, 13.5), 0.0)
	assert_eq(KnockDowns.from_bonks(-INF, 13.5), 0.0, "a first bonk only bonks")


func test_immunity_after_getting_up() -> void:
	assert_true(KnockDowns.immune(10.0, 13.9))
	assert_false(KnockDowns.immune(10.0, 14.1))
	assert_false(KnockDowns.immune(-INF, 0.0), "never knocked down: not immune")


func test_tied_cuffed_held_or_limp_never_fall() -> void:
	for k in ["tied", "cuffed", "held", "limp"]:
		assert_false(KnockDowns.can_fall({k: true}), k)
	assert_true(KnockDowns.can_fall({}))
	assert_true(KnockDowns.can_fall({"tied": false, "limp": false}))
