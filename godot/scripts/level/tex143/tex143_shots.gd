extends Node
## tex143 still tour (spots for the areas the re-materialled surfaces are in) (--tex143-shots=<prefix>[,only=a,b]): free camera at the listed spots, HUD hidden; saves <prefix>_<name>.png then quits. Compare with and without --no-tex143.
## [name, x, approximate floor y, z, facing yaw (0 looks along +z, PI along -z), look-down pitch]. cam149: the old spots were off the islands
## (x -118, 54 ...; the west is shifted 30 m west and the yard 47 m south of the plain coordinates) so the camera hung under the city; these are on decks and lawns, the camera is dropped onto the floor found
## under them (1.7 m eye height) and looks at the re-materialled surfaces: lawn and sandstone planters, plaza plaster and planks,
## the docks' steel frames and crates, the Flue's brick, the yard gate's steel and rails.
const SPOTS := [
	["gardens", -54.0, 8.8, 2.5, -2.25, -0.1], ["plaza", 0.0, 0.0, 44.0, PI, -0.08], ["docks", 66.0, 0.0, 42.0, PI, -0.1],
	["brick", 3.0, 0.0, -14.5, PI, 0.05], ["steel", 0.0, 0.0, -99.5, PI, 0.0],
]
var prefix := ""
var only := []
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tex143-shots="):
			var parts := a.substr(15).split(",only=")
			prefix = parts[0]
			if parts.size() > 1: only = Array(parts[1].split(","))

func _process(_dt: float) -> void:
	if prefix == "": return
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null: return
	_f += 1
	if _i < 0 and _f < 100: return
	if _i < 0 or _f > 40:
		_i += 1; _f = 0
		while _i < SPOTS.size() and not only.is_empty() and not only.has(SPOTS[_i][0]): _i += 1
		if _i >= SPOTS.size(): get_tree().quit(); return
		var s: Array = SPOTS[_i]
		var dir := Vector3(sin(s[4]), 0, cos(s[4]))
		var q := PhysicsRayQueryParameters3D.create(Vector3(s[1], s[2] + 6.0, s[3]), Vector3(s[1], s[2] - 6.0, s[3]), 1)
		var h: Dictionary = game.player.get_world_3d().direct_space_state.intersect_ray(q)
		var floor_p := Vector3(s[1], h.position.y if not h.is_empty() else s[2], s[3])
		if game.level.get("islands") != null and game.level.islands.has("gardens") and _i == 0: print("[tex143-shots] gardens rect ", game.level.islands.gardens, " yard_gate ", game.level.islands.yard_gate)
		print("[tex143-shots] spot ", s[0], " floor ", floor_p, " found ", not h.is_empty())
		game.player.global_position = floor_p + Vector3(0, 60, 0)
		if _cam == null:
			_cam = Camera3D.new(); get_parent().add_child(_cam)
			for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
		_cam.fov = 60.0; _cam.current = true
		_cam.global_position = floor_p + Vector3(0, 1.7, 0)
		_cam.look_at(_cam.global_position + dir * 3.0 + Vector3(0, tan(s[5]) * 3.0, 0))
		return
	if _f == 30:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, SPOTS[_i][0]])
		print("[tex143-shots] ", SPOTS[_i][0])
