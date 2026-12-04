extends "res://tests/unit/gb_room_harness.gd"
## The staff lockers and the break-room rota (vault routes #474): twelve
## numbered lockers, one with the badge (`badge_locker`), each a 2 s open and a
## 4 m clang; the rota names the right one in its prompt.

const LokLockers := preload("res://scripts/levels/grand_bank/roles/lok_lockers.gd")


func before_all() -> void:
	await make(0)


func after_all() -> void:
	await unmake()


func before_each() -> void:
	fresh()


func _badge_n() -> int:
	return lvl.choice("badge_locker", 12) + 1


func test_twelve_lockers() -> void:
	var xs := {}
	for n in range(1, 13):
		var oid := "lok_locker_%d" % n
		assert_not_null(ob(oid), oid)
		assert_eq(offer(oid).prompt, "Open locker %d" % n if n != _badge_n() else offer(oid).prompt)
		xs[LokLockers.door_at(n - 1).x] = true
	assert_null(ob("lok_locker_13"))
	assert_eq(xs.size(), 12, "twelve doors side by side")
	for i in 11:
		assert_lt(LokLockers.door_at(i).x, LokLockers.door_at(i + 1).x, "numbered left to right")


func test_badge_locker_by_seed() -> void:
	var b := _badge_n()
	var other := 1 if b != 1 else 2
	use("lok_locker_%d" % other)
	assert_false(lvl.keyring.has_key("badge"))
	assert_eq(offer("lok_locker_%d" % other).prompt, "Gym socks")
	use("lok_locker_%d" % b)
	assert_true(lvl.keyring.has_key("badge"), "locker %d has the badge" % b)
	assert_eq(lvl.keyring.has_pass("man_trap"), "badge", "it cycles the man-trap")
	assert_eq(offer("lok_locker_%d" % b).prompt, "Locker %d: empty now" % b)


func test_locker_clang() -> void:
	assert_eq(offer("lok_locker_3").time, 2.0)
	use("lok_locker_3")
	use("lok_locker_4")
	assert_eq(noises.size(), 2, "a clang per locker")
	assert_eq(noises[0][1], 4.0)


func test_rota() -> void:
	var b := _badge_n()
	assert_eq(offer("lok_locker_%d" % b).prompt, "Open locker %d" % b, "no rota: just a locker")
	assert_eq(offer("brk_rota").time, 2.0)
	use("brk_rota")
	assert_true(lvl.keyring.has_note("locker_no"))
	assert_eq(offer("lok_locker_%d" % b).prompt, "Locker %d: the rota said this one" % b)
	assert_eq(offer("lok_locker_%d" % b, 2).prompt, "Locker %d: the rota said this one" % b, "a client's prompt agrees")
	var other := 1 if b != 1 else 2
	assert_eq(offer("lok_locker_%d" % other).prompt, "Open locker %d" % other)


func test_given_once() -> void:
	use("lok_locker_%d" % _badge_n())
	use("lok_locker_%d" % _badge_n())
	assert_eq(kinds().count("key_taken"), 1)


func test_placed() -> void:
	for seed_value in [0, 1]:
		if seed_value == 1:
			await make(1)
		for n in range(1, 13):
			assert_true(in_room("lok_locker_%d" % n, "LOK"), "seed %d: locker %d" % [seed_value, n])
		assert_true(in_room("brk_rota", "BRK"), "seed %d: the rota" % seed_value)
