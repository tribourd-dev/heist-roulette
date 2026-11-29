extends GutTest
## Localisation (#96): locale choice, packed host text, translated data tables,
## pseudo-localisation, and the .po files the project loads.
## (Coverage of every string is checked by tools/i18n/extract.py --check.)

const RoleCardScript := preload("res://scripts/ui/role_card.gd")

var _fr: Translation


func before_each() -> void:
	_fr = Translation.new()
	_fr.locale = "eo"  # a language we don't ship, so the real .po files don't interfere
	_fr.add_message("Clean getaway! The crew escaped with $%s.", "Fuite parfaite ! L'équipe repart avec %s $.")
	_fr.add_message("Layout %s · %s", "Plan %s · %s")
	_fr.add_message("Hard", "Difficile")
	_fr.add_message("Thermal drill", "Perceuse thermique")
	_fr.add_message("[Alarm blaring]", "[L'alarme hurle]")
	_fr.add_message("Crack the vault yourself.", "Percez le coffre vous-même.")
	TranslationServer.add_translation(_fr)


func after_each() -> void:
	TranslationServer.remove_translation(_fr)
	TranslationServer.set_locale("en")
	TranslationServer.pseudolocalization_enabled = false


func test_locale_for_settings_value() -> void:
	assert_eq(I18n.locale_for("auto", "fr_FR"), "fr")
	assert_eq(I18n.locale_for("auto", "pt_BR"), "pt_BR")
	assert_eq(I18n.locale_for("auto", "pt_PT"), "pt_BR", "closest we ship")
	assert_eq(I18n.locale_for("auto", "zh_TW"), "zh_CN")
	assert_eq(I18n.locale_for("auto", "ja_JP"), "en", "not shipped: English")
	assert_eq(I18n.locale_for("de", "fr_FR"), "de", "an explicit choice wins")
	assert_eq(I18n.locale_for("klingon", "fr_FR"), "en")


func test_packed_host_text_is_translated_on_each_peer() -> void:
	var packed := I18n.pack("Clean getaway! The crew escaped with $%s.", ["1,200"]) + "\n" \
		+ I18n.pack("Layout %s · %s", ["7", "Hard"])
	assert_eq(I18n.show(packed), "Clean getaway! The crew escaped with $1,200.\nLayout 7 · Hard", "English unchanged")
	TranslationServer.set_locale("eo")
	assert_eq(I18n.show(packed), "Fuite parfaite ! L'équipe repart avec 1,200 $.\nPlan 7 · Difficile",
		"format and arguments both translated")


func test_pack_without_args_is_the_plain_text() -> void:
	assert_eq(I18n.pack("The van left without the crew."), "The van left without the crew.")
	assert_eq(I18n.show("Plain old text"), "Plain old text")


func test_data_tables_are_translated_where_shown() -> void:
	TranslationServer.set_locale("eo")
	assert_eq(Tools.name_of("drill"), "Perceuse thermique")
	assert_eq(Captions.cues({"state": 1, "vault_open": false, "cameras_on": true, "cuffed": 0, "time_left": 90.0},
		{"state": 2, "vault_open": false, "cameras_on": true, "cuffed": 0, "time_left": 90.0}), ["[L'alarme hurle]"])
	assert_eq(RoleCardScript.card_for("crew", "vault_cracker").objective, "Percez le coffre vous-même.")


func test_pseudo_localisation_changes_text() -> void:
	I18n.apply("pseudo")
	assert_true(TranslationServer.pseudolocalization_enabled)
	assert_ne(I18n.t("Pick the lock"), "Pick the lock", "pseudo text is visibly different")
	I18n.apply("en")
	assert_false(TranslationServer.pseudolocalization_enabled)
	assert_eq(I18n.t("Pick the lock"), "Pick the lock")


func test_language_setting_defaults_and_choices() -> void:
	assert_eq(Settings.DEFAULTS.language, "auto")
	assert_eq(Settings.sanitize({"language": "xx"}).language, "auto")
	for l in I18n.LANGUAGES:
		assert_true(l[0] in Settings.CHOICES.language, l[0])


func test_project_loads_every_po_file() -> void:
	var listed: PackedStringArray = ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray())
	for f in DirAccess.get_files_at("res://locale"):
		if f.ends_with(".po"):
			assert_true("res://locale/" + f in listed, "%s is in project.godot's translations" % f)
			var t := load("res://locale/" + f) as Translation
			assert_not_null(t, f)
			assert_eq(t.locale, f.get_basename(), "%s declares its language" % f)
	for lang in I18n.SHIPPED:
		if lang != "en":
			assert_true(FileAccess.file_exists("res://locale/%s.po" % lang), lang)


func test_chinese_font_is_a_fallback_of_the_default_font() -> void:
	I18n.install_fallback_font()
	I18n.install_fallback_font()  # idempotent
	var cjk := load(I18n.CJK_FONT) as Font
	assert_not_null(cjk, "the CJK font is in the repo (Git LFS)")
	var base: Font = ThemeDB.fallback_font
	assert_eq(base.fallbacks.count(cjk), 1, "added once")
	assert_true(cjk.has_char("钻".unicode_at(0)), "has Chinese glyphs")


func test_every_language_is_mostly_translated() -> void:
	for f in DirAccess.get_files_at("res://locale"):
		if not f.ends_with(".po"):
			continue
		var t := load("res://locale/" + f) as Translation
		assert_gt(t.get_message_count(), 400, "%s has its first-draft translations" % f)
