extends Node
## dodgerctx405 dev logger (`--dodgerctx405-log=<file.tsv>`, `--dodgerctx405-tag=<x>`, `--dodgerctx405-secs=N` quits
## after N s): every Dodger line heard, with the game as it is when the line starts, and a flag when it doesn't fit.
## Row: t  id  kind  wait  age  hull  bots40  fight  ko  ride  cp_ago  flags  over  text
##   kind  = the bark / call set ("" = a story or zone line)
##   wait  = seconds the line sat in Snd's voice queue (0 = it started at once)
##   age   = seconds since the event it reacts to (hurt, fall, kill, find, level-up, the fight call's combat event); -1 n/a
##   flags = dodgerctx405.classify() (STALE, GONE, UNTRUE, KO, CP_CUE), plus REPEAT (same line within 60 s)
##   over  = what talked over it: W:<id>@<m> another voice (citizen, PA, vendor) within 25 m while it played,
##           CUT:<id> another cast line cut it off, CUTS:<id> it cut a cast line off
## Rows rewritten every 5 s (story-auto runs end by timeout). The last rows: #sum <flag> <n> and #gate <reason> <n>.

const D := preload("res://scripts/level/dodgerctx405/dodgerctx405.gd")
const V176 := preload("res://scripts/level/voice176/voice176.gd")
var out := "/tmp/dodgerctx405.tsv"
var tag := ""
var secs := 0.0
var t := 0.0
var rows: Array = []            # [fields...] (the last field "over" is filled while the line plays)
var sums := {}
var heard := {}                 # id -> t
var qseen := {}                 # queued id -> t first seen in the queue
var players: Array = []         # [player, last path, was playing]
var _scan: Array = []
var _scan_t := 0.0
var _w := 0.0
var cost_us := 0               # the gate's check (classify), summed over the lines judged
var cost_n := 0
var cur := -1                   # row index of the Dodger line playing now
var cur_stream: Object = null
var last_cast := ""             # id of the cast line playing now (any speaker)
var cast_end := 0.0             # when it would end

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1001
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dodgerctx405-log="): out = a.substr(19)
		elif a.begins_with("--dodgerctx405-tag="): tag = a.substr(19)
		elif a.begins_with("--dodgerctx405-secs="): secs = float(a.substr(20))
	Snd.line_started.connect(_line)
	print("[dodgerctx405] logging Dodger lines to %s (fix %s)" % [out, "on" if D.ON else "off"])

var t0 := -1.0
func _process(dt: float) -> void:
	if t0 < 0.0: t0 = D.now()
	t = D.now() - t0          # (real seconds: the voice player runs on real time; frame dt stalls through load hitches)
	D.tick()
	for id in Snd.voice_queue:
		if not qseen.has(id): qseen[id] = t
	# the Dodger line playing now: still the voice player's stream?
	if cur >= 0:
		var vp: AudioStreamPlayer = Snd.voice_player
		if vp == null or not vp.playing or vp.stream != cur_stream: cur = -1
	if last_cast != "" and (Snd.voice_player == null or not Snd.voice_player.playing): last_cast = ""
	_watch(dt)
	_w += dt
	if _w > 5.0: _w = 0.0; _write()
	if secs > 0.0 and t > secs: _write(); get_tree().quit()

func _exit_tree() -> void:
	_write()

