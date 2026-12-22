extends Node3D
## below84: what lies below and around the floating islands (built by areas/zzzzzz_below84.gd; `--no-below84` = off,
## `--no-below84-sea/-under/-rocks` = one part off). Builds on sky49 (far rings) and docks/sky.gd (towers, thin cloud
## layers), changes neither and does not touch the fog or grade (light75). Nothing here collides.
##   sea    one big soft cloud floor far under everything (y -135, shaders/below84_sea.gdshader): the tower trunks
##          of the city below now rise out of cloud instead of ending in haze; sun-side billows, slow drift, fades
##          into the live fog colour and away at the horizon
##   under  island undersides dressed from the island table (L.islands/heights/thicks): rock spikes along the rim,
##          hanging roots, pipes ending in warm lamp beads, all in 4 multimeshes with shared materials
##   rocks  small floating rocks with grass tops, cottages and trees at 70-300 m, bobbing slowly (one multimesh each)
## Phone tier (perf79: over budget already): sea + rock spikes only (2 draws), 5 rocks with no cottages (3 draws).
## PC: about 10 draws in all. No lights, no instance uniforms (multimesh colour only).

const Device := preload("res://scripts/device.gd")
const M := preload("res://scripts/mats.gd")
const SEA := preload("res://shaders/below84_sea.gdshader")
const ROCK := preload("res://shaders/below84_rock.gdshader")
const A496 := preload("res://scripts/level/arena496/arena496.gd")      # arena496: the undersides hang under the islands' final places
const SEA_Y := -135.0

var L
var env: Environment
var sun: DirectionalLight3D
var _sea_mat: ShaderMaterial
var _t := 0.0

func build(level) -> void:
	L = level
	var m = Game.main
	env = m.get("env") if m else null
	sun = m.get("sun") if m else null
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-below84-sea"): _sea()
	if not args.has("--no-below84-under"): _under()
	if not args.has("--no-below84-rocks"): _rocks()
	set_process(_sea_mat != null)

func _process(dt: float) -> void:
	_t += dt
	if _t < 0.2: return
	_t = 0.0
	if env: _sea_mat.set_shader_parameter("haze", env.fog_light_color)
	if sun:
		var d := -sun.global_transform.basis.z
		_sea_mat.set_shader_parameter("sun_dir", Vector2(d.x, d.z).normalized())
	var cam := get_viewport().get_camera_3d()
	if cam: get_node("Sea").global_position = Vector3(cam.global_position.x, SEA_Y, cam.global_position.z)

func _sea() -> void:
	var pl := PlaneMesh.new(); pl.size = Vector2(6400, 6400); pl.subdivide_width = 0; pl.subdivide_depth = 0
	pl.custom_aabb = AABB(Vector3(-3200, -1, -3200), Vector3(6400, 2, 6400))
	_sea_mat = ShaderMaterial.new(); _sea_mat.shader = SEA
	_sea_mat.set_shader_parameter("lite", 1.0 if Device.phone() else 0.0)
	_sea_mat.render_priority = -5
	var mi := MeshInstance3D.new(); mi.name = "Sea"; mi.mesh = pl; mi.material_override = _sea_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 4000.0
	mi.position = Vector3(25, SEA_Y, 0)
	add_child(mi)

# ---------------------------------------------------------------- island undersides

func _mm(mesh: Mesh, mat: Material, items: Array, nm: String) -> void:
	if items.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
	mm.mesh = mesh; mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, items[i][0]); mm.set_instance_color(i, items[i][1])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; mi.name = nm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

static func _cone(top_r: float, bot_r: float, sides: int) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = top_r; c.bottom_radius = bot_r; c.height = 1.0
	c.radial_segments = sides; c.rings = 1
	return c

func _covered(p: Vector3, self_name: String) -> bool:
	for n in L.islands:
		if n == self_name: continue
		var r: Rect2 = A496.under(L, n)
		if r.grow(0.6).has_point(Vector2(p.x, p.z)) and float(L.heights[n]) - float(L.thicks.get(n, 1.2)) - 0.1 <= p.y + 0.4:
			return true
	return false

