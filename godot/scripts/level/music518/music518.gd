extends RefCounted
## music518: a theme that comes back picks up where it left off without a stall (PC). A faded-out area or fight theme was
## stopped, and play(pos) then had the game look its place up in the compressed file, three times over with music495's
## layers. It now waits paused at that place, and coming back only lets it go on. The area sound beds do the same: they
## started at a random place each time, now only the first time. Phones keep the old way: a waiting theme keeps its
## decoder in memory. `--no-music518` = off.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-music518") and not Device.phone()
const MARK := &"m518"      # on a player this file paused (a pause menu's hold has no mark)

static func resumes(t: String) -> bool:
	return t.begins_with("area_") or t.begins_with("combat_") or t == "shop"

## the player has faded out: wait at this place. true = done, false = the caller stops it
static func park(p: AudioStreamPlayer) -> bool:
	if not ON: return false
	p.stream_paused = true
	p.set_meta(MARK, true)
	return true

static func parked(p: AudioStreamPlayer) -> bool:
	return ON and p.has_meta(MARK) and p.stream_paused

## true = it was waiting and goes on
static func go_on(p: AudioStreamPlayer) -> bool:
	if not ON or not p.has_meta(MARK): return false
	p.remove_meta(MARK)
	if not p.stream_paused or not p.has_stream_playback(): return false
	p.stream_paused = false
	return true