func _line(id: String, sp: String, text: String) -> void:
	var was := last_cast
	var vp0: AudioStreamPlayer = Snd.voice_player
	if t > cast_end - 0.15: was = ""      # (the last line ran to its end: the next one just follows it)
	last_cast = id
	cast_end = t + (vp0.stream.get_length() if vp0 and vp0.stream else 0.0)
	if cur >= 0 and was != "" and was != id: _over(cur, "CUT:" + id)
	cur = -1
	if Game.hud and Game.hud.get("_cut_on") == true: return     # cutscene lines
	if sp != "dodger" and not id.begins_with("dodger"): return
	var c0 := Time.get_ticks_usec()
	var flags: Array = D.classify(id)
	cost_us += Time.get_ticks_usec() - c0; cost_n += 1
	if t - float(heard.get(id, -999.0)) < 60.0 and D.kind(id) != "": flags.append("REPEAT")
	heard[id] = t
	var wait := 0.0
	if qseen.has(id): wait = t - float(qseen[id]); qseen.erase(id)
	var k := D.kind(id)
	var age := -1.0
	if D.CALL_EV.has(k): age = D._ago("call:" + D.CALL_EV[k])
	elif D.EV_OF.has(k): age = D._ago(D.EV_OF[k])
	if age > 900.0: age = -2.0      # (its event never happened this run)
	var c = Game.combat
	var hull: int = int(c.get("hull")) if c and is_instance_valid(c) else -1
	for f in flags: sums[f] = int(sums.get(f, 0)) + 1
	sums["lines"] = int(sums.get("lines", 0)) + 1
	if k != "": sums["barks"] = int(sums.get("barks", 0)) + 1
	rows.append(["%.1f" % t, id, k, "%.1f" % wait, "%.1f" % age, str(hull), str(D._bots(40.0)), "F" if V176.fight_on() else "-",
		"K" if D.ko_busy() else "-", "R" if D._ride else "-", "%.1f" % minf(99.0, D._ago("cp")), ",".join(flags), "",
		text.replace("\t", " ").replace("\n", " ")])
	cur = rows.size() - 1
	cur_stream = Snd.voice_player.stream if Snd.voice_player else null
	if was != "" and was != id and Snd.voice_player: _over(cur, "CUTS:" + was)

func _over(i: int, what: String) -> void:
	var r: Array = rows[i]
	if (r[12] as String).contains(what.get_slice("@", 0)): return
	r[12] = what if r[12] == "" else r[12] + "," + what
	var key := what.get_slice(":", 0)
	sums["over_" + key] = int(sums.get("over_" + key, 0)) + 1

## every other voice player in the scene, found in slices (a whole-tree search is a long frame)
func _watch(dt: float) -> void:
	_scan_t -= dt
	if _scan.is_empty() and _scan_t <= 0.0:
		_scan_t = 3.0
		if get_tree().current_scene: _scan.append(get_tree().current_scene)
	var k := 0
	while not _scan.is_empty() and k < 400:
		var nd = _scan.pop_back()
		k += 1
		if not is_instance_valid(nd): continue
		for ch in nd.get_children(): _scan.append(ch)
		if (nd is AudioStreamPlayer or nd is AudioStreamPlayer3D) and nd != Snd.voice_player and not nd.has_meta("d405w"):
			nd.set_meta("d405w", true); players.append([nd, "", false])
	for i in range(players.size() - 1, -1, -1):
		var e: Array = players[i]
		var p = e[0]
		if not is_instance_valid(p): players.remove_at(i); continue
		var on: bool = p.playing
		var path: String = p.stream.resource_path if (on and p.stream) else ""
		if cur >= 0 and on and path.contains("/audio/voice/"):
			var d := 0.0
			if p is AudioStreamPlayer3D and Game.player: d = (p as Node3D).global_position.distance_to(Game.player.global_position)
			if d < 25.0: _over(cur, "W:%s@%d" % [path.get_file().get_basename(), int(d)])
		e[1] = path; e[2] = on

func _write() -> void:
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null: return
	var s := "t\tid\tkind\twait\tage\thull\tbots40\tfight\tko\tride\tcp_ago\tflags\tover\ttext\n"
	for r in rows: s += "\t".join(PackedStringArray(r)) + "\n"
	for k in sums: s += "#sum\t%s\t%d\n" % [k, sums[k]]
	for k in D.stats: s += "#gate\t%s\t%d\n" % [k, D.stats[k]]
	s += "#cost\tclassify_us_avg\t%.1f\n" % (float(cost_us) / maxi(cost_n, 1))
	s += "#tag\t%s\t%s\n" % [tag, "on" if D.ON else "off"]
	f.store_string(s)
