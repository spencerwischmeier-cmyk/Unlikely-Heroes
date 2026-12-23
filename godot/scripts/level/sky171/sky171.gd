extends Node
## sky171: two look fixes from the look audit (#7, #8). `--no-sky171` = off (the late area file skips this node).
##   far     the far skyline rings (sky49, shaders/skyline_far.gdshader) get `soft` = 1: anti-aliased silhouette edges
##           instead of cut-out steps, lower alpha, a little more haze, so they read as distant soft shapes. Pure
##           uniform change on the existing materials; nothing added. `--no-sky171-far` = old look.
##   cones   (also the far floating districts' rock cones in SkyWorld) the dark flat-violet cones under the islands, slabs, pads and ledges (CylinderMesh + L.mat_dark) are swapped for
##           a noise-bent rock mesh (smooth normals, tip skewed a little, radius and height jittered per cone) with ONE
##           shared rock shader (strata, warm/cool rock tones matching the island undersides, darker toward the tip,
##           fog-tinted with distance). Same size, position and count as before; no collision touched (they had none).
##           `--no-sky171-cones` = old look. Phone: fewer sides/rings, same shader (cheap; one material).
## No new nodes in the world, no lights, no instance uniforms.

const Device := preload("res://scripts/device.gd")
const N558 := preload("res://scripts/level/norm558/norm558.gd")
const ROCK := preload("res://shaders/sky171_rock.gdshader")
## solid559 (PC, on top of norm558): the narrow end's cap sits on the end itself, and under500 centres its engines on the now
## solid rock. `--no-solid559` = without both
static var SOLID: bool = N558.ON and Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-solid559")

var L
var env: Environment
var _mat: ShaderMaterial
var _cache := {}
var _t := 0.0
var _dump := OS.get_cmdline_user_args().has("--sky171-dump")
var stats := { cones = 0, far = 0 }

func build(level) -> void:
	L = level
	var args := OS.get_cmdline_user_args()
	var m = Game.main
	env = m.get("env") if m else null
	if not args.has("--no-sky171-far"): _far()
	if not args.has("--no-sky171-cones"): _cones()
	print("[sky171] far layers ", stats.far, ", cones ", stats.cones)

# ------------------------------------------------------------------ far skyline rings
func _far() -> void:
	for n in get_tree().root.find_children("FarLayer*", "MeshInstance3D", true, false):
		var mat := (n as MeshInstance3D).material_override as ShaderMaterial
		if mat == null: continue
		mat.set_shader_parameter("soft", 1.0)
		mat.set_shader_parameter("haze_mix", minf(0.9, float(mat.get_shader_parameter("haze_mix")) + 0.1))
		stats.far += 1

