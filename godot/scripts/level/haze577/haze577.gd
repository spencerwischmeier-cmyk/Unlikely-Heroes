extends RefCounted
## haze577: the big always-on mist, steam, dust and smoke puffs met floors and walls in a straight line: their soft edge was
## 0.4-1.2 m whether the puff was half a metre or fifty across. On PC the edge is now half the puff's width, and a smoke puff
## is gone before its card's border (some showed a straight side). Same puffs, places, amounts, sizes, colours and drift.
## Glows (additive) and small puffs are left alone. Phones: nothing.
## `--no-haze577` = off. `--haze577-log` = what was changed.
const Device := preload("res://scripts/device.gd")
const SMOKE := preload("res://shaders/smoke_particle.gdshader")
const SHARE := 0.5           # soft edge as a share of the puff's width
const SMALLEST := 1.5        # metres: puffs under this keep theirs
const MOST := 8.0

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-haze577") and not Device.phone()

static func watch(L: Node3D) -> void:
	for secs in [3.0, 15.0]:                       # again for what late builders add
		await L.get_tree().create_timer(secs, false).timeout
		if not is_instance_valid(L) or not L.is_inside_tree(): return
		if F615.ON:                                # first615: the search a slice a frame
			var found: Array = []
			for cls in ["CPUParticles3D", "GPUParticles3D"]:
				var w := S498.Walk.new(L, cls)
				while not w.step():
					if not await preload("res://scripts/level/flake265/flake265.gd").frame(L): return
				found.append_array(w.out)
			# (last, with no wait after it: a burst found early can be gone by now)
			apply(L, found.filter(func(n: Variant) -> bool: return is_instance_valid(n) and (n as Node).is_inside_tree())); continue
		apply(L)

const F615 := preload("res://scripts/level/first615/first615.gd")
const S498 := preload("res://scripts/level/spike498/spike498.gd")
static func apply(L: Node3D, found: Variant = null) -> int:
	var log_on := OS.get_cmdline_user_args().has("--haze577-log")
	var bills = null                                # FX's own pooled looks (fight effects): never touched
	var fx := L.get_tree().root.get_node_or_null("FX")
	if fx: bills = fx.get("_bills")
	var keep: Array = (bills as Dictionary).values() if bills is Dictionary else []
	var users := {}                                 # material id -> [material, {edge it should have: [systems]}]
	for g in (found if found != null else L.find_children("*", "GeometryInstance3D", true, false)):
		if not (g is CPUParticles3D or g is GPUParticles3D): continue
		var quad := _quad(g)
		if quad == null: continue
		var m: Material = g.material_override if g.material_override else quad.material
		if m is ShaderMaterial:
			if (m as ShaderMaterial).shader == SMOKE: (m as ShaderMaterial).set_shader_parameter("soft_k", SHARE)
			continue
		var b := m as StandardMaterial3D
		if b == null or b.blend_mode != BaseMaterial3D.BLEND_MODE_MIX or b.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED or keep.has(b): continue
		var wide := width(g, quad)
		var edge := snappedf(minf(wide * SHARE, MOST), 0.25) if wide >= SMALLEST else 0.0
		var u: Array = users.get_or_add(b.get_instance_id(), [b, {}])
		(u[1].get_or_add(edge, []) as Array).append(g)
	var n := 0
	for u in users.values():
		var b: StandardMaterial3D = u[0]
		var now := b.proximity_fade_distance if b.proximity_fade_enabled else 0.0
		for edge in u[1]:
			if edge <= now: continue
			var c := b
			if u[1].size() > 1: c = b.duplicate()      # puffs of other sizes use it too: these get their own copy
			c.proximity_fade_enabled = true; c.proximity_fade_distance = edge
			for g in u[1][edge]:
				if c != b:
					if g.material_override: g.material_override = c
					else: _quad(g).material = c
				n += 1
				if log_on: print("[haze577] %s: edge %.2f -> %.2f m" % [g.get_path(), now, edge])
	if log_on: print("[haze577] %d systems" % n)
	return n

static func _quad(g: GeometryInstance3D) -> QuadMesh:
	return ((g as GPUParticles3D).draw_pass_1 if g is GPUParticles3D else (g as CPUParticles3D).mesh) as QuadMesh

## the width of a system's biggest puff, in metres
static func width(g: GeometryInstance3D, quad: QuadMesh) -> float:
	var s := 1.0
	var cv: Curve = null
	if g is CPUParticles3D:
		s = (g as CPUParticles3D).scale_amount_max; cv = (g as CPUParticles3D).scale_amount_curve
	elif (g as GPUParticles3D).process_material is ParticleProcessMaterial:
		var pm := (g as GPUParticles3D).process_material as ParticleProcessMaterial
		s = pm.scale_max
		if pm.scale_curve is CurveTexture: cv = (pm.scale_curve as CurveTexture).curve
	if cv:
		var top := 0.0
		for i in 11: top = maxf(top, cv.sample(i / 10.0))
		s *= top
	return minf(quad.size.x, quad.size.y) * s * g.global_basis.get_scale().x
