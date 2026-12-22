extends RefCounted
## voice495: the flattest level 1 in-game lines, re-recorded with a direction from their moment (same words, same
## voices). Off with `--no-voice495` (the old takes play again; both sets of files stay in the project).
## The new takes are audio/voice/v495/<id>.ogg, made by art/voice_voice495.py: warnings that sounded calm (low hull,
## the red ring, the shockwaves, the live floor, the first Plated Roller), the Crew Chief going down, fight starts and
## shot ratings, the turbine and gardens story lines, Gizmart, Mabbet and four of Vesk's fight barks.
## Snd.vpath asks path() first; vo282.db skips its per-line trim for them (it was measured on the old file, and the
## new ones are already levelled to -17 LUFS); acting.gd reads their loudness envelopes from audio/voice_env_v495.json.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-voice495")
const DIR := "res://audio/voice/v495/"
static var _dome: bool = preload("res://scripts/hero_pick.gd").dome()

## the new take of a line, or "" (off, no new take, or a hero line while the old Vesk voice is picked)
static func path(id: String) -> String:
	if not ON or (not _dome and id.begins_with("vesk_")): return ""
	var p := DIR + id + ".ogg"
	return p if ResourceLoader.exists(p) else ""