# ------------------------------------------------------------------ cones
func _cones() -> void:
	_mat = ShaderMaterial.new(); _mat.shader = ROCK
	_sync()
	var dark: Material = L.mat_dark
	for mi in L.find_children("*", "MeshInstance3D", true, false):
		var inst := mi as MeshInstance3D
		var cm := inst.mesh as CylinderMesh
		if cm == null: continue
		var district: bool = inst.get_parent().name == "SkyWorld" and cm.height >= 10.0 and cm.top_radius > cm.bottom_radius * 3.0 and inst.material_override is StandardMaterial3D
		if inst.material_override != dark and not district:
			if _dump and maxf(cm.top_radius, cm.bottom_radius) >= 1.5 and absf(cm.top_radius - cm.bottom_radius) > 0.5:
				print("[sky171-other] ", inst.get_path(), " pos=", inst.global_position, " r=", cm.top_radius, "/", cm.bottom_radius, " h=", cm.height, " col=", (inst.material_override as StandardMaterial3D).albedo_color if inst.material_override is StandardMaterial3D else "-")
			continue
		var big := maxf(cm.top_radius, cm.bottom_radius); var small := minf(cm.top_radius, cm.bottom_radius)
		if big < 0.8 or cm.height < 0.8 or small > big * 0.8: continue    # posts, pipes, drums: not cones
		inst.mesh = _rock_mesh(cm.top_radius, cm.bottom_radius, cm.height, int(hash(inst.global_position.snappedf(0.05))))
		if district and SOLID: inst.mesh = preload("res://scripts/level/g751/g751.gd").rock(inst.mesh, 14, int(hash(inst.global_position.snappedf(0.05))) & 0xffff)      # g751: a finer outline
		inst.material_override = _mat
		stats.cones += 1
	# below84's rim spikes (one multimesh of 5-sided cones, tinted purple by the under-island ambient): same rock, softer mesh
	for n in L.find_children("UnderSpikes", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		mmi.multimesh.mesh = preload("res://scripts/level/dangle687/dangle687.gd").spike(_rock_mesh(0.5, 0.03, 1.0, 5))   # dangle687: chipped, layered (PC)
		mmi.material_override = _mat
		stats.cones += 1

func _rock_mesh(r_top: float, r_bot: float, h: float, seed_: int) -> Mesh:
	var variant := absi(seed_) % 4
	var key := "%.2f_%.2f_%.2f_%d" % [r_top, r_bot, h, variant]
	if _cache.has(key): return _cache[key]
	var rng := RandomNumberGenerator.new(); rng.seed = absi(seed_) + 17
	var sides := 8 if Device.phone() else 14
	var rings := 3 if Device.phone() else 7
	var jit := 0.22                                     # radius jitter at the widest
	var skew := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * big_r(r_top, r_bot) * 0.22
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ph := rng.randf() * TAU
	var wob := [rng.randf_range(0.5, 1.5), rng.randf_range(0.5, 1.5)]
	var arrv := PackedVector3Array()
	for j in rings + 1:
		var t := float(j) / rings                      # 0 at the +y end (r_top) .. 1 at the -y end (r_bot)
		var rr := lerpf(r_top, r_bot, t)
		# stalactite taper: slightly concave toward the narrow end
		var narrow_end_bottom := r_bot < r_top
		var tt := t if narrow_end_bottom else 1.0 - t
		rr *= 1.0 - 0.12 * sin(tt * PI)
		var y := h * 0.5 - h * t
		var edge := 0.0 if (j == 0 or j == rings) else 1.0
		var off := skew * (t * t if narrow_end_bottom else (1.0 - t) * (1.0 - t))
		for i in sides:
			var a := TAU * float(i) / sides
			var n := 1.0 + jit * edge * (rng.randf() - 0.5) * 2.0 + 0.12 * edge * sin(a * wob[0] * 2.0 + ph + t * 3.0)
			var yy := y + edge * h * 0.035 * (rng.randf() - 0.5) * 2.0
			var r := maxf(rr * n, 0.0)
			st.set_uv(Vector2(float(i) / sides, t))
			var pv := Vector3(cos(a) * r + off.x, yy, sin(a) * r + off.y)
			arrv.append(pv); st.add_vertex(pv)
	for j in rings:
		for i in sides:
			var a := j * sides + i; var b := j * sides + (i + 1) % sides
			var c := (j + 1) * sides + i; var d := (j + 1) * sides + (i + 1) % sides
			# clockwise seen from outside (Godot front face); norm558: the old order was the other way round
			if N558.ON:
				st.add_index(a); st.add_index(c); st.add_index(b)
				st.add_index(b); st.add_index(c); st.add_index(d)
				continue
			st.add_index(a); st.add_index(b); st.add_index(c)
			st.add_index(b); st.add_index(d); st.add_index(c)
	st.generate_normals()
	var mesh := st.commit()
	# end caps (only when the end is wide enough to be seen): flat fans
	for end in [0, 1]:
		var rad: float = r_top if end == 0 else r_bot
		if rad < 0.15: continue
		var cs := SurfaceTool.new(); cs.begin(Mesh.PRIMITIVE_TRIANGLES)
		var yc := h * 0.5 if end == 0 else -h * 0.5
		var nrm := Vector3.UP if end == 0 else Vector3.DOWN
		var base := (0 if end == 0 else rings) * sides
		var c0 := Vector3(0, yc, 0)
		if SOLID:      # the narrow end is off the axis: a cap round the axis stuck out as a flat spike
			c0 = Vector3.ZERO
			for i in sides: c0 += arrv[base + i] / sides
		for i in sides:
			var p1: Vector3 = arrv[base + i]; var p2: Vector3 = arrv[base + (i + 1) % sides]
			cs.set_normal(nrm); cs.set_uv(Vector2(0.5, 0.0 if end == 0 else 1.0))
			var tri := [c0 + Vector3(0, 0, 0), p1, p2] if (end == 1) != N558.ON else [c0, p2, p1]
			for v in tri: cs.set_normal(nrm); cs.add_vertex(v)
		cs.commit(mesh)
	_cache[key] = mesh
	return mesh

static func big_r(a: float, b: float) -> float:
	return maxf(a, b)

func _process(dt: float) -> void:
	_t += dt
	if _t > 0.3: _t = 0.0; _sync()

## the rock's distance haze follows the live fog colour (each area has its own mood)
func _sync() -> void:
	if _mat == null or env == null: return
	_mat.set_shader_parameter("haze", env.fog_light_color)
