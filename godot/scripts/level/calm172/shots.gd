extends Node
## calm172 dev tool: audit168's route still tour (subset with `--calm172-only=a,b`) (`--calm172-shots=<prefix>`): walks the main story route, and for each waypoint puts a
## player-height third-person camera (6 m behind, 3 m up) looking along the way to the next waypoint; saves
## <prefix>_NN_<name>.png and quits. Report-only tool, changes nothing in the game. `--calm172-from=N` starts at N.
const Spread := preload("res://scripts/level/layout/spread.gd")
## waypoints are ORIGINAL (pre-Spread) coordinates, converted with Spread.at()
const R0 := [
	["junk_pile", -12.5, 2.4, 74.5, 0, 0], ["junk_mid", -6, 0.1, 82, 0, 0], ["junk_crank", 7.5, 0.1, 86.5, 0, 0],
	["junk_exit", 0, 0.1, 66, 0, 0], ["viaduct_mid", 0, 0.1, 54, 0, 0],
	["plaza_cp", 0, 0.1, 40, 0, 0], ["plaza_mid", 8, 0.1, 30, 0, 0], ["plaza_ne", 18, 0.1, 22, 0, 0], ["plaza_w", -16, 0.1, 30, 0, 0],
	["pierA_cp", 39, 0.1, 22, 0, 0], ["pierA_mid", 40, 0.1, 36, 0, 0], ["pierA_east", 55, 0.1, 22, 0, 0],
	["pierB_cp", 57, 4.1, -8, 0, 0], ["pierB_mid", 52, 4.1, -2, 0, 0],
	["pierC_cp", 66, 6.1, -38, 0, 0], ["pierC_mid", 62, 6.1, -28, 0, 0],
	["terrace_cp", -36, 0.1, 37, 0, 0], ["terrace_mid", -46, 0.1, 44, 0, 0], ["terrace_up", -55, 4.9, 3, 0, 0],
	["terrace_top", -46, 4.1, -18, 0, 0],
	["gardens_cp", -30, 8.9, -5, 0, 0], ["gardens_mid", -24, 8.9, -16, 0, 0], ["gardens_end", -23, 8.9, -37, 0, 0],
	["gallery_cp", 8, 8.1, -27, 0, 0], ["gallery_mid", 14, 8.1, -38, 0, 0], ["landing_cp", 29, 3.1, -36, 0, 0],
	["dish_cp", 16.5, 20.1, -36, 0, 0], ["dish_mid", 12, 20.1, -32, 0, 0],
	["yardgate_cp", 0, 0.1, -62, 0, 0], ["yardgate_mid", 0, 0.1, -70, 0, 0],
	["row_cp", -34, 0.1, -64, 0, 0], ["row_mid", -20, 0.1, -64, 0, 0], ["row_west", -42, 0.1, -64, 0, 0],
	["arena_cp", -26, 0.1, -96, 0, 0], ["arena_mid", -6, 0.1, -92, 0, 0], ["arena_centre", 0, 0.1, -84, 0, 0], ["arena_back", 10, 0.1, -100, 0, 0],
]
## heading targets (x, z) per waypoint: the way onward
const FACE := {
	"junk_pile": [0, 82], "junk_mid": [7, 86], "junk_crank": [0, 66], "junk_exit": [0, 54], "viaduct_mid": [0, 40],
	"plaza_cp": [8, 30], "plaza_mid": [18, 22], "plaza_ne": [39, 22], "plaza_w": [-36, 37],
	"pierA_cp": [40, 36], "pierA_mid": [55, 22], "pierA_east": [57, -8],
	"pierB_cp": [52, -2], "pierB_mid": [66, -38], "pierC_cp": [62, -28], "pierC_mid": [66, -44],
	"terrace_cp": [-46, 44], "terrace_mid": [-55, 3], "terrace_up": [-46, -18], "terrace_top": [-30, -5],
	"gardens_cp": [-24, -16], "gardens_mid": [-23, -37], "gardens_end": [8, -27],
	"gallery_cp": [14, -38], "gallery_mid": [29, -36], "landing_cp": [16, -36], "dish_cp": [12, -32], "dish_mid": [4, -40],
	"yardgate_cp": [0, -70], "yardgate_mid": [-34, -64], "row_cp": [-20, -64], "row_mid": [-42, -64], "row_west": [-26, -96],
	"arena_cp": [-6, -92], "arena_mid": [0, -84], "arena_centre": [10, -100], "arena_back": [-20, -80],
}
var only: PackedStringArray = []
var prefix := ""
var start := 0
var R: Array = []
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--calm172-shots="): prefix = a.substr(16)
		elif a.begins_with("--calm172-from="): start = int(a.substr(15))
		elif a.begins_with("--calm172-only="): only = a.substr(15).split(",")
	for r in R0:
		if only.is_empty() or r[0] in only: R.append(r)
	_i = start - 1

func _floor_y(x: float, y: float, z: float) -> float:
	var sp: PhysicsDirectSpaceState3D = (get_parent() as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y + 3.0, z), Vector3(x, y - 6.0, z))
	var h := sp.intersect_ray(q)
	return h.position.y if not h.is_empty() else y

func _process(_dt: float) -> void:
	if prefix == "": return
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null: return
	_f += 1
	if _i < start and _f < 100: return
	if _f % 10 == 0:
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false): n.visible = false
	if _f > 36:
		_i += 1; _f = 0
		if _i >= R.size(): get_tree().quit(); return
		var s: Array = R[_i]
		var p: Vector3 = Spread.at(Vector3(s[1], s[2], s[3])); p.y = _floor_y(p.x, p.y, p.z)
		var t: Array = FACE[s[0]]
		var tp: Vector3 = Spread.at(Vector3(t[0], s[2], t[1]))
		var d := Vector3(tp.x - p.x, 0, tp.z - p.z).normalized()
		game.player.global_position = p; game.player.velocity = Vector3.ZERO
		if _cam == null:
			_cam = Camera3D.new(); get_parent().add_child(_cam)
		_cam.fov = 65.0; _cam.current = true
		_cam.global_position = p - d * 6.0 + Vector3(0, 3.0, 0)
		_cam.look_at(p + d * 4.0 + Vector3(0, 1.0, 0))
		return
	if _f == 30 and _i >= start:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%02d_%s.png" % [prefix, _i, R[_i][0]])
		print("[calm172-shots] ", R[_i][0])
