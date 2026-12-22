extends RefCounted
## The Market Terrace look pass and its Rooftop Run (late file: final coordinates; runs after the market
## build-up, the routes and the ground pass, before the panic, the signs and the draw-distance pass).
##   look  glazed tile mosaics, warm light pools, a lantern crown, planters and a flower cart
##         (scripts/level/terrace/terrace_look.gd)
##   play  the Rooftop Run: a spring awning up to the shop-house roofs, a ledge grab up a snapped ladder to a
##         cache, and the Lantern Line grind back down past a Lucky Washer (scripts/level/terrace/rooftop_run.gd)
## Both batch through the terrace kit (tkit.gd); on the phone tier the batches draw less far and cast no
## shadows (look_trim.gd).
##   --no-terrace-look      leave the look as it was (for before/after shots)
##   --no-rooftop-run       leave the rooftop run out
##   --no-market-audio      leave the market's stall bed, parasol wind, kettle, lantern clinks and the Lantern
##                          Line jingle out (scripts/level/terrace/terrace_audio.gd; --no-new-sfx2 mutes them too)
##   --terrace-shots=<p>    visit a few terrace viewpoints, save <p>_<spot>.png with the fps, then quit
##                          (--terrace-only=a,b to pick spots, --market-fast for slow software renders)

const TK := preload("res://scripts/level/terrace/tkit.gd")
const Look := preload("res://scripts/level/terrace/terrace_look.gd")
const Run := preload("res://scripts/level/terrace/rooftop_run.gd")
const Shots := "res://scripts/level/terrace/market_shots.gd"   # mem616: a dev script, loaded only when its flag is given
const Trim := preload("res://scripts/level/look_trim.gd")
const Audio := preload("res://scripts/level/terrace/terrace_audio.gd")

## [name, player position, look-at point, camera pitch]; a 5th element = a free camera at that position
const SPOTS := [
	["lane", Vector3(-58.5, 0.1, 31.0), Vector3(-80, 1.0, 31), -0.1],
	["kettle", Vector3(-64.5, 0.1, 33.5), Vector3(-66, 4.5, 23), 0.2],
	["roofs", Vector3(-65.6, 7.3, 22.5), Vector3(-65, 8.0, 21.5), 0.0, Vector3(-54.0, 14.0, 31.5)],
	["bazaar", Vector3(-82.0, 0.1, 40.0), Vector3(-100, 0, 44), -0.12],
	["over", Vector3(-70.0, 0.1, 34.0), Vector3(-84, 0, 38), 0.0, Vector3(-48, 24, 66)],
]

static func build(L) -> void:
	if not L.islands.has("bazaar"): return
	var look := Look.on()
	var run := Run.on()
	if look or run:
		var r := TK.begin(L); r.name = "TerraceLook"
		if look: Look.build(L)
		if run: Run.build(L)
		TK.flush()
		for mi: MultiMeshInstance3D in r.find_children("*", "MultiMeshInstance3D", true, false):
			mi.visibility_range_end = 130.0; mi.visibility_range_end_margin = 8.0
			Trim.tune(mi, false)
		if OS.get_cmdline_user_args().has("--terrace-stats"):
			var inst := 0
			for mi: MultiMeshInstance3D in r.find_children("*", "MultiMeshInstance3D", true, false): inst += mi.multimesh.instance_count
			print("[terrace-look] %d batches, %d pieces, %d bodies" % [r.find_children("*", "MultiMeshInstance3D", true, false).size(), inst, r.find_children("*", "StaticBody3D", true, false).size()])
	if Audio.on():
		var au: Node = Audio.new(); au.name = "TerraceAudio"; au.L = L
		if run: au.line_curve = Run.line_curve
		L.add_child(au)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--terrace-shots="):
			var s: Node = load(Shots).new(); s.prefix = a.substr(16); s.name = "TerraceShots"
			s.spots = SPOTS; s.tag = "terrace-shots"
			for b in OS.get_cmdline_user_args(): if b.begins_with("--terrace-only="): s.only = Array(b.substr(15).split(","))
			L.add_child(s)

static func traversal_cases(_moves: Dictionary) -> Dictionary:
	return Run.traversal_cases() if Run.on() else {}
