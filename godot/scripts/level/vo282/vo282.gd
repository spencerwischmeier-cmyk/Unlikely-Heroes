extends RefCounted
## vo282: voice lines at an even level. Off with `--no-vo282`.
## Every voiced line's file loudness (integrated LUFS, true peak: ffmpeg ebur128) plus the volume its player gives it
## (Snd's voice channel with voice176's Vesk lift, the crowd's shouts, the plaza / panic / yard PA, the crew chief,
## liberated citizens) was compared with the same speaker's other lines. vo282_gains.json holds a per-line trim in dB
## (made by tools/vo282_gains.py from the measurements; see /mnt/project-files/manager/vo282/report.md):
##   - a line more than 1 dB off its speaker's median is brought back to 1 dB of it (a [quiet / soft / muttering / low /
##     whispered] delivery may stay up to 3 dB under, a [shouted / furious / panicking / cheering] one 2 dB over);
##   - lifts stop at +4 dB and at +1 dBTP over the file's true peak (the Voice bus compressor and the master limiter
##     sit above that), short lines (< 0.8 s) move at most 3 dB;
##   - cast speakers on the voice channel more than 1 dB off Dodger's median are moved to 1 dB of it (the courier,
##     the shopkeeper, the dockhand); Vesk keeps voice176's deliberate +2 dB lift.
## Files, the helmet / PA effects and every other volume are untouched. `db(id)` is read where each player starts a line.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-vo282")
static var _g := {}
static var _loaded := false

static func db(id: String) -> float:
	if not ON or preload("res://scripts/level/voice495/voice495.gd").path(id) != "" or preload("res://scripts/level/voice496/voice496.gd").path(id) != "": return 0.0   # voice495 / voice496 takes are already level
	if not _loaded:
		_loaded = true
		var f := FileAccess.open("res://scripts/level/vo282/vo282_gains.json", FileAccess.READ)
		if f:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary: _g = d
	return float(_g.get(id, 0.0))

## the same for a stream (its file name is the line id)
static func of(s: AudioStream) -> float:
	return db(s.resource_path.get_file().get_basename()) if s and s.resource_path != "" else 0.0