func _under() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 8484
	var ph := Device.phone()
	var step := 5.5 if ph else 2.6
	var spikes := []; var roots := []; var pipes := []; var lamps := []
	for n in L.islands:
		var r: Rect2 = A496.under(L, n)
		if r.size.x * r.size.y < 20.0: continue
		var y: float = L.heights[n]
		if OS.get_cmdline_user_args().has("--below84-dump"): print("[b84island] ", n, " ", r, " y=", y, " th=", L.thicks.get(n, 1.2))
		var top := y - float(L.thicks.get(n, 1.2)) + 0.25          # tops of the hanging bits sit just inside the slab
		var sz := minf(r.size.x, r.size.y)
		var tint := Color(0.85 + rng.randf() * 0.15, 0.82 + rng.randf() * 0.15, 0.8 + rng.randf() * 0.15)
		# walk the rim: 4 sides, each with a little inset so spikes hang off the slab edge
		var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for s in 4:
			var a: Vector2 = corners[s]; var b: Vector2 = corners[(s + 1) % 4]
			var len := a.distance_to(b)

			var k := maxf(1.0, floorf(len / step))
			for i in int(k):
				var u := (float(i) + rng.randf_range(0.2, 0.8)) / k
				var q := a.lerp(b, u)
				var c := r.get_center()
				var dir := (c - q).normalized()
				q += dir * rng.randf_range(0.9, 1.5)
				var p := Vector3(q.x, top, q.y)
				if _covered(p, n): continue
				var h := rng.randf_range(1.8, 4.2) + sz * 0.07
				var w := rng.randf_range(0.7, 1.3) + sz * 0.02
				var roll := rng.randf()
				if roll < 0.62:   # rock spike (a cluster of one or two)
					spikes.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, h, w)), p - Vector3(0, h * 0.5, 0)), tint * rng.randf_range(0.8, 1.05)])
					if rng.randf() < 0.45:
						var h2 := h * rng.randf_range(0.4, 0.65); var w2 := w * 0.6
						spikes.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w2, h2, w2)), p + Vector3(rng.randf_range(-0.8, 0.8), -h2 * 0.5, rng.randf_range(-0.8, 0.8))), tint * 0.9])
				elif roll < 0.82 and not ph:   # hanging roots
					for j in rng.randi_range(2, 3):
						var rl := rng.randf_range(2.0, 5.5)
						var o := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
						roots.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, rl, 1)), p + o - Vector3(0, rl * 0.5, 0)), Color(0.55, 0.45, 0.32).lerp(Color(0.38, 0.5, 0.3), rng.randf())])
				elif not ph:   # pipe with a lamp bead on the end
					var pl := rng.randf_range(1.2, 3.4)
					pipes.append([Transform3D(Basis().scaled(Vector3(1, pl, 1)), p - Vector3(0, pl * 0.5, 0)), Color(0.34, 0.38, 0.44).lerp(Color(0.62, 0.4, 0.26), rng.randf() * 0.6)])
					lamps.append([Transform3D(Basis(), p - Vector3(0, pl + 0.12, 0)), Color.WHITE])
	var rock := M.std(Color(0.5, 0.47, 0.5), 0.0, 0.92); rock.vertex_color_use_as_albedo = true
	var root := M.std(Color.WHITE, 0.0, 1.0); root.vertex_color_use_as_albedo = true
	var pipe := M.std(Color.WHITE, 0.5, 0.5); pipe.vertex_color_use_as_albedo = true
	var spike_mesh := _cone(0.5, 0.02, 5)
	var root_mesh := _cone(0.07, 0.015, 4)
	var pipe_mesh := _cone(0.16, 0.16, 6)
	var lamp_mesh := SphereMesh.new(); lamp_mesh.radius = 0.2; lamp_mesh.height = 0.4; lamp_mesh.radial_segments = 6; lamp_mesh.rings = 3
	_mm(spike_mesh, rock, spikes, "UnderSpikes")
	_mm(root_mesh, root, roots, "UnderRoots")
	_mm(pipe_mesh, pipe, pipes, "UnderPipes")
	_mm(lamp_mesh, M.glow(Color(1.0, 0.72, 0.38), 3.0), lamps, "UnderLamps")
	preload("res://scripts/level/dangle687/dangle687.gd").dress(self)   # roots, pipes and lamps up close (PC)

# ---------------------------------------------------------------- floating rocks in the middle distance

