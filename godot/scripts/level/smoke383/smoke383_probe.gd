extends Node
## smoke383 probe (`--smoke383-probe`, dev): logs every smoke, steam, mist and dust emitter in level 1 and the FogVolume smoke
## columns, as they stand (run once with `--no-smoke383` for the before column): which way each one drifts against wind225's
## direction, whether nearby plumes disagree, whether a puff's path reaches a lid (ceiling, deck underside, wall) before it
## fades, whether its ramp ends transparent, its far cut-off fade, its phase randomness. Prints `[smoke383p]` lines and quits.
const S := preload("res://scripts/level/smoke383/smoke383.gd")
const W225 := preload("res://scripts/level/wind225/wind225.gd")

var L: Node
var _f := 0

func _physics_process(_dt: float) -> void:
	_f += 1
	if _f == 700: _report(); get_tree().quit()

func _world_g(p: Node3D, g: Vector3) -> Vector3:
	return p.global_transform.basis.orthonormalized() * g if bool(p.get("local_coords")) else g

func _report() -> void:
	var wd := S.wdir3()
	var wang := rad_to_deg(atan2(wd.z, wd.x))
	var on: bool = S.on() and S.inst != null
	var km: float = S.k_max() if on else 1.0
	var rows: Array = []
	var space := (L as Node3D).get_world_3d().direct_space_state
	for p in L.find_children("*", "GeometryInstance3D", true, false):
		if not (p is GPUParticles3D or p is CPUParticles3D): continue
		var kind := S.classify(p)
		if kind == "": continue
		var mo := S.motion(p)
		var g: Vector3 = _world_g(p, mo[0])
		var h := Vector2(g.x, g.z)
		var off_deg := absf(rad_to_deg(h.angle_to(Vector2(wd.x, wd.z)))) if h.length() > 0.01 else 180.0
		var bp := S.base_pull(p) if on else -1.0
		var gt := Vector3(g.x * km, g.y, g.z * km) if bp < 0.0 else Vector3(wd.x * bp * km, g.y, wd.z * bp * km)   # calm pull x the strongest gust
		var hit := S.first_touch(space, (p as Node3D).global_position, gt, mo, S.radius(p))
		var gi := p as GeometryInstance3D
		var rng := "-" if gi.visibility_range_end <= 0.0 else ("%dm %s" % [int(gi.visibility_range_end), "fade" if gi.visibility_range_fade_mode != 0 else "HARD"])
		var rnd: float = p.randomness
		var ex: float = p.explosiveness
		var tracked: bool = on and S.inst._seen.has(p.get_instance_id())
		var owner_s := String(p.get_parent().name)
		rows.append({ p = p, kind = kind, h = h, off = off_deg, hit = hit, life = mo[4], end = S.end_alpha(p), rng = rng, rnd = rnd, ex = ex,
			tracked = tracked, owner = owner_s })
	# neighbours that disagree (within 30 m, both drifting, > 30 degrees apart)
	var dis := 0; var pairs := 0
	for i in rows.size():
		for j in range(i + 1, rows.size()):
			var a: Dictionary = rows[i]; var b: Dictionary = rows[j]
			if (a.p as Node3D).global_position.distance_to((b.p as Node3D).global_position) > 30.0: continue
			pairs += 1
			var ha: Vector2 = a.h; var hb: Vector2 = b.h
			if ha.length() < 0.01 or hb.length() < 0.01 or absf(rad_to_deg(ha.angle_to(hb))) > 30.0: dis += 1
	var n_off := 0; var n_lid := 0; var n_end := 0; var n_hard := 0; var n_loop := 0; var sum_off := 0.0
	for r in rows:
		var lid := "-" if r.hit[0] < 0.0 else "%.1f/%.1fs %s" % [r.hit[0], r.life, r.hit[2]]
		var lid_hits: bool = r.hit[0] >= 0.0 and r.hit[0] < r.life * 0.97
		if lid_hits and r.p is GPUParticles3D and (r.p as GPUParticles3D).amount_ratio <= 0.0: lid = "silenced"; lid_hits = false
		if lid_hits: n_lid += 1
		if r.off > 30.0: n_off += 1
		sum_off += r.off
		if r.end > 0.04: n_end += 1
		if r.rng.contains("HARD"): n_hard += 1
		if r.ex > 0.0 and r.rnd < 0.3: n_loop += 1
		print("[smoke383p] %-26s %-5s at %-22s off-wind %5.1f deg pull %.2f | lid %-26s | life %.1f | end a %.2f | range %-10s | expl %.2f rand %.2f | %s %s" % [
			String((r.p as Node).name).left(26), r.kind, str((r.p as Node3D).global_position.snapped(Vector3.ONE * 0.1)), r.off, (r.h as Vector2).length(),
			lid if (lid_hits or lid == "silenced") else "-", r.life, r.end, r.rng, r.ex, r.rnd, r.owner, "gust" if r.tracked else ""])
	var cols := 0; var cols_off := 0
	for fv in L.find_children("*", "FogVolume", true, false):
		var sm := (fv as FogVolume).material as ShaderMaterial
		if sm == null or sm.shader == null or not String(sm.shader.resource_path).contains("smoke_column"): continue
		cols += 1
		var bx: Vector3 = (fv as Node3D).global_transform.basis.x
		var a := absf(rad_to_deg(Vector2(bx.x, bx.z).angle_to(Vector2(wd.x, wd.z))))
		if a > 30.0: cols_off += 1
		print("[smoke383p] COLUMN at %s lean %.2f leans %.0f deg off wind" % [str((fv as Node3D).global_position.snapped(Vector3.ONE * 0.1)), float(sm.get_shader_parameter("lean")), a])
	print("[smoke383p] SUMMARY %s: wind %.0f deg | emitters %d | >30 deg off wind %d (mean %.0f) | neighbour pairs %d, disagree %d | lid reached %d | ramp not fading %d | hard range cut %d | pulsed w/o randomness %d | columns %d, off wind %d | stats %s" % [
		"ON" if on else "OFF", wang, rows.size(), n_off, sum_off / maxf(1, rows.size()), pairs, dis, n_lid, n_end, n_hard, n_loop, cols, cols_off,
		S.inst.stats if on else {}])
	if on:
		for c in S.inst.clamps: print("[smoke383p] CLAMP %s at %s: life %.1f -> %.1f s under %s" % [c[0], (c[1] as Vector3).snapped(Vector3.ONE * 0.1), c[2], c[3], c[4]])
