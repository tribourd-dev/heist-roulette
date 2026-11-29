class_name Palette
extends RefCounted
## Signal colours (#94). With the colour-blind setting on, red/green pairs become
## Okabe-Ito colours that stay apart for red-green colour blindness: sky blue for
## good / loyal, vermillion for danger, yellow for chaos. Colour is never the
## only signal anyway: every coloured line also says what it means in words.
##
## Each function takes `colorblind` (pure, for tests); enabled() reads the setting.

const NORMAL_GOOD := Color(0.4, 1.0, 0.5)
const NORMAL_DANGER := Color(1.0, 0.3, 0.3)
const NORMAL_CHAOS := Color(1.0, 0.85, 0.25)
const SAFE_GOOD := Color(0.34, 0.71, 0.91)    # Okabe-Ito sky blue
const SAFE_DANGER := Color(0.9, 0.42, 0.05)   # Okabe-Ito vermillion, a touch brighter on dark UI
const SAFE_CHAOS := Color(0.94, 0.89, 0.26)   # Okabe-Ito yellow


## Whether the colour-blind setting is on (false outside the game, e.g. tests).
static func enabled() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var settings: Node = tree.root.get_node_or_null("Settings") if tree else null
	return settings != null and bool(settings.get_value("colorblind"))


static func good(colorblind: bool) -> Color:
	return SAFE_GOOD if colorblind else NORMAL_GOOD


static func danger(colorblind: bool) -> Color:
	return SAFE_DANGER if colorblind else NORMAL_DANGER


static func loyal(colorblind: bool) -> Color:
	return good(colorblind)


static func chaos(colorblind: bool) -> Color:
	return SAFE_CHAOS if colorblind else NORMAL_CHAOS