func _rocks() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 4242
	var want := 5 if Device.phone() else 18
	var r95 := not Device.phone() and not OS.get_cmdline_user_args().has("--no-rock95")   # rock95: craggy sky-islets (rock95/islets.gd)
	var islets := []
	var placed := []
	var tries := 0
	var body := []; var tops := []; var houses := []; var roofs := []; var trees := []
	var tints := [Color(0.5, 0.48, 0.55), Color(0.56, 0.5, 0.5), Color(0.45, 0.48, 0.56)]
	while placed.size() < want and tries < 800:
		tries += 1
		var a := rng.randf() * TAU
		var dist := rng.randf_range(85.0, 330.0)
		var cx := 25.0 + cos(a) * dist
		var cz := 5.0 + sin(a) * dist * 1.25
		var R := rng.randf_range(5.0, 11.0)
		var y := rng.randf_range(-52.0, -2.0) + clampf((dist - 120.0) * 0.12, 0.0, 30.0)
		if y > -18.0 and dist < 130.0: continue
		var ok := true
		for n in L.islands:
			var rc: Rect2 = L.islands[n]
			if rc.grow(R + 30.0).has_point(Vector2(cx, cz)): ok = false; break
		if not ok: continue
		for q in placed:
			if Vector2(q.x - cx, q.z - cz).length() < 60.0: ok = false; break
		if not ok: continue
		# the sky districts of docks/sky.gd
		for dd in [Vector3(205, -6, 10), Vector3(170, 4, -120), Vector3(60, -12, 175), Vector3(-150, 0, -150), Vector3(-190, -10, 60), Vector3(110, 14, -210), Vector3(260, -24, 120), Vector3(-60, 8, -230)]:
			if Vector2(dd.x - cx, dd.z - cz).length() < 70.0: ok = false; break
		if not ok: continue
		placed.append(Vector3(cx, y, cz))
		if OS.get_cmdline_user_args().has("--below84-dump"): print("[b84rock] ", placed.size() - 1, " ", Vector3(cx, y, cz), " R=", R)
		if r95: islets.append([Vector3(cx, y, cz), R]); continue
		var id := float(placed.size()) / 17.0 + 0.05
		var cust := Color(id, 0, 0, 0)
		var tint: Color = tints[placed.size() % 3]
		var hh := R * rng.randf_range(1.2, 1.9)
		body.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(R, hh, R)), Vector3(cx, y - hh * 0.5, cz)), tint, cust])
		var h2 := hh * 0.55; var o := Vector3(rng.randf_range(-0.3, 0.3) * R, 0, rng.randf_range(-0.3, 0.3) * R)
		body.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(R * 0.45, h2, R * 0.45)), Vector3(cx, y - hh - h2 * 0.35, cz) + o), tint * 0.85, cust])
		tops.append([Transform3D(Basis().scaled(Vector3(R * 1.02, 0.7, R * 1.02)), Vector3(cx, y + 0.15, cz)), Color(0.42, 0.62, 0.38).lerp(Color(0.6, 0.66, 0.4), rng.randf()), cust])
		for k in (0 if Device.phone() else rng.randi_range(0, 2)):
			var ang := rng.randf() * TAU; var rr := rng.randf_range(0.0, R * 0.55)
			var hp := Vector3(cx + cos(ang) * rr, y + 0.5, cz + sin(ang) * rr)
			var w := rng.randf_range(1.6, 2.6)
			houses.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, w * 0.8, w * 1.2)), hp + Vector3(0, w * 0.4, 0)), [Color(0.95, 0.88, 0.72), Color(0.85, 0.9, 0.92), Color(0.93, 0.78, 0.7)][rng.randi() % 3], cust])
			roofs.append([Transform3D(Basis().scaled(Vector3(w * 0.85, w * 0.7, w * 0.85)), hp + Vector3(0, w * 0.8 + w * 0.35, 0)), [Color(0.75, 0.38, 0.3), Color(0.3, 0.5, 0.65)][rng.randi() % 2], cust])
		for k in rng.randi_range(2, 5):
			var ang := rng.randf() * TAU; var rr := rng.randf_range(R * 0.2, R * 0.85)
			var th := rng.randf_range(2.0, 4.0)
			trees.append([Transform3D(Basis().scaled(Vector3(th * 0.4, th, th * 0.4)), Vector3(cx + cos(ang) * rr, y + 0.5 + th * 0.5, cz + sin(ang) * rr)), Color(0.28, 0.5, 0.34).lerp(Color(0.4, 0.6, 0.3), rng.randf()), cust])
	if r95:
		preload("res://scripts/level/rock95/islets.gd").build(self, islets); return
	var mat := ShaderMaterial.new(); mat.shader = ROCK
	var rock_mesh := _cone(0.5, 0.12, 7)
	var top_mesh := _cone(0.5, 0.46, 9)
	var box := BoxMesh.new(); box.size = Vector3.ONE
	var roof_mesh := _cone(0.0, 0.5, 4)
	var tree_mesh := _cone(0.0, 0.5, 6)
	for e in [[rock_mesh, body, "RockBodies"], [top_mesh, tops, "RockTops"], [box, houses, "RockHouses"], [roof_mesh, roofs, "RockRoofs"], [tree_mesh, trees, "RockTrees"]]:
		_mm_custom(e[0], mat, e[1], e[2])

func _mm_custom(mesh: Mesh, mat: Material, items: Array, nm: String) -> void:
	if items.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true
	mm.mesh = mesh; mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, items[i][0]); mm.set_instance_color(i, items[i][1]); mm.set_instance_custom_data(i, items[i][2])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; mi.name = nm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 20.0
	add_child(mi)
