extends Node
## music239 dev logger (`--music239-log[=out.txt]`; run with --no-title --story-auto --no-cutscenes --flow-pace --flow-log):
## every 0.1 s it reads Snd's music state (the track asked for, every track's fade, where each started) and the
## director's (area, combat, calm), and logs every music change as a timeline row: time, zone, from -> to, why
## (area / combat on / combat off / cutscene / boss / shop / calm), the fade length, and where the new track
## started (top or resumed). Flags, printed in the row and counted at exit:
##   CUT      the switch faded in under CUT_S
##   TOP      a track that played in the last RESTART_S seconds started again from the top (short re-entry)
##   FLIP     the music went back to the track it left within FLIP_S (two themes see-sawing)
##   OVERLAP  two tracks above half level for more than OVERLAP_S
##   GAP      no track above 10 % for more than GAP_S outside cutscenes
##   STAY     combat music still playing STAY_S after the last bot within 30 m was gone
##   STING/V  a stinger started while a cast line was playing
## Headless has no mixer: this reads the fades Snd computes, which is what is heard.

const CUT_S := 0.8
const RESTART_S := 90.0
const FLIP_S := 12.0
const OVERLAP_S := 3.5
const GAP_S := 1.5
const STAY_S := 8.0
var out := ""
var rows: Array = []
var counts := { CUT = 0, TOP = 0, FLIP = 0, OVERLAP = 0, GAP = 0, STAY = 0, STING_V = 0, changes = 0 }
var t := 0.0
var _acc := 0.0
var _track := ""
var _prev := ""
var _prev_t := -99.0
var _played := {}      # track -> last time it was audible
var _overlap_t := 0.0
var _gap_t := 0.0
var _stay_t := 0.0
var _sting_pos := 0.0
var _done := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--music239-log="): out = a.substr(15)

func _zone() -> String:
	return Game.story.current_id() if Game.story and Game.story.has_method("current_id") else ""

func _why(from: String, to: String) -> String:
	var d = Snd.director
	if to.begins_with("cut") or from.begins_with("cut"): return "cutscene"
	if to.begins_with("boss") or from.begins_with("boss"): return "boss"
	if to == "shop" or from == "shop": return "shop"
	if to.begins_with("combat_"): return "combat on"
	if from.begins_with("combat_"): return "combat off"
	if to.ends_with("_calm") and not from.ends_with("_calm") and from.trim_suffix("_calm") == to.trim_suffix("_calm"): return "calm"
	if d and from.begins_with("area_") and to.begins_with("area_"): return "area %s" % d.area
	return "-"

func _row(s: String) -> void:
	var line := "%7.1f  %-12s %s" % [t, _zone(), s]
	rows.append(line)
	print("[music239] ", line)

func _process(dt: float) -> void:
	if _done: return
	t += dt; _acc += dt
	if _acc < 0.1: return
	var step := _acc; _acc = 0.0
	var tr: Dictionary = Snd.tracks
	var cur: String = Snd.track
	# switches
	if cur != _track:
		counts.changes += 1
		var fade := 1.0 / maxf(float(tr[cur].rate), 0.001) if tr.has(cur) else 0.0
		var pos: float = (tr[cur].p as AudioStreamPlayer).get_playback_position() if tr.has(cur) and is_instance_valid(tr[cur].p) else 0.0
		var flags := ""
		if cur != "" and fade < CUT_S: flags += " CUT"; counts.CUT += 1
		if cur != "" and pos < 0.6 and _played.has(cur) and t - float(_played[cur]) < RESTART_S: flags += " TOP"; counts.TOP += 1
		if cur == _prev and t - _prev_t < FLIP_S: flags += " FLIP"; counts.FLIP += 1
		_row("%-18s -> %-18s %-12s fade %.1f s, %s%s" % [_track if _track != "" else "(none)", cur if cur != "" else "(none)", _why(_track, cur), fade,
			"from the top" if pos < 0.6 else "resumed at %.0f s" % pos, flags])
		_prev = _track; _prev_t = t
		_track = cur
	# levels
	var above := 0
	var total := 0.0
	for k in tr:
		var f: float = tr[k].fade
		total += f
		if f > 0.5: above += 1
		if f > 0.1: _played[k] = t
	if above >= 2: _overlap_t += step
	else:
		if _overlap_t > OVERLAP_S: _row("OVERLAP two tracks above half for %.1f s" % _overlap_t); counts.OVERLAP += 1
		_overlap_t = 0.0
	if total < 0.1 and not Game.input_locked and Snd.music_name != "": _gap_t += step
	else:
		if _gap_t > GAP_S: _row("GAP no music for %.1f s" % _gap_t); counts.GAP += 1
		_gap_t = 0.0
	var d = Snd.director
	if cur.begins_with("combat_") and d and d.has_method("_bots_near") and Game.player and int(d._bots_near(Game.player.global_position)) == 0: _stay_t += step
	else:
		if _stay_t > STAY_S: _row("STAY combat music %.1f s after the last bot near" % _stay_t); counts.STAY += 1
		_stay_t = 0.0
	# stings
	var sp: AudioStreamPlayer = Snd.sting_player
	if sp and sp.playing:
		var p := sp.get_playback_position()
		if p < _sting_pos - 0.05 or _sting_pos == 0.0:
			var talking: bool = Snd.talking()
			if talking: counts.STING_V += 1
			_row("sting %s%s" % [sp.stream.resource_path.get_file().get_basename(), "  STING/V over a line" if talking else ""])
		_sting_pos = p
	else: _sting_pos = 0.0

func _exit_tree() -> void:
	if _done: return
	_done = true
	var s := "[music239] changes %d | CUT %d TOP %d FLIP %d OVERLAP %d GAP %d STAY %d STING/V %d" % [counts.changes, counts.CUT, counts.TOP,
		counts.FLIP, counts.OVERLAP, counts.GAP, counts.STAY, counts.STING_V]
	var m := get_parent().get_node_or_null("Music239")
	if m != null: s += " (music239 trimmed %d of them by 6 dB)" % int(m.get("under"))
	print(s)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(rows) + "\n" + s + "\n")
