extends "res://scripts/level/cam293/cam293_cases.gd"
## fix343 sign probe (`--fix343-sign-probe`, with --no-title --no-bots --no-cutscenes --save=<name> --story-from=plaza; add
## `--no-fix343` for the "before" numbers): the TWIN LINES hint sign (9.5, 0, 43.2) and the camera lens landing around it. The lens is
## put (forced, like a swing) on a ring of spots round the board: radius 0.8 / 1.5 / 2.5 m, 8 angles, heights 0.9 / 1.8 / 2.8 m. At
## each spot the first FRAMES frames after it lands are judged: a frame is BLOCKED when the sign takes 5+ of the 15 picture rays within
## 2.5 m, or the lens is inside it. Then 40 frames with the lens back at rest. Prints per spot and a total "[fix343-sign] RESULT".
const FRAMES := 8
const SIGN := Vector3(9.5, 0.0, 43.2)
var stuck := 0      # spots where the sign was still hidden 40 frames after the lens left
var _root := "@@none@@"

func _run() -> void:
	await get_tree().create_timer(5.0).timeout
	var pl = Game.player; var cam = Game.cam
	pl.set_physics_process(false); Game.input_locked = true
	var vesk := Vector3(7.6, 0.0, 40.6)
	var tot := 0; var bad := 0; var spots := 0; var first_bad := {}
	var best := [INF, 0.0, 0.0]
	for u in preload("res://scripts/level/cam293/cam293.gd")._signs:
		if u.root.global_position.distance_to(SIGN) < 1.5: _root = String(u.root.name) + "/"
	print("[fix343-sign] sign root ", _root)
	_settle(pl, cam, vesk, 0.0, 0.2, 40)
	var yaw0 := 0.0; var pit0 := 0.2
	for r in [0.8, 1.5, 2.5]:
		for k in 8:
			for h in [0.9, 1.8, 2.8]:
				var a := k * TAU / 8.0
				var lens := SIGN + Vector3(sin(a) * r, h, cos(a) * r)
				var c := { vesk = vesk, lens = lens }
				_settle(pl, cam, vesk, yaw0, pit0, 40)
				_refresh()
				for f in 20:
					cam.yaw = yaw0; cam.pitch = pit0; cam.look_idle = 0.0
					pl.global_position = vesk; pl.velocity = Vector3.ZERO
					cam.update(1.0 / 60.0, pl)
					await get_tree().process_frame
				var bl := 0
				for f in FRAMES:
					cam.yaw = yaw0; cam.pitch = pit0; cam.look_idle = 0.0
					pl.global_position = vesk; pl.velocity = Vector3.ZERO
					cam.update(1.0 / 60.0, pl)
					_force(cam, c)
					await get_tree().process_frame
					_force(cam, c)
					var sg := _sign_blocked(cam)
					if sg: bl += 1
				for f in 40:
					cam.yaw = yaw0; cam.pitch = pit0; cam.look_idle = 0.0
					pl.global_position = vesk; pl.velocity = Vector3.ZERO
					cam.update(1.0 / 60.0, pl)
					await get_tree().process_frame
				for u in preload("res://scripts/level/cam293/cam293.gd")._signs:
					if u.root.global_position.distance_to(SIGN) < 1.5 and (u.ms[0] as MeshInstance3D).layers == 0: stuck += 1
				spots += 1; tot += FRAMES; bad += bl
				if bl > 0: print("[fix343-sign] blocked %d/%d at r %.1f angle %d h %.1f lens %s" % [bl, FRAMES, r, k, h, lens.snapped(Vector3.ONE * 0.1)])
	print("[fix343-sign] RESULT blocked %d/%d frames over %d spots, still hidden after the lens left %d (fix343 %s)" % [bad, tot, spots, stuck, "off" if OS.get_cmdline_user_args().has("--no-fix343") else "on"])
	get_tree().quit()

## the sign's own meshes that are still drawn (layers != 0): 5+ of the 15 picture rays hit one within 2.5 m, or the lens is inside one
func _sign_blocked(cam) -> bool:
	var lens: Vector3 = (cam.camera as Node3D).global_position
	var vs := get_viewport().get_visible_rect().size
	var ms: Array = []
	for u in preload("res://scripts/level/cam293/cam293.gd")._signs:
		if u.root.global_position.distance_to(SIGN) < 1.5: ms = u.ms
	var hits := 0
	for sp in SAMPLES:
		var d: Vector3 = cam.camera.project_ray_normal(sp * vs)
		for m in ms:
			var mi := m as MeshInstance3D
			if not is_instance_valid(mi) or mi.layers == 0: continue
			var inv := mi.global_transform.affine_inverse()
			var h := _tri(mi.mesh).intersect_ray(inv * lens, inv.basis * d)
			if h.is_empty(): continue
			if (mi.global_transform * (h.position as Vector3)).distance_to(lens) < 2.5: hits += 1; break
	if hits >= 5: return true
	for m in ms:
		var mi := m as MeshInstance3D
		if not is_instance_valid(mi) or mi.layers == 0: continue
		if not (mi.global_transform * mi.get_aabb()).has_point(lens): continue
		var inv := mi.global_transform.affine_inverse(); var cnt := 0
		for ax in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			if not _tri(mi.mesh).intersect_ray(inv * lens, inv.basis * ax).is_empty(): cnt += 1
		if cnt >= 5: return true
	return false
