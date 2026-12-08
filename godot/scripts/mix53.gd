extends RefCounted
## mix53 (2026-12-05): the sound mix pass. Measured with art/mix53_measure.py (docs/audio_mix.md has the table and
## targets): the files themselves were already close per family (music -14.5..-17.5 LUFS, cast voices -17.5, ambience
## -20, combat -17), so this works on how the buses sit together while things play. `--no-mix53` drops all of it.
##   - dialogue priority: under a voice line SFX/World dip a little more than before and the Amb bus (beds, sirens,
##     crowd walla) a lot more; a cutscene line (Game.input_locked) goes deeper again than an in-game bark
##   - burst sidechain: the music dips up to 2.5 dB while the SFX bus peaks hot (a fight's blasters, a blast), quick
##     attack, slow release, never while a line plays (the dialogue duck already holds it); stops combat bursts
##     and the music stacking into the limiter
##   - per-track trims for the two music files off their family (the generic cutscene bed, the shop)
##   - the master limiter is made sure of (default_bus_layout has it; a scene that rebuilt the buses without it gets one)
## Called from snd.gd (_duck_process, _music_process, _setup_buses): the bus effects are the ones Snd already drives.
## Level table for NEW ambience (snd50's emitters): bus "Amb", wanted volume_db about -8 for a bed, -12 for a spot
## one-shot; 3D props on the "World" bus at -6..-12. Nothing in Amb needs its own dialogue ducking: it is done here.

static var on: bool = not OS.get_cmdline_user_args().has("--no-mix53")

const MUSIC_TRIM := {"cutscene": -1.5, "shop": 1.0}   # track -> dB (everything else sits within 1 dB of -15.5 LUFS)
const SFX_VOICE_EXTRA := 1.0        # dB more SFX dip under a line (gameplay); Snd already does 2.5
const SFX_CUT_EXTRA := 3.0          # ... in a cutscene
const AMB_VOICE_EXTRA := 3.0        # dB more Amb dip under a line; Snd already does 3.5
const AMB_CUT_EXTRA := 5.0
const SIDE_MAX := 2.5               # dB of music dip at the hottest SFX bursts
const SIDE_FROM := -9.0             # SFX bus peak (dBFS) where the dip starts
static var _side := 0.0
static var _sfx_i := -2
static var _checked := false

static func music_trim(track: String) -> float:
	return MUSIC_TRIM.get(track, 0.0) if on else 0.0

static func ensure_limiter() -> void:
	if not on or _checked: return
	_checked = true
	for k in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, k) is AudioEffectHardLimiter: return
	var l := AudioEffectHardLimiter.new(); l.ceiling_db = -0.8; l.pre_gain_db = 2.5; l.release = 0.12
	AudioServer.add_bus_effect(0, l)

## after Snd._duck_process set the Music/SFX/Amb amplifiers for this frame
static func process(snd: Node, dt: float) -> void:
	if not on: return
	ensure_limiter()
	var cut: bool = Game.input_locked
	var d: float = snd.duck
	var sf = snd.bus_fx("SFX", "AudioEffectAmplify")
	if sf: sf.volume_db -= (SFX_CUT_EXTRA if cut else SFX_VOICE_EXTRA) * d
	var a = snd.bus_fx("Amb", "AudioEffectAmplify")
	if a: a.volume_db -= (AMB_CUT_EXTRA if cut else AMB_VOICE_EXTRA) * d
	if _sfx_i == -2: _sfx_i = AudioServer.get_bus_index("SFX")
	var want := 0.0
	if _sfx_i >= 0 and d < 0.2:
		var pk := maxf(AudioServer.get_bus_peak_volume_left_db(_sfx_i, 0), AudioServer.get_bus_peak_volume_right_db(_sfx_i, 0))
		want = clampf((pk - SIDE_FROM) * 0.5, 0.0, SIDE_MAX)
	_side = move_toward(_side, want, dt * (30.0 if want > _side else 2.5))
	var m = snd.bus_fx("Music", "AudioEffectAmplify")
	if m: m.volume_db -= _side
	preload("res://scripts/mix63.gd").process(snd, dt)   # mix63: re-balance of the buses the ambience and in-play lines use
