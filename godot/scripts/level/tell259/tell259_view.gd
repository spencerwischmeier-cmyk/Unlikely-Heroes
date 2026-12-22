extends Node
## f666 dev probe (`--tell259-view=<dir>`, `--tell259-view-n=<per attack>`): do the attack tells still stand out in the player's own
## picture? tell259_log.gd's "seen" is worked out from colliders, so it can't tell when smoke, a shadow or a new floor piece covers
## a ring or an aim line. This one looks. Run a fight under xvfb:
##   xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 1280x720 -- --no-title --no-cutscenes --no-capture \
##     --quality=pc --no-batch --draw309-pc --shadow498-force --shadow253-force --enemy-test=zone --story-from=<zone> --et-bot --et-god \
##     --et-secs=400 --tell259-view=<dir>          (`--enemy-test=boss` for the Crane Bot)
## Drawing is off until an attack has shown its tell for LEAD ticks; then the fight is paused and drawn from the game camera, HUD hidden:
##   <n>_a as played   <n>_t the tell pieces hidden   <n>_u the tell pieces alone   <n>_d nothing (the sky behind u)
## and a line in shots.jsonl. tools/tell259_view.py scores them: how many pixels the tell would fill, how much of that shows, and
## how far its colour is from what lies behind it.
const T259L := preload("res://scripts/level/tell259/tell259_log.gd")
const LensHide := preload("res://scripts/level/cam146/lens_hide.gd")
const LEAD := 20             # ticks a tell has been up (0.33 s)
const GAP := 45              # ticks between shots
const OFF := 1 << 19
const ONE := 1 << 18

var dir := ""
var per := 4
var secs := 330.0
var n := 0
var taken := {}              # "kind|phase" -> shots
var up := {}                 # bot id -> ticks its tell has been up
var last := -999
var tick := 0
var busy := false
var f: FileAccess

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 300
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tell259-view="): dir = a.get_slice("=", 1)
		if a.begins_with("--tell259-view-n="): per = int(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(dir)
	f = FileAccess.open(dir + "/shots.jsonl", FileAccess.WRITE)
	RenderingServer.render_loop_enabled = false

## the drawn pieces of a bot's tell that are up right now
static func pieces(b: Node, tree: SceneTree) -> Array:
	var ns: Array = []
	for k in ["warn", "aim_line", "glint", "lane"]:
		if is_instance_valid(b.get(k)) and b.get(k) is Node3D: ns.append(b.get(k))
	if b.get("fan_lines") is Array: ns.append_array(b.fan_lines)
	if b.get("quake_rings") is Array: for q in b.quake_rings: ns.append(q.get("node"))
	if b.is_in_group("boss"):
		for x in tree.root.find_children("Boss449", "", true, false) + tree.root.find_children("Boss439", "", true, false): ns.append_array(x.get_children())
	var o: Array = []
	for r in ns:
		if not is_instance_valid(r) or not r is Node: continue
		for m in [r] + (r as Node).find_children("*", "GeometryInstance3D", true, false):
			if m is GeometryInstance3D and not (m is Label3D or m is GPUParticles3D) and (m as Node3D).is_visible_in_tree() and not o.has(m): o.append(m)
	return o

func _physics_process(_dt: float) -> void:
	if busy or get_tree().paused: return
	tick += 1
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	for b in get_tree().get_nodes_in_group("bots") + get_tree().get_nodes_in_group("boss"):
		if not is_instance_valid(b) or not b is Node3D or b.get("dead"): continue
		var id: int = b.get_instance_id()
		var ph := T259L.phase_of(b)
		if ph == "" or ph == "intro": up.erase(id); continue
		var ps := pieces(b, get_tree())
		if ps.is_empty(): up.erase(id); continue
		up[id] = int(up.get(id, 0)) + 1
		var key := T259L.kind_of(b) + "|" + ph
		if int(up[id]) < LEAD or tick - last < GAP or int(taken.get(key, 0)) >= per: continue
		if not ps.any(func(m): return cam.is_position_in_frustum((m as Node3D).global_position)): continue
		last = tick; taken[key] = int(taken.get(key, 0)) + 1
		_shoot(b, key, cam)
		return

func _shoot(b: Node3D, key: String, cam: Camera3D) -> void:
	busy = true
	get_tree().paused = true
	var cv: Array = []
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): if (l as CanvasLayer).visible: cv.append(l); (l as CanvasLayer).visible = false
	var ps := pieces(b, get_tree())
	var stem := "%s/%02d" % [dir, n]
	var mask := cam.cull_mask
	await _grab(stem + "_a")
	var keep := {}
	for m in ps: keep[m] = (m as VisualInstance3D).layers
	cam.cull_mask = mask & ~OFF
	for m in ps: LensHide.set_layers(m, OFF)
	await _grab(stem + "_t")
	cam.cull_mask = OFF
	await _grab(stem + "_u")
	cam.cull_mask = ONE
	await _grab(stem + "_d")
	cam.cull_mask = mask
	for m in keep: if is_instance_valid(m): LensHide.set_layers(m, keep[m])
	for l in cv: if is_instance_valid(l): l.visible = true
	f.store_line(JSON.stringify({ n = n, key = key, dist = snappedf(cam.global_position.distance_to(b.global_position), 0.1), pieces = ps.size(), cam = str(cam.global_position.snapped(Vector3.ONE * 0.01)), look = str((-cam.global_basis.z).snapped(Vector3.ONE * 0.01)) })); f.flush()
	print("[t259v] %02d %s %.0f m, %d pieces" % [n, key, cam.global_position.distance_to(b.global_position), ps.size()])
	if OS.get_cmdline_user_args().has("--tell259-view-dump"):
		for m in ps:
			var mt: Material = m.material_override
			print("[t259v]   %s layers %d transp %.2f range %.1f-%.1f fade %d mat %s col %s tint %s size %s at %s basis %s mesh %s aabb %s" % [m.get_path(), m.layers, m.transparency, m.visibility_range_begin, m.visibility_range_end, m.visibility_range_fade_mode, (mt as ShaderMaterial).shader.resource_path if mt is ShaderMaterial else str(mt), (mt as StandardMaterial3D).albedo_color if mt is StandardMaterial3D else "", (m as GeometryInstance3D).get_instance_shader_parameter("tint"), (m as Node3D).global_basis.get_scale(), (m as Node3D).global_position, (m as Node3D).global_basis, m.mesh, m.get_aabb()])
	n += 1
	get_tree().paused = false
	busy = false

func _grab(p: String) -> void:
	for i in 2: await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png(p + ".png")
