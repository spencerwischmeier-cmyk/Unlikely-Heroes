extends RefCounted
## a889 (2026-12-23, PC): the loudest moments of the story, recorded as the player hears them. `--no-a889` = off.
## The very loudest were not the explosions but two menu clicks in the ending, as Nana Quill's call comes in: ui_select is a bright
## 7 to 11 kHz click and played at a menu's level right after a quiet line, 8 LU over the voices. In a scene it now sits at their level.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-a889") and not Device.phone()
const SCENE := {"ui_select": -8.0}      # dB, while a cutscene plays

## Snd.play: the level for key n
static func at_play(n: String, db: float) -> float:
	if not ON or not SCENE.has(n) or Game.main == null or Game.main.get_tree().paused: return db      # (paused: that click is the pause menu's)
	var cs: Node = Game.main.get_node_or_null("Cutscenes")
	return db + float(SCENE[n]) if cs != null and str(cs.playing) != "" else db
