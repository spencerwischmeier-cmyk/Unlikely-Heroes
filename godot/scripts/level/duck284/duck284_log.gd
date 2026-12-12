extends Node
## duck284 logger (`--duck284-log`; with `--no-title --story-auto --no-cutscenes` or any play). Reads the real mix:
## spectrum taps at the end of the Voice, Music and SFX buses (after the Voice compressor and every dip), speech band
## 300-3400 Hz, every frame while the cast voice player (Snd.voice_player) speaks. One row per line when it ends:
##   [duck284] LINE id who fight dur n voice music sfx margin p10 masked md sd
##   voice/music/sfx  median speech-band level while the voice is active (within 12 dB of the line's loudest frame)
##   margin           median of voice - (music + sfx) over those frames; p10 its 10th percentile
##   masked           share of active frames with the bed within 3 dB of the voice (or over it)
##   md / sd          mean duck284 Music / SFX dip while the line played
## Levels are relative (FFT magnitudes), the same scale for every bus, so only the differences mean anything.

const D := preload("res://scripts/level/duck284/duck284.gd")
const V176 := preload("res://scripts/level/voice176/voice176.gd")
var cur := ""
var fight := false
var t0 := 0
var rows: Array = []
var n_lines := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000

func _process(_dt: float) -> void:
	if not D.ensure(): return
	var vp: AudioStreamPlayer = Snd.voice_player
	var on: bool = vp != null and vp.playing and vp.stream != null and not (vp.stream is AudioStreamWAV) and not Game.input_locked
	var id: String = vp.stream.resource_path.get_file().get_basename() if on else ""
	if cur != "" and id != cur: _flush()
	if not on: return
	if cur == "":
		cur = id; rows = []; t0 = Time.get_ticks_msec(); fight = D.fighting(Snd)
	rows.append([D.band("Voice"), D.band("Music"), D.band("SFX"), D.md, D.sd])

static func med(a: Array) -> float:
	if a.is_empty(): return 0.0
	var b := a.duplicate(); b.sort(); return b[b.size() / 2]

func _flush() -> void:
	var vmax := -200.0
	for r in rows: vmax = maxf(vmax, r[0])
	var act: Array = rows.filter(func(r): return r[0] > -120.0 and r[0] >= vmax - 12.0)
	if act.size() >= 3:
		var vs: Array = []; var ms: Array = []; var ss: Array = []; var mg: Array = []
		var masked := 0; var mds := 0.0; var sds := 0.0
		for r in act:
			var bed: float = D.psum(r[1], r[2])
			vs.append(r[0]); ms.append(r[1]); ss.append(r[2]); mg.append(r[0] - bed)
			if r[0] - bed < 3.0: masked += 1
		for r in rows: mds += r[3]; sds += r[4]
		var smg := mg.duplicate(); smg.sort()
		n_lines += 1
		print("[duck284] LINE\t%s\t%s\t%s\t%.2f\t%d\t%.1f\t%.1f\t%.1f\t%.1f\t%.1f\t%.2f\t%.1f\t%.1f" % [cur, V176.speaker_of(cur),
			"fight" if fight else "calm", (Time.get_ticks_msec() - t0) / 1000.0, act.size(), med(vs), med(ms), med(ss), med(mg),
			smg[int(smg.size() * 0.1)], float(masked) / act.size(), mds / rows.size(), sds / rows.size()])
	cur = ""
