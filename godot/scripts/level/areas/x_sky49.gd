extends RefCounted
## Sky49: the world beyond the playable area (global, level-1 scoped, config in scripts/level/sky/skyline_cfg.gd).
## Hook only: the work is in scripts/level/sky/world_beyond.gd and shaders/skyline_far.gdshader.
##   --no-sky49   everything off      --no-sky49-far   just the far silhouette rings
##   --sky49-shots=<p>   visit viewpoints, save <p>_<spot>.png then quit   (--sky49-only=a,b)

const World := preload("res://scripts/level/sky/world_beyond.gd")
const Shots := "res://scripts/level/terrace/market_shots.gd"   # mem616: a dev script, loaded only when its flag is given
const SPOTS := [
	["plaza", Vector3(-22, 0.1, 14), Vector3(60, 25, -60), 0.08],
	["plaza_w", Vector3(-22, 0.1, 14), Vector3(-120, 10, -10), 0.12],
	["docks", Vector3(70, 0.1, 16), Vector3(250, 20, 60), 0.1],
	["docks_s", Vector3(86, 0.1, 10), Vector3(100, 10, 250), 0.06],
	["junk", Vector3(-18, 0.1, 113), Vector3(0, 10, 300), 0.1],
	["terrace", Vector3(-80, 0.1, 40), Vector3(-250, 20, 20), 0.1],
	["gardens", Vector3(-70, 8.9, -14), Vector3(-30, 25, -200), 0.1],
	["mast", Vector3(16, 20.1, -52), Vector3(100, 10, -200), 0.0],
	["yard", Vector3(-22, 0.1, -154), Vector3(0, 30, -330), 0.1],
]

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-sky49"):
		var w: Node3D = World.new(); w.name = "WorldBeyond"
		L.add_child(w)
		w.build(str(L.get("skyline_id")) if L.get("skyline_id") != null else "skyharbor")
	for a in args:
		if a.begins_with("--sky49-shots="):
			var s: Node = load(Shots).new(); s.prefix = a.substr(14); s.name = "Sky49Shots"
			s.spots = SPOTS; s.tag = "sky49-shots"
			for b in args: if b.begins_with("--sky49-only="): s.only = Array(b.substr(13).split(","))
			L.add_child(s)
			var tm := Timer.new(); tm.wait_time = 0.4; tm.autostart = true   # clean stills: hide the HUD layers
			tm.timeout.connect(func(): for c in L.get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false)
			L.add_child(tm)
