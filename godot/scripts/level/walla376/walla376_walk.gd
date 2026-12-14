extends Node
## walla376 walk driver: `--walla376-walk=panic|calm` (with --no-title --no-cutscenes --no-bots --no-capture and
## --walla376-log=<file>). Stands Vesk in the middle of every island of the level for DWELL s (real time) and quits.
## calm = the Crane Bot is down: panic._calm(), the director's calm flag (what boss_defeated does to the crowd and its
## sound), without the outro.
const DWELL := 10.0
const WARM := 2.0
var mode := "panic"
var spots: Array = []
var i := -1
var st := 0.0
var started := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--walla376-walk="): mode = a.substr(16)

func _process(dt: float) -> void:
	if Game.level == null or Game.player == null or not is_instance_valid(Game.player): return
	st += dt
	if not started:
		if st < 8.0: return
		started = true
		var L: Node = Game.level
		var isl: Dictionary = L.get("islands") if L.get("islands") != null else {}
		var hts: Dictionary = L.get("heights") if L.get("heights") != null else {}
		var ks := isl.keys(); ks.sort()
		for k in ks:
			var r: Rect2 = isl[k]
			var c := r.get_center()
			spots.append([String(k), Vector3(c.x, float(hts.get(k, 0.0)) + 1.2, c.y)])
		if mode == "calm":
			var pn := L.find_child("Panic", true, false)
			if pn == null:
				for n in L.get_children(): if n.has_method("_calm") and n.get("beds") != null: pn = n
			if pn: pn.call("_calm")
			if Snd.director: Snd.director.set("calm", true)
		print("[walla376] walk %s: %d spots" % [mode, spots.size()])
		_next()
		return
	if st >= DWELL: _next()

func _next() -> void:
	i += 1; st = 0.0
	if i >= spots.size():
		print("[walla376] walk done"); get_tree().quit(0); return
	var s: Array = spots[i]
	var pl: Node3D = Game.player
	pl.global_position = s[1]
	if "velocity" in pl: pl.velocity = Vector3.ZERO
	if Game.cam and Game.cam.has_method("snap"): Game.cam.snap(pl)
	var lg := get_tree().root.find_child("Walla376Log", true, false)
	if OS.get_cmdline_user_args().has("--walla376-debug"):
		var pn := Game.level.find_child("Panic", true, false)
		if pn: for b in pn.beds: print("[walla376] bed %s playing=%s paused=%s vol=%.1f d=%.0f vis=%s" % [b.stream.resource_path.get_file() if b.stream else "-", b.playing, b.stream_paused, b.volume_db, b.global_position.distance_to(pl.global_position), pn.visible])
	if lg and lg.has_method("_w"): lg._w("SPOT %s %s %.1f %.1f" % [s[0], mode, (s[1] as Vector3).x, (s[1] as Vector3).z])
