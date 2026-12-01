extends GutTest
## The police assault's presentation (#226): banner, music, captions, lighting,
## barks, results text and achievements.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const GameScript := preload("res://scripts/gameplay/game.gd")
const MusicScript := preload("res://scripts/audio/music.gd")
const CaptionsScript := preload("res://scripts/ui/captions.gd")
const LightingScript := preload("res://scripts/gameplay/lighting.gd")
const BarksScript := preload("res://scripts/audio/barks.gd")
const AchievementsScript := preload("res://scripts/gameplay/achievements.gd")
const A := HeistScript.State.ALARM
const S := HeistScript.State.ASSAULT


func test_banner_in_assault() -> void:
	var line := GameScript.assault_headline(12.3)
	assert_true(line.begins_with("THE POLICE ARE STORMING THE BUILDING!"))
	assert_string_contains(line, "13 s", "whole seconds, rounded up")


func test_music_in_assault() -> void:
	assert_eq(MusicScript.phase_for(S, true), "alarm", "the alarm music, at full")
	assert_eq(MusicScript.layers_for("alarm", 0, 0.0), 3)
	assert_eq(MusicScript.stinger_for(A, S), "assault", "a sting as they storm in")
	assert_eq(MusicScript.stinger_for(A, A), "")
	assert_eq(MusicScript.stem_path("assault", 0), "res://assets/music/shared/assault.ogg")


func test_caption_for_assault() -> void:
	var prev := {"state": A, "vault_open": false, "cameras_on": true, "cuffed": 0, "time_left": 0.0}
	var now := prev.duplicate()
	now.state = S
	assert_true("[Police burst in]" in CaptionsScript.cues(prev, now))


func test_lighting_stays_in_lockdown() -> void:
	assert_eq(LightingScript.mode_for(S), "lockdown")


func test_assault_barks_exist() -> void:
	assert_gte(BarksScript.LINES.police.assault.size(), 3)
	assert_eq(BarksScript.event_bark("officers_arrived"), ["police", "assault"])


func test_photo_finish_not_in_assault() -> void:
	var f := {"role": "crew", "won": true, "alarm": true, "time_left": 0.0, "assault": true}
	assert_false("PHOTO_FINISH" in AchievementsScript.earned(f), "the timer was already out")
	f.assault = false
	f.time_left = 3.0
	assert_true("PHOTO_FINISH" in AchievementsScript.earned(f))


func test_hot_exit() -> void:
	assert_true(AchievementsScript.LIST.has("HOT_EXIT"))
	assert_true("HOT_EXIT" in AchievementsScript.earned({"role": "crew", "won": true, "alarm": true, "assault": true}))
	assert_false("HOT_EXIT" in AchievementsScript.earned({"role": "crew", "won": true, "alarm": true, "assault": false}))
	assert_false("HOT_EXIT" in AchievementsScript.earned({"role": "crew", "won": false, "assault": true}), "you have to get out")


func test_escape_text_in_assault() -> void:
	var heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	heist.reset_state()
	heist.start_heist()
	heist.raise_alarm("test")
	heist.time_left = 0.05
	heist._physics_process(0.1)
	var p := Node3D.new()
	p.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(p)
	p.global_position = Vector3(0, 0.1, 5.5)
	heist.cash = heist.score_line()  # the score made: a short getaway reads differently
	heist._escape()
	assert_string_contains(I18n.show(heist.result_text), "Escaped during the assault")
