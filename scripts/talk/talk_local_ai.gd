class_name TalkLocalAI
extends RefCounted
## Where the optional offline AI lives (#383, spec §6) and whether it can run here.
## - `local_ai/` (whisper.cpp, llama.cpp, weights) sits beside the exported .exe,
##   or in the project folder for editor and dev runs (tools/fetch_local_ai.sh).
## - best-tts-godot (Kokoro voices) is an addon inside the .pck. CI and players
##   without it have neither, so nothing here names its classes: the script is
##   loaded by path, and every caller degrades to subtitles only.

const TTS_SCRIPT := "res://addons/best-tts/best_tts.gd"
const WHISPER_EXE := "bin/whisper/whisper-cli.exe"
## tiny.en first (#383: the same transcripts as base.en on short orders at half
## the time, ~0.3 s vs ~0.65 s resident on the dev PC); base.en when a checkout
## or build only has that.
const WHISPER_MODEL := "models/ggml-tiny.en.bin"
const WHISPER_MODEL_FALLBACK := "models/ggml-base.en.bin"
## Spike (spec §10): the addon's defaults (512 nodes per GPU submit, 160-phoneme
## chunks) hitch frames by ~385 ms while two voices synthesise; 64/64 kept p95
## at 57 ms in an empty scene.
const TTS_SUBMIT_NODES := 64
const TTS_CHUNK_PHONEMES := 64

static var _tts: Script = null
static var _tts_checked := false


## Pure: the local_ai folder to use, given where the game runs from. An exported
## build looks beside its executable; a dev run in the project folder.
static func pick_dir(exported: bool, exe_dir: String, project_dir: String) -> String:
	return exe_dir.path_join("local_ai") if exported else project_dir.path_join("local_ai")


## The absolute local_ai folder for this run (it may not exist).
static func dir() -> String:
	var exported := OS.has_feature("template")
	return pick_dir(exported, OS.get_executable_path().get_base_dir(), ProjectSettings.globalize_path("res://").trim_suffix("/"))


static func whisper_exe() -> String:
	return dir().path_join(WHISPER_EXE)


static func whisper_model() -> String:
	return pick_model(FileAccess.file_exists(dir().path_join(WHISPER_MODEL)), dir())


## The model for long recordings (base.en: more accurate on long or unusual
## sentences), or "" when it's missing or would be the same as whisper_model().
static func whisper_model_long() -> String:
	var long := dir().path_join(WHISPER_MODEL_FALLBACK)
	return long if FileAccess.file_exists(long) and long != whisper_model() else ""


## Pure: tiny.en when it's there, else base.en.
static func pick_model(tiny_present: bool, root: String) -> String:
	return root.path_join(WHISPER_MODEL if tiny_present else WHISPER_MODEL_FALLBACK)


## whisper.cpp and its model are both present (Windows only for now).
static func stt_available() -> bool:
	return OS.get_name() == "Windows" and FileAccess.file_exists(whisper_exe()) and FileAccess.file_exists(whisper_model())


## The best-tts-godot facade script (BestTTS), or null when the addon is absent.
static func tts_script() -> Script:
	if not _tts_checked:
		_tts_checked = true
		if ResourceLoader.exists(TTS_SCRIPT):
			_tts = load(TTS_SCRIPT) as Script
	return _tts


## Local speech synthesis can run: the addon is here and there's a GPU device
## (best-tts runs compute shaders; headless and Compatibility have none).
static func tts_available() -> bool:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_rendering_device() == null:
		return false
	return tts_script() != null


## Applies our engine settings and starts loading the model (call during level
## load: warm-up takes ~3 s on its own thread). Safe to call more than once.
static func warm_up_tts() -> bool:
	var s := tts_script()
	if s == null or not tts_available():
		return false
	s.call("configure", func(tts: Object) -> void:
		tts.set("gpu_submit_nodes", TTS_SUBMIT_NODES)
		tts.set("chunk_phonemes", TTS_CHUNK_PHONEMES))
	s.call("warm_up")
	return true
