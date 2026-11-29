extends SceneTree
## Measures Vesk's locomotion clips for speed-matched, foot-phase-matched blending in player.gd:
## ground speed (how fast the planted foot slides back under the hips) and the left-foot-forward phase.
##   godot --headless --path . -s res://tools/vesk_clip_info.gd -- walk,run,run_alt [--lib=res://models/vesk_moves.res]

func _init() -> void:
	var names := PackedStringArray(["run"])
	var lib_path := "res://models/vesk_moves.res"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lib="): lib_path = a.substr(6)
		elif not a.begins_with("--"): names = a.split(",")
	var h: Node = load("res://models/vesk.glb").instantiate()
	var ap: AnimationPlayer = h.find_child("AnimationPlayer", true, false)
	var sk: Skeleton3D = h.find_child("Skeleton3D", true, false)
	if ResourceLoader.exists(lib_path): ap.add_animation_library("m", load(lib_path))
	var fl := sk.find_bone("foot.L"); var fr := sk.find_bone("foot.R")
	for n in names:
		var nm := n if ap.has_animation(n) else "m/" + n
		var a := ap.get_animation(nm)
		var steps := 120
		var dtt := a.length / steps
		var samples := []
		for i in steps + 1:
			samples.append([_foot(sk, a, fl, i * dtt), _foot(sk, a, fr, i * dtt)])
		var best := -INF; var phase := 0.0; var worst := INF
		var miny := INF
		for i in steps: miny = minf(miny, minf(samples[i][0].y, samples[i][1].y))
		var vs := []
		for i in steps:
			var d: float = samples[i][0].z - samples[i][1].z
			if d > best: best = d; phase = float(i) / steps
			worst = minf(worst, d)
			for f in 2:
				var p0: Vector3 = samples[i][f]; var p1: Vector3 = samples[i + 1][f]
				if p0.y < miny + 0.03: vs.append(-(p1.z - p0.z) / dtt)
		vs.sort()
		var med: float = vs[vs.size() / 2] if vs.size() else 0.0
		# stride: the feet swing from +A to -A apart and back each cycle, so the hips cover about 2A per cycle
		print("%s len=%.3f contact_speed=%.2f stride_speed=%.2f (x0.9 model scale) left_fwd_phase=%.3f" % [n, a.length, med * 0.9, (best - worst) * 0.9 / a.length, phase])
	quit()

## a bone's skeleton-space position at time t, straight from the clip's tracks
func _foot(sk: Skeleton3D, a: Animation, bi: int, t: float) -> Vector3:
	var x := Transform3D()
	var b := bi
	while b >= 0:
		var path := NodePath("Vesk/Skeleton3D:" + sk.get_bone_name(b))
		var rt := a.find_track(path, Animation.TYPE_ROTATION_3D)
		var pt := a.find_track(path, Animation.TYPE_POSITION_3D)
		var r := a.rotation_track_interpolate(rt, t) if rt >= 0 else sk.get_bone_rest(b).basis.get_rotation_quaternion()
		var p := a.position_track_interpolate(pt, t) if pt >= 0 else sk.get_bone_rest(b).origin
		x = Transform3D(Basis(r), p) * x
		b = sk.get_bone_parent(b)
	return x.origin
