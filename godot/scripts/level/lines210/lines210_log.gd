extends Node
## lines210: story line timing log (`--lines210-log`, best with --story-auto). For every cast line that asks
## Snd.voice(): when it was asked for, when it started (or that it was dropped / cleared before it played), its
## priority, the story zone and fight state at both times and whether a cutscene was on. One line each:
##   [l210] START <id> p<prio> <speaker> late <s> zone <req>-><now> fight <req>-><now> cut <cutscene>
##   [l210] DROP <id> p<prio> <speaker> zone <z>            (voice176 said no)
##   [l210] LOST <id> p<prio> <speaker> waited <s> zone ...  (left the queue without playing: a cutscene cleared it)
## art/lines210_report.py-style parsing lives in the report (see /mnt/project-files/manager/lines210/).

const V176 := preload("res://scripts/level/voice176/voice176.gd")
var seen := 0
var pending := {}      # id -> {t, pr, who, zone, fight}
var cs: Node
## `--l210-pace=<wave s>,<walk s>`: story-auto clears a wave in 0.5 s and teleports to the next zone at once, so
## every line piles up; this holds it like a player would (each wave lasts <wave s>, each walk <walk s>)
var pace := Vector2.ZERO
var _st_key := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	V176.log_on = true
	Snd.line_started.connect(_started)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--l210-pace="):
			var v := a.substr(12).split(",")
			pace = Vector2(float(v[0]), float(v[1]) if v.size() > 1 else float(v[0]))

func _ctx() -> Dictionary:
	var st = Game.story
	if cs == null or not is_instance_valid(cs): cs = get_tree().root.find_child("Cutscenes", true, false)
	return { zone = int(st.index) if st else -1, fight = bool(st.active) if st else false, cut = str(cs.playing) if cs and "playing" in cs else "" }

func _sync() -> void:
	while seen < V176.rec.size():
		var r: Array = V176.rec[seen]; seen += 1
		if r[1] != "snd": continue
		var c := _ctx()
		if r[5]: pending[r[4]] = { t = float(r[0]), pr = int(r[3]), who = str(r[2]), zone = c.zone, fight = c.fight, cut = c.cut }
		else: print("[l210] DROP %s p%d %s zone %d fight %s cut '%s'" % [r[4], r[3], r[2], c.zone, c.fight, c.cut])

func _started(id: String, sp: String, _txt: String) -> void:
	_sync()
	var c := _ctx()
	var t := V176.now()
	var p = pending.get(id)
	if p == null:
		print("[l210] DIRECT %s %s at %.1f zone %d fight %s cut '%s'" % [id, sp, t, c.zone, c.fight, c.cut])
		return
	pending.erase(id)
	print("[l210] START %s p%d %s late %.1f at %.1f zone %d->%d fight %s->%s cut '%s'->'%s'" % [id, p.pr, p.who, t - float(p.t), t, p.zone, c.zone, p.fight, c.fight, p.cut, c.cut])

func _process(_dt: float) -> void:
	_sync()
	var st = Game.story
	if pace != Vector2.ZERO and st and st.debug_auto:
		var k := "%d %s %d %d" % [st.index, st.active, st.wave, st.switched]
		if k != _st_key:
			_st_key = k
			st.debug_t = pace.x if st.active else pace.y
			print("[l210] pace %s: %.0f s" % [k, st.debug_t])
	if pending.is_empty(): return
	var playing_id := ""
	if Snd.voice_player and Snd.voice_player.playing and Snd.voice_player.stream and not (Snd.voice_player.stream is AudioStreamWAV):
		playing_id = Snd.voice_player.stream.resource_path.get_file().get_basename()
	var c := _ctx()
	for id in pending.keys():
		if Snd.voice_queue.has(id) or id == playing_id: continue
		var p: Dictionary = pending[id]
		if V176.now() - float(p.t) < 0.5: continue
		pending.erase(id)
		print("[l210] LOST %s p%d %s waited %.1f zone %d->%d cut '%s'->'%s'" % [id, p.pr, p.who, V176.now() - float(p.t), p.zone, c.zone, p.cut, c.cut])
