extends Node
## smooth500 in the level (dev). `--smooth500-shots=<prefix>` (xvfb + gl_compatibility + --quality=pc): a still of the nearest copy of each
## model in `--smooth500-view=a,b`, from a player's distance; run it again with --no-smooth500 for the before. Headless with
## `--smooth500-shots=census` it only prints how many copies of each model the level places and where the first ones stand.
const C := preload("res://scripts/level/smooth500/smooth500.gd")
static func arg(k: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--smooth500-%s=" % k): return a.get_slice("=", 1)
	return ""
var at := {}      # model name -> [centre, size, node or null] of every copy the level build placed

func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS; _go.call_deferred()

func _go() -> void:
	var F := preload("res://scripts/level/flake265/flake265.gd")
	var root: Node = get_parent()
	_scan(root)
	var total := 0
	for k in at:
		total += at[k].size()
		print("[smooth500] %-11s %3d placed, first at %s size %.1f" % [k, at[k].size(), str((at[k][0][0] as Vector3).snapped(Vector3.ONE * 0.1)), at[k][0][1]])
	print("[smooth500] %d copies in the level" % total)
	if arg("shots") == "census": get_tree().quit(); return
	RenderingServer.render_loop_enabled = false
	if not await F.wait(self, 14.0): return
	var early := at; at = {}; _scan(root)                  # (Gizmart's body comes after the build)
	for k in early: at[k] = early[k]
	var cam := Camera3D.new(); add_child(cam); cam.fov = 50.0; cam.far = 600.0
	Game.player.visible = false
	for k in arg("view").split(","):
		if not at.has(k): continue
		var c: Vector3 = at[k][0][0]; var r: float = at[k][0][1]
		var turn := deg_to_rad(float(arg("turn")) if arg("turn") != "" else 35.0)
		cam.global_position = c + Vector3(sin(turn), 0.25, cos(turn)).normalized() * r * 0.95; cam.look_at(c); cam.make_current()
		if not await F.wait(self, 0.3): return
		cam.make_current()
		for i in 3: RenderingServer.force_draw(false, 0.016)
		get_viewport().get_texture().get_image().save_png("%s%s.png" % [arg("shots"), k])
		print("[smooth500] still ", k)
	get_tree().quit()

func _note(k: String, t: Transform3D, m: Mesh) -> void:
	var b := t * m.get_aabb()
	if not at.has(k): at[k] = []
	at[k].append([b.get_center(), b.size.length()])

func _scan(root: Node) -> void:
	var meshes := {}
	for k: String in C.MODELS:
		var m := C.mesh_of(k)
		if m: meshes[m.get_instance_id()] = k.get_file()
	for g: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if g is MeshInstance3D and g.mesh and meshes.has(g.mesh.get_instance_id()): _note(meshes[g.mesh.get_instance_id()], g.global_transform, g.mesh)
		elif g is MultiMeshInstance3D and g.multimesh and g.multimesh.mesh and meshes.has(g.multimesh.mesh.get_instance_id()):
			for i in g.multimesh.instance_count: _note(meshes[g.multimesh.mesh.get_instance_id()], g.global_transform * g.multimesh.get_instance_transform(i), g.multimesh.mesh)
