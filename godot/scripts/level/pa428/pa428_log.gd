## pa428 logger (`--pa428-log=<tsv>`): every PA announcement (Skyharbor Authority docks PA, Gizmart's plaza ads,
## Grudd's yard PA, the mast speaker call) with where it played, the story stage, whether a cast line ran under it,
## and whether Vesk could hear it. `--pa428-secs=s` quits after s seconds and prints a SUMMARY.
extends Node

const V176 := preload("res://scripts/level/voice176/voice176.gd")
var path := "user://pa428.tsv"
var f: FileAccess
var srcs := {}       # name -> { node, player, max_d, playing, row }
var t := 0.0
var quit_at := -1.0
var _find_t := 0.0
var cast_id := ""
var plays: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pa428-log=") : path = a.get_slice("=", 1)
		if a.begins_with("--pa428-secs="): quit_at = float(a.get_slice("=", 1))
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_line("t\tev\tsrc\tid\tdist\tmaxd\tzone\tactive\tstage\tfight\tlocked\tcast\tover_s\tcast_ids\tvol\tloud_s\tdur")
	Snd.line_started.connect(_on_line)

func _on_line(id: String, who: String, _text: String) -> void:
	if who.to_lower() in ["skyharbor authority"]: return
	if id.begins_with("yard_pa") or id.begins_with("yard_") and who.to_lower().contains("grudd") and id.contains("_pa"): return
	if id == "m22_mast_pa":
		_row("start", "mast", id, Game.player.global_position if Game.player else Vector3.ZERO, 0.0, 0.0)
		return
	cast_id = id

func _stage() -> String:
	var s := []
	for z in ["docks", "mast", "yard_row"]:
		if Game.is_complete(z): s.append(z)
	var p = srcs.get("docks", {}).get("node")
	if p and is_instance_valid(p) and p.get("calm"): s.append("calm")
	return ",".join(s) if s.size() else "-"

func _zone() -> Array:
	var st = Game.story
	if st == null: return ["-", false]
	return [st.current_id(), bool(st.get("active"))]

func _find() -> void:
	if Game.level == null: return
	for n in Game.level.find_children("*", "Node", true, false):
		var sc: Script = n.get_script()
		if sc == null: continue
		var rp := sc.resource_path
		if rp.ends_with("panic/panic.gd") and not srcs.has("docks"): srcs["docks"] = { player = n.get("pa_player"), node = n }
		elif rp.ends_with("plaza/plaza_life.gd") and not srcs.has("plaza"): srcs["plaza"] = { player = n.get("_voice") }
		elif rp.ends_with("yard/yard_life.gd") and not srcs.has("yard"): srcs["yard"] = { player = n.get("pa_player") }
	for k in srcs:
		var s: Dictionary = srcs[k]
		if not s.has("playing"): s.playing = false; s.over = 0.0; s.ids = {}

func _physics_process(dt: float) -> void:
	t += dt
	_find_t -= dt
	if _find_t <= 0.0: _find_t = 1.0; _find()
	if get_tree().paused: return     # (a pause reads as not playing; the line carries on after it)
	var cast_on: bool = Snd.voice_player != null and Snd.voice_player.playing
	for k in srcs:
		var s: Dictionary = srcs[k]
		var pl = s.player
		if pl == null or not is_instance_valid(pl): continue
		var on: bool = pl.playing
		if on and not s.playing:
			s.over = 0.0; s.loud = 0.0; s.ids = {}; s.v0 = pl.volume_db; s.t0 = t
			s.id = String(pl.stream.resource_path).get_file().get_basename() if pl.stream else "?"
			_row("start", k, s.id, pl.global_position, pl.max_distance, pl.volume_db)
		if on and cast_on:
			s.over += dt; s.ids[cast_id] = true
			if pl.volume_db > float(s.get("v0", 0.0)) - 3.0: s.loud += dt
		if s.playing and not on:
			_row("end", k, s.get("id", "?"), pl.global_position, pl.max_distance, pl.volume_db, s.over, ",".join(s.ids.keys()), s.loud, t - float(s.get("t0", t)))
		s.playing = on
	if quit_at > 0.0 and t >= quit_at:
		quit_at = -1.0
		_summary(); get_tree().quit()

func _row(ev: String, src: String, id: String, pos: Vector3, maxd: float, vol: float, over := 0.0, ids := "", loud := 0.0, dur := 0.0) -> void:
	var d := Game.player.global_position.distance_to(pos) if Game.player and is_instance_valid(Game.player) else -1.0
	var z := _zone()
	var cast_on: bool = Snd.voice_player != null and Snd.voice_player.playing
	f.store_line("%.2f\t%s\t%s\t%s\t%.1f\t%.0f\t%s\t%d\t%s\t%d\t%d\t%s\t%.2f\t%s\t%.1f\t%.2f\t%.2f" % [t, ev, src, id, d, maxd, z[0], int(z[1]), _stage(),
		int(V176.fight_on()), int(Game.input_locked), cast_id if cast_on else "-", over, ids, vol, loud, dur])
	f.flush()
	if ev == "end": plays.append([src, id, over])

func _summary() -> void:
	var by := {}
	for p in plays:
		var k: String = p[0]
		if not by.has(k): by[k] = [0, 0]
		by[k][0] += 1
		if float(p[2]) > 0.3: by[k][1] += 1
	print("[pa428] SUMMARY %.0f s plays/overlapped %s" % [t, by])

func _exit_tree() -> void:
	if quit_at > 0.0: _summary()
