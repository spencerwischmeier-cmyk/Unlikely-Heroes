extends SceneTree
## g784 bench (test tool, no level): Vesk himself, standing on a bare floor under the game's own sky, sun and grade on Forward+, holding
## each weapon of level 1; his hands and the gun from close by.
##   xvfb-run -a godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 64x64 --fixed-fps 60 \
##     -s res://scripts/level/g784/g784_bench.gd -- --quality=pc --out=<dir> [--guns=arc_lancer,seeker_hive] [--views=side,grip] [--poses=idle,aim,fire] [--shade] [--gold] [--measure]
class Fake extends Node3D:
	var env: Environment; var sun: DirectionalLight3D; var mat_dark: Material
	var story = null; var hud = null; var combat = null; var player = null; var cam = null; var level = null
	var movers := []; var bouncers := []; var hooks := []; var rails := []; var turbines := []; var zones := []; var islands := {}; var heights := {}; var gates := {}; var checkpoints := []
	var belts := []; var launchers := []; var switches := []; var start_pos := Vector3.ZERO; var start_yaw := 0.0; var t := 0.0
const VIEWS := {      # where the camera stands from the gun, in Vesk's own frame (x = his right, z = forward). 4 m off with a long lens: his body
	"right": [Vector3(1.0, 0.2, 0.2), 14.0],      # turns see-through when the camera is nearer than that
	"left": [Vector3(-0.75, 0.3, 1.0), 14.0],
	"over": [Vector3(0.75, 0.7, -0.8), 14.0],
	"front": [Vector3(0.45, -0.25, 1.0), 14.0],
	"play": [Vector3(0.25, 0.3, -1.0), 40.0],
}
const SIZE := Vector2i(640, 480)
var args := OS.get_cmdline_user_args()
var out := _a("--out", "/tmp/g784")
var pl: Node3D
var cb: Node3D
var cam: Camera3D

func _a(key: String, d := "") -> String:
	for a in args: if a.begins_with(key + "="): return a.substr(key.length() + 1)
	return d

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var G := root.get_node("Game")
	var w := Fake.new(); w.name = "Main"; root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new(); mn._build_environment()
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	w.env = mn.env; w.sun = mn.sun; w.level = w
	for x in ["sdfgi_enabled", "volumetric_fog_enabled", "ssil_enabled", "ssr_enabled"]: w.env.set(x, false)
	var fl := StaticBody3D.new(); fl.collision_layer = 1; var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; fl.add_child(cs); fl.position.y = -0.5
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; mi.mesh = bm; fl.add_child(mi); w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	if args.has("--shade"):       # a roof between him and the sun
		var rf := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(14, 0.3, 14); rf.mesh = rm; rf.position = Vector3(0, 6, 0) + w.sun.global_basis.z * 4.0; rf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; w.add_child(rf)
	G.main = w; G.level = w
	pl = load("res://scripts/player.gd").new(); pl.name = "Vesk"; pl.level = w; w.add_child(pl); pl.global_position = Vector3(0, 0.1, 0)
	var rig: Node3D = load("res://scripts/camera_rig.gd").new(); rig.target = pl; w.add_child(rig); pl.cam = rig
	cb = load("res://scripts/combat.gd").new(); cb.name = "Combat"; cb.player = pl; w.add_child(cb); pl.combat = cb
	G.player = pl; G.cam = rig; G.combat = cb; w.player = pl; w.cam = rig; w.combat = cb
	for id in cb.ORDER: if not cb.wdata.has(id): cb.wdata[id] = { ammo = 99, xp = 0 }
	if args.has("--gold"):       # level 5: gold and a fifth bigger
		for id in cb.ORDER: cb.wdata[id].xp = 1000000
	print("[g784] guns ", cb.ORDER, " owned ", cb.owned_weapons())
	var sv := SubViewport.new(); sv.world_3d = root.world_3d; sv.size = SIZE; sv.use_taa = true; sv.texture_mipmap_bias = -0.5; sv.render_target_update_mode = SubViewport.UPDATE_DISABLED; root.add_child(sv)
	cam = Camera3D.new(); cam.fov = 40; cam.near = 0.02; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; sv.add_child(cam)
	root.disable_3d = true
	for i in 90: await physics_frame
	for id: String in _a("--guns", ",".join(cb.ORDER)).split(","):
		cb.current = id; cb.weapon_changed.emit(id)
		for pose: String in _a("--poses", "idle,aim").split(","):
			for i in 50:
				if pose != "idle": pl.aim_hold = 0.9
				if pose == "fire": Input.action_press("fire")
				await physics_frame
			if args.has("--measure"): _measure(id, pose)
			for v: String in _a("--views", ",".join(VIEWS.keys())).split(","):
				await _shot(v, sv, "%s_%s_%s" % [id, pose, v], pose)
			Input.action_release("fire")
		print("[g784] %s done at %d s" % [id, Time.get_ticks_msec() / 1000])
	quit()

