extends "res://scripts/level/cam293/cam293_cases.gd"
## fix343 stack probe (`--fix343-stack-probe[=stills dir]`, under xvfb (needs the real multimesh transforms) with `--enemy-test=boss
## --et-god --no-title --no-cutscenes --save=<name>`; add `--no-fix343` for the "before" numbers, `--fix343-stack-shot` to save a still,
## `--fix343-stack-one` for one view only). Found with the live diag (`--cam325-diag`, seed 7 boss fight): the lens pulled in close to
## Vesk (1.7 m) with a bale stack 2 m beside it (or the lens at a stack's edge) was never hidden, because cam187's reach is Vesk's
## distance - 0.3. Every bale stack unit of the Crane Bot arena (cam220 / cam325 multimesh units 0.9 m+ tall, 3 m2+) is viewed with the
## lens 0.4 / 1.0 / 1.7 m off its face (1.3 m up, both sides) and Vesk 1.7 m from the lens, the stack in the half of the picture. The lens
## is put there (forced, like a swing); 10 frames settle, then 8 are judged: BLOCKED when 4+ of the 15 picture rays hit a still-drawn bale
## of the stack within 2.8 m. Prints each view and "[fix343-stack] RESULT".
const C220 := preload("res://scripts/level/cam220/cam220.gd")
const C325 := preload("res://scripts/level/cam325/cam325.gd")
const DISTS := [0.4, 1.0, 1.7]
var still_dir := ""

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fix343-stack-probe=") : still_dir = a.substr(21)
	await get_tree().create_timer(12.0).timeout
	var pl = Game.player; var cam = Game.cam
	pl.set_physics_process(false); Game.input_locked = true
	if still_dir != "": DirAccess.make_dir_recursive_absolute(still_dir)
	var units: Array = []
	var pp: Vector3 = pl.global_position
	for u in C220._units + C325._arena_back(Game.level):
		if not u.has("mm") or not (String(u.name).begins_with("c220mm:") or String(u.name).begins_with("back325:")): continue
		var b: AABB = u.box
		if b.size.y < 0.9 or b.size.x * b.size.z < 3.0: continue
		if absf(b.get_center().z - (-137.0)) > 60.0 or absf(b.get_center().x) > 40.0: continue
		if absf(b.get_center().x) > 26.0 or b.get_center().z > -108.0 or b.get_center().z < -168.0: continue
		units.append(u)
	print("[fix343-stack] %d stack units in the arena" % units.size())
	var tot := 0; var bad := 0; var reach_n := 0; var n_case := 0
	var shot_done := false
	var one := OS.get_cmdline_user_args().has("--fix343-stack-one")     # one view only (the still): the first stack, 1.7 m, side -1
	if one: units = units.slice(0, 1)
	for u in units:
		var C: Vector3 = (u.box as AABB).get_center()
		var half: float = (u.box as AABB).size.x * 0.5
		for sd: float in [1.0, -1.0]:
			for d: float in DISTS:
				if one and (sd > 0.0 or d < 1.5): continue
				var a := 0.4 + (0.0 if sd > 0 else PI)
				var dir := Vector3(sin(a), 0, cos(a))
				var perp := Vector3(dir.z, 0, -dir.x) * sd
				var lens := Vector3(C.x, 1.3, C.z) + dir * (half + d)
				var vesk := Vector3(lens.x, 0.0, lens.z) + perp * 1.2 - dir * 1.2
				var c := { vesk = vesk, lens = lens }
				_settle(pl, cam, vesk, 0.0, 0.1, 10)
				var bl := 0; var mx := 0
				for f in 10 + 8:
					cam.yaw = 0.0; cam.pitch = 0.1; cam.look_idle = 0.0
					pl.global_position = vesk; pl.velocity = Vector3.ZERO
					cam.update(1.0 / 60.0, pl)
					if f >= 10: _force(cam, c)
					await get_tree().process_frame
					if f >= 10: _force(cam, c)
					if f < 10: continue
					var h := _stack_rays(u, cam)
					mx = maxi(mx, h)
					if h >= 4: bl += 1
				if still_dir != "" and not shot_done and (bl > 0 or one) and OS.get_cmdline_user_args().has("--fix343-stack-shot"):
					shot_done = true
					await RenderingServer.frame_post_draw
					var img := get_viewport().get_texture().get_image(); img.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
					img.save_png("%s/%s.png" % [still_dir, "stack_" + ("off" if OS.get_cmdline_user_args().has("--no-fix343") else "on")])
				n_case += 1; tot += 8; bad += bl
				if mx >= 4: reach_n += 1
				print("[fix343-stack] view stack %s side %d lens-to-face %.1f max rays %d blocked %d/8" % [C.snapped(Vector3.ONE * 0.1), int(sd), d, mx, bl])
				for f in 40:
					cam.yaw = 0.0; cam.pitch = 0.1; cam.look_idle = 0.0
					pl.global_position = vesk; pl.velocity = Vector3.ZERO
					cam.update(1.0 / 60.0, pl)
					await get_tree().process_frame
	print("[fix343-stack] RESULT blocked %d/%d frames, %d of %d views had 4+ rays on a stack (fix343 %s)" % [bad, tot, reach_n, n_case, "off" if OS.get_cmdline_user_args().has("--no-fix343") else "on"])
	get_tree().quit()

## how many of the 15 picture rays hit a still-drawn bale of the unit within 9 m
func _stack_rays(u: Dictionary, cam) -> int:
	var lens: Vector3 = (cam.camera as Node3D).global_position
	var vs := get_viewport().get_visible_rect().size
	var n := 0
	for sp in SAMPLES:
		var d: Vector3 = cam.camera.project_ray_normal(sp * vs)
		for e in u.mm:
			if not is_instance_valid(e.n): continue
			var mmi := e.n as MultiMeshInstance3D
			var mm := mmi.multimesh
			if mmi.layers == 0: continue
			var xf: Transform3D = mm.get_instance_transform(e.i)
			if xf.basis.determinant() < 0.01: continue          # (hidden: shrunk to nothing)
			var g: Transform3D = mmi.global_transform * xf
			var inv := g.affine_inverse()
			var h := _tri(mm.mesh).intersect_ray(inv * lens, inv.basis * d)
			if not h.is_empty() and (g * (h.position as Vector3)).distance_to(lens) <= 2.8: n += 1; break
	return n
