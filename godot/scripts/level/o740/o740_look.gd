extends Node
## Pictures for o740 (dev only, xvfb): `--o740-look=<dir>`. Once o740 is done the game is paused and each view is drawn twice from the same
## place: with the groups whole (a) and in squares with far versions (b). The far ships change model too. The number after a view is how many
## pixels differ by more than 8 of 255 in any colour.
const VIEWS := [[0, 180.0, 0.05], [2, 250.0, 0.12], [5, 110.0, 0.1], [7, 300.0, 0.25]]      # checkpoint, yaw, pitch
var dir := ""
var _ships: Mesh
var _t := 0.0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o740-look="): dir = a.get_slice("=", 1)

func _process(dt: float) -> void:
	_t += dt; get_viewport().disable_3d = true
	var o: Node = Game.level.get_node_or_null("O740") if Game.level else null
	if _t < 95.0 or o == null or not o.done: return
	set_process(false); _run()

func _swap(whole: bool) -> void:
	for id in Game.level.get_node("O740").taken:
		var g := instance_from_id(id) as MultiMeshInstance3D; if g == null: continue
		g.multimesh.visible_instance_count = -1 if whole else 0
		for c in g.get_children(): if String(c.name).begins_with("Patch"): c.visible = not whole
	var s := Game.level.find_child("Atmos500Ships", true, false) as MultiMeshInstance3D
	if s:
		if _ships == null: _ships = load("res://models/panic/shuttle.glb").instantiate().find_children("*", "MeshInstance3D", true, false)[0].mesh
		var k: Mesh = _ships if whole else load("res://scripts/level/o740/o740_ship.res"); s.multimesh.mesh = k

func _run() -> void:
	get_tree().paused = true
	var cam := Camera3D.new(); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam); cam.fov = 75.0; cam.far = 4000.0; cam.make_current()
	get_viewport().mesh_lod_threshold = get_tree().root.size.x / 1920.0      # far versions as at 1920 wide
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): c.visible = false
	var spots: Array = Game.level.checkpoints; get_viewport().disable_3d = false
	for i in VIEWS.size():
		var v: Array = VIEWS[i]; var pics := []
		cam.global_transform = Transform3D(Basis.from_euler(Vector3(v[2], deg_to_rad(v[1]), 0)), spots[v[0] % spots.size()].pos + Vector3(0, 6.0, 0))
		for k in 2:
			_swap(k == 0)
			for n in 2: await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.save_png("%s/v%d%s.png" % [dir, i, "ab"[k]]); pics.append(im.get_data())
		var d := 0
		for p in range(0, pics[0].size(), 3): if maxi(absi(pics[0][p] - pics[1][p]), maxi(absi(pics[0][p + 1] - pics[1][p + 1]), absi(pics[0][p + 2] - pics[1][p + 2]))) > 8: d += 1
		print("[o740] view %d: %d pixels of %d" % [i, d, pics[0].size() / 3])
	get_tree().quit()
