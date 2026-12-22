extends RefCounted
## hold517: the voice hold's silence (snd.gd _play_hold) is one clip kept for good, started so far in that what is left
## of it is the hold. It used to be a new clip per call, ten a second while the crew bots' subtitles have the floor
## (story495). Handing a new clip its samples makes the game wait for the sound mixer; starting a clip does not.
## Same length of silence, same `finished`. A hold longer than the clip goes on from `finished`, as an extended hold
## always did. `--no-hold517` = the old way.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-hold517")
const SECS := 14.0        # the longest hold in level 1 is about 11 s
const RATE := 4000        # 8 bit, 56 KB
static var _clip: AudioStreamWAV

static func clip() -> AudioStreamWAV:
	if _clip == null:
		_clip = make(SECS)
	return _clip

static func make(sec: float) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_8_BITS; w.mix_rate = RATE
	var d := PackedByteArray(); d.resize(int(sec * RATE)); d.fill(0)
	w.data = d
	return w

## silence on `p` for the next `rem` seconds
static func play(p: AudioStreamPlayer, rem: float) -> void:
	p.stream = clip()
	p.play(maxf(0.0, SECS - rem))
