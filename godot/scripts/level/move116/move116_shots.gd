extends Node
## Stills for move116 (--move116-shots=<prefix>): Vesk stands near an animated thing, the game camera looks at it, and two
## frames are saved a third of a second apart (<prefix>_<name>_a.png / _b.png). Spots are in final world coordinates.
var prefix := ""
var D
## [kind, name, camera offset from the thing]; the first item of each kind is used. A free camera is used so walls never get in the way
var spots: Array = []
const KINDS := [["flag", "flags", Vector3(1.5, 0.3, -6.0)], ["scan", "dish", Vector3(2.5, 1.0, -4.5)], ["flutter", "awning", Vector3(0.0, 1.5, 6.0)], ["flicker", "lamp", Vector3(1.5, 0.5, -3.5)]]
var _cam: Camera3D
var _i := -1
var _f := 0
const WAIT := 150

func _ready() -> void:
	process_priority = 900
	for k in KINDS:
		for it in D.items:
			if it.kind == k[0] and is_instance_valid(it.n):
				spots.append([k[1], (it.n as Node3D).global_position, k[2]]); break

func _process(_dt: float) -> void:
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null or spots.is_empty(): return
	_f += 1
	if _i < 0 or _f > WAIT + 30:
		_i += 1; _f = 0
		if _i >= spots.size():
			get_tree().quit(); return
		var s: Array = spots[_i]
		var tgt: Vector3 = s[1]
		game.player.global_position = tgt + Vector3(0, -3.0, -9.0); game.player.velocity = Vector3.ZERO
		if _cam == null:
			_cam = Camera3D.new(); _cam.fov = 55.0; get_tree().root.add_child(_cam)
		_cam.global_position = tgt + (s[2] as Vector3)
		_cam.look_at(tgt, Vector3.UP)
		_cam.make_current()
		return
	if _cam: _cam.make_current()
	if _f == WAIT or _f == WAIT + 12:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s_%s.png" % [prefix, spots[_i][0], "a" if _f == WAIT else "b"])
