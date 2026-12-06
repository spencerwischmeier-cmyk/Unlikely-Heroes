extends RefCounted
## mix63 (2026-12-06): the sound re-balance after the new ambience (snd50: ambient emitters, prop sounds) and the in-play
## dialogue (lines61) landed on top of mix53. Measured in context with `--mix63-cap=<moment>=out.wav` (systems/mix63_capture.gd;
## docs/audio_mix.md has the before/after table): with panic sirens, crowd walla, the area beds, the emitters and the prop
## loops all up at once the non-music floor of a stroll sat near -17 LUFS (the cast speaks at -17.5), so a line only just
## cleared it. This trims the buses that carry the ambience and dips them more under a line. `--no-mix63` drops it (mix53 only).
##   - AMB_TRIM / WORLD_TRIM: a fixed dB on the Amb and World buses (everything on them was levelled one by one, but they add up)
##   - under a line: Amb, World and SFX dip a little more again (in play; a cutscene already has mix53's deeper dips)
##   - master limiter ceiling -0.8 -> -1.0 dB (true peak stays under it between samples too)
##   - the same dip eases in as the line starts (Snd.duck already does), nothing here has its own timers
## Called at the end of Mix53.process (the amplifiers are rewritten by Snd every frame, so this subtracts after it).

static var on: bool = not OS.get_cmdline_user_args().has("--no-mix63")

## dev: --mix63-<name>=<dB> overrides a constant for level sweeps (amb, world, ambv, worldv, sfxv)
static func _arg(n: String, d: float) -> float:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--mix63-%s=" % n): return float(a.get_slice("=", 1))
	return d

static var AMB_TRIM := _arg("amb", 0.0)           # dB, always. Spencer 2026-12-06: -9 lost the panic, so the bed is back at full level (beds, sirens, crowd walla, flyby)
static var WORLD_TRIM := _arg("world", -3.0)        # dB, always (3D one-shots, prop loops, area reverb sends)
static var AMB_VOICE_EXTRA := _arg("ambv", 6.0)    # dB more under a line in play (on top of Snd 3.5 + mix53 3.0)
static var WORLD_VOICE_EXTRA := _arg("worldv", 4.0)
static var SFX_VOICE_EXTRA := _arg("sfxv", 2.5)

const CEILING := -1.0           # dB, master limiter ceiling (mix53: -0.8; the fight capture read -0.7 dBTP between samples)
static var _lim := false

static func process(snd: Node, _dt: float) -> void:
	if not on: return
	if not _lim:
		_lim = true
		for k in AudioServer.get_bus_effect_count(0):
			var e := AudioServer.get_bus_effect(0, k)
			if e is AudioEffectHardLimiter: e.ceiling_db = CEILING
	var d: float = snd.duck
	var cut: bool = Game.input_locked
	var a = snd.bus_fx("Amb", "AudioEffectAmplify")
	if a: a.volume_db += AMB_TRIM - (0.0 if cut else AMB_VOICE_EXTRA * d)
	var w = snd.bus_fx("World", "AudioEffectAmplify")
	if w: w.volume_db = WORLD_TRIM - (0.0 if cut else WORLD_VOICE_EXTRA * d)
	var s = snd.bus_fx("SFX", "AudioEffectAmplify")
	if s and not cut: s.volume_db -= SFX_VOICE_EXTRA * d
