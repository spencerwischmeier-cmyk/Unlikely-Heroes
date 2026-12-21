extends RefCounted
## voice496: the flattest citizen shouts (screams, whoas, gasps, cheers, thanks) and Crew Chief megaphone orders,
## re-recorded with a direction from their moment (same words, same voices). Off with `--no-voice496`.
## The new takes are audio/voice/v496/<id>.ogg, made by art/voice_voice496.py. Snd.vpath asks path() (the crowd, the
## chief's megaphone and the gust gasps now load through Snd.vpath); vo282.db skips its trim for them, because each new
## file is already levelled to the old one's loudness plus that trim.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-voice496")
const DIR := "res://audio/voice/v496/"

## the new take of a line, or "" (off, or no new take)
static func path(id: String) -> String:
	if not ON: return ""
	var p := DIR + id + ".ogg"
	return p if ResourceLoader.exists(p) else ""
