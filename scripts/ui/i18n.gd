class_name I18n
extends RefCounted
## Localisation helpers (#96). Translations are gettext .po files in locale/,
## keyed by the English text ("message as key"). How to add or change text:
## docs/localisation.md.
##
## - In a Node script, wrap player-facing text in tr("..."). In a static
##   function (no tr()), use I18n.t("...").
## - Format after translating: I18n.t("Next job: %s") % name, never
##   I18n.t("Next job: " + name).
## - Data tables (objective texts, sabotage tasks, unlock and tool names,
##   achievements) stay English in code and are translated where they're shown:
##   I18n.t(def.text).
## - Text assigned straight to a Label/Button (.text = "Host") is translated by
##   the Control itself.
## - Text the host builds and syncs (e.g. the result line) must be translated on
##   each peer when shown, not on the host.

## Language choices for Settings, in menu order: [setting value, menu label].
## "auto" follows the OS; "pseudo" is pseudo-localisation for testing layouts.
const LANGUAGES := [
	["auto", "System default"], ["en", "English"], ["fr", "Français"], ["de", "Deutsch"],  # i18n-ignore
	["es", "Español"], ["pt_BR", "Português (Brasil)"], ["zh_CN", "简体中文"], ["pseudo", "Pseudo (testing)"],  # i18n-ignore
]
const SHIPPED := ["en", "fr", "de", "es", "pt_BR", "zh_CN"]


## Separates a packed message's English format from its arguments.
const SEP := "\u001f"


## Translate `text` (works in static functions, unlike tr()).
static func t(text: String) -> String:
	return String(TranslationServer.translate(text))


## For text the host builds and syncs: keeps the English format and its
## arguments apart, so each peer can translate it with show(). One line; join
## several packed lines with "\n".
static func pack(format: String, args: Array = []) -> String:
	var parts := PackedStringArray([format])
	for a in args:
		parts.append(str(a))
	return SEP.join(parts)


## Translate packed (or plain) text, line by line: the format and each
## argument are translated, then combined.
static func show(packed: String) -> String:
	var out := PackedStringArray()
	for line in packed.split("\n"):
		var parts := line.split(SEP)
		var text := t(parts[0])
		if parts.size() > 1:
			var args := []
			for i in range(1, parts.size()):
				args.append(t(parts[i]))
			text = text % args
		out.append(text)
	return "\n".join(out)


## The locale to use for a Settings value ("auto" -> the OS language if we ship
## it, else English). Pure.
static func locale_for(setting: String, os_locale: String) -> String:
	if setting == "pseudo":
		return "en"
	if setting == "auto":
		if os_locale in SHIPPED:
			return os_locale
		if os_locale.begins_with("pt"):
			return "pt_BR"
		if os_locale.begins_with("zh"):
			return "zh_CN"
		var lang := os_locale.split("_")[0]
		return lang if lang in SHIPPED else "en"
	return setting if setting in SHIPPED else "en"


## Noto Sans SC (OFL, docs/licenses/noto-sans-sc-OFL.txt): Chinese glyphs.
const CJK_FONT := "res://assets/fonts/shared/noto_sans_sc_regular.otf"


## Add the CJK font as a fallback of the default font, so Chinese text (the
## zh_CN translation, and Steam names in any language) renders while Latin text
## keeps the default look. Safe to call more than once.
static func install_fallback_font() -> void:
	var base: Font = ThemeDB.fallback_font
	var cjk := load(CJK_FONT) as Font
	if base == null or cjk == null or cjk in base.fallbacks:
		return
	var fallbacks := base.fallbacks
	fallbacks.append(cjk)
	base.fallbacks = fallbacks


## Apply a Settings language value.
static func apply(setting: String) -> void:
	install_fallback_font()
	TranslationServer.set_locale(locale_for(setting, OS.get_locale()))
	TranslationServer.pseudolocalization_enabled = setting == "pseudo"
