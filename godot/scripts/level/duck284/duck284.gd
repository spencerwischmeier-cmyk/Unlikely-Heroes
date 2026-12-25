extends RefCounted
## duck284: hearing Dodger and Vesk in fights. A sidechain-style dip of Music (and, only if that is not enough, SFX)
## under a cast line while a fight is on, driven by what is actually in the mix: a spectrum analyser at the end of
## the Voice, Music and SFX buses reads the speech band (300-3400 Hz) every frame. When the bed (Music + SFX, which
## carries Amb and World) comes within TARGET dB of the voice in that band, Music dips up to MUSIC_MAX dB, then SFX up
## to SFX_MAX. Fast in, gentle out, so the music does not pump; in calm only a small Music dip (a670), nothing in cutscenes (they have
## their own full dip) or between lines. A fight = bots close or a fight/boss theme playing. Called from Snd._duck_process after voice176's dip (`--no-duck284`).
## The analysers are read-only taps (they do not change the sound); the logger (`--duck284-log`) reads them too.

const V176 := preload("res://scripts/level/voice176/voice176.gd")
const A670 := preload("res://scripts/level/a670/a670.gd")   # a670: a smaller dip under calm lines too
const A1138 := preload("res://scripts/level/a1138/a1138.gd")   # a1138: higher caps in a fight
const LO := 300.0
const HI := 3400.0
const TARGET := 6.0        # speech-band margin wanted over the bed, dB
const MUSIC_MAX := 6.0     # extra Music dip at most, dB (on top of Snd's 4 and voice176's 3 in a fight)
const SFX_MAX := 3.0       # extra SFX dip at most, dB, only once Music is at its cap
const ATTACK := 40.0       # dB/s
const RELEASE := 5.0       # dB/s (about 0.6 s back from a 3 dB dip)

static var ON := not OS.get_cmdline_user_args().has("--no-duck284")
static var _taps := {}          # bus name -> effect index of its analyser
static var _ready := false
static var md := 0.0            # Music dip now, dB
static var sd := 0.0            # SFX dip now, dB
static var _venv := -200.0      # voice speech-band envelope (peak hold, slow fall)

## add the analyser taps (once; also when the fix is off, for the logger)
static func ensure() -> bool:
	if _ready: return not _taps.is_empty()
	_ready = true
	for b in ["Voice", "Music", "SFX"]:
		var i := AudioServer.get_bus_index(b)
		if i < 0: _taps.clear(); return false
		var a := AudioEffectSpectrumAnalyzer.new(); a.buffer_length = 0.5; a.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_1024
		AudioServer.add_bus_effect(i, a)
		_taps[b] = AudioServer.get_bus_effect_count(i) - 1
	return true

## speech-band level of a bus right now, dB (relative; the same scale for every bus)
static func band(b: String, lo := LO, hi := HI) -> float:
	if not _taps.has(b): return -200.0
	var i := AudioServer.get_bus_index(b)
	var k: int = _taps[b]
	if i < 0 or k >= AudioServer.get_bus_effect_count(i) or not (AudioServer.get_bus_effect(i, k) is AudioEffectSpectrumAnalyzer):
		_ready = false; _taps.clear(); return -200.0      # the bus layout was rebuilt: tap again next frame
	var inst := AudioServer.get_bus_effect_instance(i, k) as AudioEffectSpectrumAnalyzerInstance
	if inst == null: return -200.0
	var m := inst.get_magnitude_for_frequency_range(lo, hi, AudioEffectSpectrumAnalyzerInstance.MAGNITUDE_AVERAGE)
	return linear_to_db(maxf(maxf(m.x, m.y), 1e-10))

static func psum(a: float, b: float) -> float:
	return 10.0 * log(pow(10.0, a / 10.0) + pow(10.0, b / 10.0)) / log(10.0)

## a fight is on: bots close (voice176), or a fight theme still plays (the call as it starts, the wave-clear and
## fight-end lines after the last bot drops, which the bot check alone reads as calm)
static func fighting(snd: Node) -> bool:
	var t: String = snd.track
	return V176.fight_on() or t.begins_with("combat_") or t.begins_with("boss")

## after Snd._duck_process / voice176.duck have set the bus amplifiers for this frame
static func process(snd: Node, dt: float) -> void:
	if not ON: return
	if not ensure(): return
	var want_m := 0.0
	var want_s := 0.0
	var fight: bool = fighting(snd)
	var live: bool = snd.talking() and not Game.input_locked and (fight or A670.ON)
	var m_max: float = (A1138.MUSIC if A1138.ON else MUSIC_MAX) if fight else A670.CALM_MAX
	var s_max: float = A1138.SFX if A1138.ON else SFX_MAX
	if live:
		var v := band("Voice")
		_venv = maxf(v, _venv - 8.0 * dt)
		# what the bed would be without this frame's dips (the taps sit after the amplifiers)
		var m := band("Music") + md
		var s := band("SFX") + sd
		if _venv > -120.0:
			while want_m < m_max and _venv - psum(m - want_m, s) < TARGET: want_m += 0.5
			while fight and want_m >= m_max and want_s < s_max and _venv - psum(m - want_m, s - want_s) < TARGET: want_s += 0.5
	else:
		_venv = -200.0
	md = move_toward(md, want_m, dt * (ATTACK if want_m > md else RELEASE))
	sd = move_toward(sd, want_s, dt * (ATTACK if want_s > sd else RELEASE))
	if md > 0.001:
		var e = snd.bus_fx("Music", "AudioEffectAmplify")
		if e: e.volume_db -= md
	if sd > 0.001:
		var e2 = snd.bus_fx("SFX", "AudioEffectAmplify")
		if e2: e2.volume_db -= sd
