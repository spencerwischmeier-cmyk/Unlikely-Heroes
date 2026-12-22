extends Node
## g657 stills (`--g657-shots=<dir>`, dev; xvfb + gl_compatibility + --quality=pc --draw309-pc): up to 7 shaded pieces (`--g657-panels` = windows only, `--g657-views=1,3` = these, `--g657-list` prints where every shade is) from 2.5 m, each
## twice in one run: <n>_off.png with the shade switched off and <n>_on.png with it.
const G := preload("res://scripts/level/g657/g657.gd")

static func arg() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g657-shots="): return a.get_slice("=", 1)
	return ""

func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS; _go.call_deferred()

func _go() -> void:
	var F := preload("res://scripts/level/flake265/flake265.gd")
	DirAccess.make_dir_recursive_absolute(arg())
	RenderingServer.render_loop_enabled = false            # (llvmpipe: only the stills are drawn)
	if not await F.wait(self, 14.0): return
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	var cam := Camera3D.new(); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam); cam.fov = 55.0; cam.far = 600.0
	Game.player.visible = false
	var views := _views()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g657-views="): views = views.filter(func(v): return v[0] in a.get_slice("=", 1).split(","))
	for v in views:
		cam.global_position = v[1]; cam.look_at(v[2]); cam.make_current()
		if not await F.wait(self, 0.3): return
		for on in [false, true]:
			for g: Node3D in v[3]: g.visible = on
			cam.make_current()
			for k in 3: RenderingServer.force_draw(false, 0.016)
			get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [arg(), v[0], "on" if on else "off"])
		print("[g657] still ", v[0])
	get_tree().quit()

## [name, camera, looking at, the batches to switch]: from 2.5 m in front of a shaded piece, with a clear view of it
func _views() -> Array:
	var all: Array = []; var n := 0
	for m: MultiMeshInstance3D in get_parent().find_children("*", "MultiMeshInstance3D", true, false):
		if m.multimesh and m.multimesh.mesh == G._quad: all.append(m); n += m.multimesh.instance_count
	print("[g657] %d batches, %d shades" % [all.size(), n])
	var out: Array = []; var had: Array = []
	var space := (get_parent() as Node3D).get_world_3d().direct_space_state
	all.sort_custom(func(a, b): return a.material_override == G.mat("leaf") and b.material_override != G.mat("leaf"))      # ivy first
	for m: MultiMeshInstance3D in all:
		if OS.get_cmdline_user_args().has("--g657-panels") and not String(m.name).begins_with("E361"): continue
		var here := 0
		print("[g657] batch %s %d" % [get_parent().get_path_to(m), m.multimesh.instance_count])
		if OS.get_cmdline_user_args().has("--g657-list"):
			for i in m.multimesh.instance_count: print("[g657] at %.2f %.2f %.2f" % [(m.global_transform * m.multimesh.get_instance_transform(i)).origin.x, (m.global_transform * m.multimesh.get_instance_transform(i)).origin.y, (m.global_transform * m.multimesh.get_instance_transform(i)).origin.z])
		for i in m.multimesh.instance_count:
			if here >= (3 if m.material_override == G.mat("leaf") else 1) or out.size() >= 7: break
			var x := m.global_transform * m.multimesh.get_instance_transform(i)
			var to := x.origin; var eye := to + x.basis.z.normalized() * 2.5 + x.basis.x.normalized() * 0.9 + Vector3.UP * 0.2
			if to.y > 14.0 or had.any(func(p): return p.distance_to(to) < 6.0): continue
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(to + x.basis.z.normalized() * 0.4, eye)).is_empty(): continue
			if m.material_override == G.mat("leaf") and not _seen(to): continue
			had.append(to); here += 1
			out.append(["%d" % out.size(), eye, to, all]); print("[g657] view %d %s at %s" % [out.size() - 1, get_parent().get_path_to(m), to.snapped(Vector3.ONE * 0.1)])
	return out

## an ivy clump that the census (g639_probe.gd) lists near a checkpoint; others can sit inside a rounder drawn wall
func _seen(p: Vector3) -> bool:
	for k in Game.level.checkpoints:
		if (k.pos as Vector3).distance_to(p) < 40.0 and absf(p.y - (k.pos as Vector3).y - 1.4) < 0.5: return true
	return false