## Where the hand's bones and skin sit in the gun's own space (metres in the world), for placing the grip.
func _measure(id: String, pose: String) -> void:
	var g: Node3D = pl.weapon_models[id]; var sk: Skeleton3D = pl.skel; var hb := sk.get_bone_parent(pl.gun_bone)
	var inv := Transform3D(g.global_basis.orthonormalized(), g.global_position).affine_inverse()
	var hx := inv * (sk.global_transform * sk.get_bone_global_pose(hb))
	print("[g784] %s %s hand at %.3v axes x %.2v y %.2v z %.2v" % [id, pose, hx.origin, hx.basis.x.normalized(), hx.basis.y.normalized(), hx.basis.z.normalized()])
	for b in sk.get_bone_children(hb): print("   bone ", sk.get_bone_name(b), " ", (inv * (sk.global_transform * sk.get_bone_global_pose(b))).origin.snapped(Vector3.ONE * 0.001))
	if id != cb.ORDER[0]: return
	for mi: MeshInstance3D in pl.body.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null or not mi.is_visible_in_tree(): continue
		var bind := -1
		for i in mi.skin.get_bind_count(): if mi.skin.get_bind_bone(i) == hb or mi.skin.get_bind_name(i) == sk.get_bone_name(hb): bind = i
		if bind < 0: continue
		var m := inv * sk.global_transform * sk.get_bone_global_pose(hb) * mi.skin.get_bind_pose(bind)
		var lines := PackedStringArray()
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s); var n: int = a[Mesh.ARRAY_BONES].size() / a[0].size()
			for v in a[0].size():
				var w := 0.0
				for k in n: if a[Mesh.ARRAY_BONES][v * n + k] == bind: w += a[Mesh.ARRAY_WEIGHTS][v * n + k]
				if w > 0.5: var p: Vector3 = m * a[0][v]; lines.append("%.4f %.4f %.4f" % [p.x, p.y, p.z])
		if lines.size() > 50:
			FileAccess.open("%s/hand_%s.txt" % [out, pose], FileAccess.WRITE).store_string("\n".join(lines)); print("   ", mi.name, " ", lines.size(), " hand points")

func _shot(v: String, sv: SubViewport, name_: String, pose: String) -> void:
	for i in 6:
		if pose != "idle": pl.aim_hold = 0.9
		var g: Node3D = pl.weapon_models.get(cb.current)
		var at: Vector3 = g.global_position if g else pl.global_position + Vector3(0, 1.1, 0)
		if v == "play": at = pl.global_position + Vector3(0, 1.2, 0)
		cam.fov = VIEWS[v][1]
		cam.look_at_from_position(at + Basis(Vector3.UP, pl.face_yaw) * ((VIEWS[v][0] as Vector3).normalized() * Vector3(-4, 4, 4)), at)
		sv.render_target_update_mode = SubViewport.UPDATE_ONCE
		await process_frame
		await RenderingServer.frame_post_draw
	var im := sv.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.save_png("%s/%s.png" % [out, name_])
