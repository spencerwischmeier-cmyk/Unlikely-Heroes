extends Node
## a693 logger (`--a693-log=<tsv>`, with any fight run, e.g. --enemy-test=zone --story-from=plaza --et-bot --et-secs=90).
## Reads the real mix in the speech band and below (duck284's taps, plus one on Amb and one on World) while a fight is on, and
## with `--a693-alt` takes turns every TURN s inside the same fight between
##   off   a672's and a674's hooks at 0 dB
##   raw   both on, a693's fight rule off
##   on    everything as the game plays it
## (separate fights differ far more than the thing measured). A row a second: time, turn, theme, the director's combat, a fight by duck284, voice on,
## air, closed, wind lift, area bed dB, hum dB, dark, then Music, SFX, Amb, World in the speech band and Amb below 300 Hz.
## `--a693-say` has the cast say one line in every turn, the same one through each round (fights alone give few).
## At the end per turn: medians, and the cast voice's margin over Music + SFX (its active frames), median and worst tenth,
## and how many dB of that margin the ambience alone takes (fights are too different for the plain margins to show it).
const D := preload("res://scripts/level/duck284/duck284.gd")
const A672 := preload("res://scripts/level/a672/a672.gd")
const A674 := preload("res://scripts/level/a674/a674.gd")
const A693 := preload("res://scripts/level/a693/a693.gd")
const TURN := 7.0
const LINES := ["banter_antenna_farm_1", "banter_barge_1", "banter_cableway_1", "banter_bertha_2"]
const SKIP := 1.5
const BUSES := ["Music", "SFX", "Amb", "World"]
var f: FileAccess
var alt := OS.get_cmdline_user_args().has("--a693-alt")
var turns: PackedStringArray = ["on"]
var say := OS.get_cmdline_user_args().has("--a693-say")
var said_k := -1              # the turn a line was last said in
var turn_i := 0
var k := 0
var t := 0.0
var in_turn := 0.0
var w := 0.0
var n := 0
var acc: Array = []
var talk := false
var rows := {}                # turn -> [[music, sfx, amb, world, amb low], ...] without voice
var line: Array = []          # the line being said: [voice, bed, turn] a frame
var line_id := ""
var margins := {}             # turn -> [margin, ...]
var costs := {}               # turn -> what the ambience alone takes off the margin, dB a frame
var n672: Node
var n674: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1002
	for a in OS.get_cmdline_user_args(): if a.begins_with("--a693-log="): f = FileAccess.open(a.substr(11), FileAccess.WRITE)
	if alt: turns = ["off", "raw", "on"]
	_reset()

func _reset() -> void:
	w = 0.0; n = 0; talk = false; acc = [0.0, 0.0, 0.0, 0.0, 0.0]

func _tap() -> bool:
	if not D.ensure(): return false
	for b in ["Amb", "World"]:
		if D._taps.has(b): continue
		var i := AudioServer.get_bus_index(b)
		if i < 0: return false
		var a := AudioEffectSpectrumAnalyzer.new(); a.buffer_length = 0.5; a.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_1024
		AudioServer.add_bus_effect(i, a); D._taps[b] = AudioServer.get_bus_effect_count(i) - 1
	return true

func _take(turn: String) -> void:
	if n672 == null and A672.inst != null: n672 = A672.inst
	if n674 == null and A674.inst != null: n674 = A674.inst
	if is_instance_valid(n672): A672.inst = null if turn == "off" else n672
	if is_instance_valid(n674):
		A674.inst = null if turn == "off" else n674
	A693.ON = turn != "raw"

func _process(dt: float) -> void:
	t += dt
	if Snd.director == null or not is_instance_valid(Snd.director) or Game.player == null or not is_instance_valid(Game.player) or not _tap(): return
	var fight: bool = Snd.track.begins_with("combat_") or Snd.track.begins_with("boss")
	if not fight or Game.input_locked: _line(""); _reset(); return
	if alt:
		in_turn += dt
		if in_turn > TURN: in_turn = 0.0; turn_i += 1; k = (k + 1) % turns.size(); _reset()
		_take(turns[k])
		if in_turn < SKIP: _reset(); return
		if say and said_k != turn_i and in_turn > 2.5 and not Snd.talking():      # one line a turn, each line in every turn alike
			said_k = turn_i; Snd._ensure_voice(); Snd._voice_now(LINES[(turn_i / turns.size()) % LINES.size()])
	var turn := turns[k]
	for i in 4: acc[i] += pow(10.0, D.band(BUSES[i]) / 10.0)
	acc[4] += pow(10.0, D.band("Amb", 60.0, 300.0) / 10.0)
	var said: String = Snd.voice_player.stream.resource_path if Snd.talking() else ""
	_line(said)
	if said != "":
		talk = true
		var sfx := D.band("SFX")
		var bed: float = D.psum(D.band("Music"), sfx)
		var rest: float = D.psum(D.band("Music"), 10.0 * log(maxf(pow(10.0, sfx / 10.0) - pow(10.0, D.band("Amb") / 10.0), 1e-14)) / log(10.0))
		line.append([D.band("Voice"), bed, turn, maxf(bed - rest, 0.0)])
	n += 1; w += dt
	if w < 1.0: return
	var v: Array = acc.map(func(x): return 10.0 * log(maxf(x / n, 1e-14)) / log(10.0))
	var a := n674 if n674 != null else A674.inst
	if f: f.store_line("%.1f\t%s\t%s\t%d\t%s\t%d\t%.2f\t%.2f\t%.1f\t%.1f\t%.1f\t%.2f\t%s" % [t, turn, Snd.track, int(Snd.director.combat), str(D.fighting(Snd)), int(talk),
		a.air if a != null else 0.0, a.closed if a != null else 0.0, A674.wind_db(), A674.bed_db(Snd.director.area) + A672.bed_db(Snd.director.area), A674.hum_db() + A672.hum_db(),
		A672.inst.dark if A672.inst != null else 0.0, "\t".join(v.map(func(x): return "%.1f" % x))])
	if not talk: (rows.get_or_add(turn, []) as Array).append(v)
	_reset()

func _line(id: String) -> void:
	if id == line_id: return
	line_id = id
	var top := -200.0
	for r in line: top = maxf(top, r[0])
	for r in line: if r[0] > -120.0 and r[0] >= top - 12.0:
		(margins.get_or_add(r[2], []) as Array).append(r[0] - r[1]); (costs.get_or_add(r[2], []) as Array).append(r[3])
	line = []

static func _q(a: Array, q: float) -> float:
	if a.is_empty(): return 0.0
	var b := a.duplicate(); b.sort(); return b[int((b.size() - 1) * q)]

func _exit_tree() -> void:
	_line("")
	for turn in turns:
		var r: Array = rows.get(turn, [])
		var m: Array = margins.get(turn, [])
		print("[a693] %-4s %3d s: music %.1f effects %.1f ambience %.1f world %.1f ambience low %.1f | voice frames %d margin %.1f p10 %.1f under 3 dB %d%%, the ambience's part of that: median %.2f, worst tenth %.2f dB" % ([turn, r.size()] +
			range(5).map(func(i): return _q(r.map(func(x): return x[i]), 0.5)) + [m.size(), _q(m, 0.5), _q(m, 0.1), 100 * m.filter(func(x): return x < 3.0).size() / maxi(m.size(), 1), _q(costs.get(turn, []), 0.5), _q(costs.get(turn, []), 0.9)]))
	if f: f.close()
