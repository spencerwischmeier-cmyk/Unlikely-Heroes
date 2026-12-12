extends Node
## melee330 staged stills (`--melee330-stage=<case>`, `--melee330-shots=<prefix>`, with --enemy-test=zone --story-from=plaza
## --et-god, xvfb, gl_compatibility; test tool, nothing here ships in a level). Vesk stands at the zone spot facing +z, every
## other bot is removed, a single frozen Scrap Roller is placed, a side camera looks at them and Vesk swings once. The frame
## where the hit lands (Game.bot_hit) or, if no hit lands within 0.45 s, the frame at 0.3 s, is saved with the wrench tip
## marked by a red ball and a caption. Cases:
##   ahead   roller 2.5 m dead ahead (caption shows how far the wrench is when the hit lands)
##   wall    roller 2.4 m ahead with a slab wall between them (before: hit through the wall; after: no hit)
##   side    roller 2.3 m to Vesk's right, 100 degrees off his facing (before: hit with the swing pointing away)
const M := preload("res://scripts/level/melee330/melee330.gd")
var kind := ""
var prefix := ""
var t := 0.0
var roller: Node3D
var cam: Camera3D
var marker: MeshInstance3D
var lbl: Label
var state := 0
var swing_t := -1.0
var spot := Vector3.ZERO
var snap := 0
var out := ""
var hit_t := -1.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--melee330-stage="): kind = a.get_slice("=", 1)
		elif a.begins_with("--melee330-shots="): prefix = a.get_slice("=", 1)
	Game.bot_hit.connect(func(b, _a): if b == roller and hit_t < 0.0 and swing_t >= 0.0: hit_t = t - swing_t)

func _physics_process(dt: float) -> void:
	if get_tree().paused: return
	t += dt
	var p = Game.player
	if p == null or Game.main == null: return
	for b in get_tree().get_nodes_in_group("bots"):
		if b != roller and is_instance_valid(b) and b.process_mode != Node.PROCESS_MODE_DISABLED: b.process_mode = Node.PROCESS_MODE_DISABLED; b.visible = false; b.global_position += Vector3(0, 300, 0)
	match state:
		0:
			if t > 4.0:
				var side := kind == "side"
				spot = p.global_position
				p.velocity = Vector3.ZERO; p.face_yaw = 0.0; Game.cam.yaw = 0.0
				var pos := spot + (Vector3(-2.3 * sin(deg_to_rad(100)), 0, 2.3 * cos(deg_to_rad(100))) if side else Vector3(0, 0, 1.2 if kind == "wall" else 2.5))
				if kind == "wall": pos = spot + Vector3(0, 0, 2.6)
				roller = Game.main.spawn_bot("roller", pos, Rect2(spot.x - 20, spot.z - 20, 40, 40))
				roller.set_physics_process(false); roller.set_process(false)
				roller.global_position = pos
				if kind == "wall":
					var w := StaticBody3D.new(); w.collision_layer = 1; w.collision_mask = 0
					var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(3.2, 2.6, 0.3); cs.shape = bs; w.add_child(cs)
					var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bs.size; mi.mesh = bm
					var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0.55, 0.5, 0.45); bm.material = mt; w.add_child(mi)
					w.global_position = spot + Vector3(0, 1.3, 1.5); Game.main.add_child(w)
				cam = Camera3D.new(); Game.main.add_child(cam)
				if side: cam.global_position = spot + Vector3(3.0, 3.2, -4.2); cam.look_at(spot + Vector3(-1.0, 0.8, 0.0))
				else: cam.global_position = spot + Vector3(-5.2, 1.8, 1.3); cam.look_at(spot + Vector3(0, 1.0, 1.2))
				cam.fov = 55; cam.current = true
				marker = MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.1; sm.height = 0.2; marker.mesh = sm
				var m2 := StandardMaterial3D.new(); m2.albedo_color = Color(1, 0, 0); m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m2.no_depth_test = true
				marker.material_override = m2; get_tree().root.add_child(marker)
				var cl := CanvasLayer.new(); cl.layer = 50; add_child(cl)
				lbl = Label.new(); lbl.position = Vector2(30, 640); lbl.add_theme_font_size_override("font_size", 30)
				lbl.add_theme_color_override("font_color", Color(1, 1, 0.6)); lbl.add_theme_constant_override("outline_size", 8); lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0))
				cl.add_child(lbl)
				state = 1; t = 0.0; print("[melee330] stage set up: ", kind)
		1:
			p.velocity = Vector3(0, p.velocity.y, 0)
			if t > 1.5:
				p.melee_buf = 0.35; swing_t = t; state = 2; print("[melee330] stage swing")
		2:
			p.velocity.x = 0.0; p.velocity.z = 0.0   # no lunge drift: the swing is judged where Vesk stands
			marker.global_position = M.tip(p)
			var since := t - swing_t
			if hit_t >= 0.0 or since > 0.3:
				var d := 0.0 if hit_t < 0.0 else hit_t
				var tip := M.tip(p)
				var rc: Vector3 = roller.center() if is_instance_valid(roller) else Vector3.ZERO
				lbl.text = "%s | %s | %s (%.0f ms after the press); wrench tip %.1f m from the bot" % [("FIX OFF" if not M.ON else "FIX ON"), kind, ("HIT LANDS" if hit_t >= 0.0 else "NO HIT"), (hit_t * 1000.0 if hit_t >= 0.0 else since * 1000.0), tip.distance_to(rc)]
				get_tree().paused = true; snap = 3; state = 3; out = "%s_%s_%s.png" % [prefix, kind, "off" if not M.ON else "on"]
		3:
			pass

func _process(_dt: float) -> void:
	if state == 3 and snap > 0:
		snap -= 1
		if snap == 0:
			var img := get_viewport().get_texture().get_image()
			img.save_png(out)
			print("[melee330] stage still ", out)
			get_tree().quit()
