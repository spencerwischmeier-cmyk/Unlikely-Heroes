extends "res://scripts/level/g630/g630_bench.gd"
## g661 ghosting bench (test tool): things that move fast in the level, moving as they do there, seen by a camera that stands
## still. Same two pictures a frame as g630_bench.gd: the game's (TAA) and a perfect one without TAA, of the same instant.
##   xvfb-run -a godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 64x64 --fixed-fps 60 \
##     -s res://scripts/level/g661/g661_bench.gd -- --sky --quality=pc --out=<dir> [--only=birds,drone] [--aa=none] [--freeze] [--frames=16]
## --aa=none: 2x MSAA only, the floor any TAA fix can reach. --freeze: nothing moves, what TAA costs a still thing.
## --empty: only the wall, which the score needs to know where the thing is.
## --fix[=drone,birds]: with g661's shader. --g706: with g706.gd's way (the bots: hover,dart,roll,launch,jib,drop).
## g661_score.py reads the frames.
var clock := 0.0
var movers := {}      # name -> func(clock)

func _sky() -> Array:
	pan = 0.0
	if _a("--freeze") != "": Engine.time_scale = 0.0
	var o := []; var dark := StandardMaterial3D.new(); dark.albedo_color = Color(0.12, 0.13, 0.16); dark.roughness = 0.6
	# a flock on its round (docks/anim.gd)
	var h := Node3D.new(); var B = load("res://scripts/level/flock588/flock588.gd"); var it := []; var rng := RandomNumberGenerator.new(); rng.seed = 31
	for k in 14: it.append([Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), Vector3(rng.randf_range(-6, 6), rng.randf_range(-1.5, 1.5), rng.randf_range(-6, 6) - k * 0.4)), Color.WHITE, Color(rng.randf(), rng.randf(), 0, 0)])
	var fl := Node3D.new(); h.add_child(fl); load("res://scripts/level/docks/sky.gd")._mm(fl, B.mesh(), B.material(), it, true)
	movers.birds = func(c: float) -> void:
		var a := c * 0.09 + 1.2; fl.position = Vector3(cos(a) * 40 - cos(1.25) * 40, sin(a * 2.0) * 2.5 - sin(2.5) * 2.5, sin(a) * 28 - sin(1.25) * 28); fl.rotation.y = atan2(-sin(a) * 40, cos(a) * 28)
	o.append(["birds", h, Vector3(0, 0, -3), Vector3(0.5, -0.25, 0.8), [35.0, 80.0]])
	# a pennant
	h = Node3D.new(); var mi := MeshInstance3D.new(); mi.mesh = load("res://scripts/level/routes/routes_look.gd").kit("rt_pennant_a").mesh; h.add_child(mi)
	for i in mi.mesh.get_surface_count():
		var pm := flag_material(mi.mesh.surface_get_material(i)); if pm: mi.set_surface_override_material(i, pm)
	o.append(["flag", h, Vector3(0, -0.4, 0), Vector3(0.3, -0.1, 1), [7.0, 20.0]])
	# a cargo drone (docks/depot.gd _drone)
	h = Node3D.new(); var d := Node3D.new(); h.add_child(d); var paint := StandardMaterial3D.new(); paint.albedo_color = Color(0.95, 0.72, 0.15)
	var hull := _box(d, Vector3.ZERO, Vector3(1.1, 0.4, 1.1), paint); var lid := _box(d, Vector3(0, 0.25, 0), Vector3(0.6, 0.2, 0.6), dark); var arms := []; var bars := []; var rotors := []
	var dm := StandardMaterial3D.new(); dm.albedo_color = Color(0.2, 0.22, 0.25, 0.35); dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; dm.metallic = 0.2; dm.roughness = 0.5
	for c in [Vector3(-0.9, 0.1, -0.9), Vector3(0.9, 0.1, -0.9), Vector3(-0.9, 0.1, 0.9), Vector3(0.9, 0.1, 0.9)]:
		var arm := _box(d, c * 0.55, Vector3(0.9, 0.08, 0.1), dark); arm.rotation.y = atan2(-c.z, c.x); arms.append(arm)
		var r := Node3D.new(); r.position = c + Vector3(0, 0.12, 0); d.add_child(r); rotors.append(r)
		var disc := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 0.55; cy.bottom_radius = 0.55; cy.height = 0.02; cy.radial_segments = 16; disc.mesh = cy; disc.material_override = dm; r.add_child(disc)
		bars.append(_box(r, Vector3.ZERO, Vector3(1.0, 0.03, 0.1), dark))
	load("res://scripts/level/dock545/dock545.gd").drone(d, hull, lid, arms, bars, dark)
	movers.drone = func(c: float) -> void:
		d.position = Vector3(6.0 * c - 3.0, 0, 0)
		for r in rotors: r.rotation.y = 30.0 * c
	o.append(["drone", h, Vector3(0, 0, 0), Vector3(0.05, 0.5, 1), [14.0, 35.0]])
	# a wind turbine at work (level_skyharbor.gd) and a vent fan (kit.gd ANIMS): the game's own rotors, turned here
	h = Node3D.new(); var tr := _part("wind_turbine", "rotor"); h.add_child(tr)
	movers.turbine = func(c: float) -> void: tr.rotation.z = -9.0 * c
	o.append(["turbine", h, Vector3.ZERO, Vector3(0.3, -0.2, 1), [25.0, 60.0]])
	h = Node3D.new(); var fan := _part("vent_stack", "fan"); h.add_child(fan)
	movers.fan = func(c: float) -> void: fan.rotation.y = TAU / 1.2 * c
	o.append(["fan", h, Vector3.ZERO, Vector3(0.2, 1.2, 1), [8.0, 20.0]])
	# the swing rope (player.gd _step_swing)
	h = Node3D.new(); var rope := MeshInstance3D.new(); var rm := CylinderMesh.new(); rm.top_radius = 0.035; rm.bottom_radius = 0.035; rm.height = 1.0; rope.mesh = rm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color.BLACK; gm.emission_enabled = true; gm.emission = Color(1, 0.8, 0.35); gm.emission_energy_multiplier = 3; rope.material_override = gm; h.add_child(rope)
	movers.rope = func(c: float) -> void:
		var th := -0.9 * cos(PI * fposmod(c + 0.2, 1.1) / 1.1); var hand := Vector3(sin(th) * 7.0, -cos(th) * 7.0, 0)
		rope.position = hand * 0.5; rope.basis = load("res://scripts/level/scaled453/scaled453.gd").line(-hand.normalized(), Vector3(1, 7.0, 1))
	o.append(["rope", h, Vector3(0, -5.0, 0), Vector3(0.1, 0.1, 1), [9.0, 18.0]])
	_foes(o)
	return o

## the bots and the Crane Bot (g706), in their own paint, moving as their scripts move them
func _foes(o: Array) -> void:
	# a Tin Hornet hovering (only its wings beat, enemy_hornet.gd _flap) and one darting past at 8 m/s
	for k in ["hover", "dart"]:
		var h := Node3D.new(); var n := Node3D.new(); h.add_child(n); var m := _bot(n, "res://models/hornet.glb"); var w := [m.find_child("wing_L", true, false), m.find_child("wing_R", true, false)]
		movers[k] = func(c: float) -> void:
			for i in 2: w[i].rotation.z = (1.0 if i == 0 else -1.0) * (0.15 + sin(c * 57.0 + i * 0.6) * 0.42)
			n.position = Vector3(0, sin(c * 1.3) * 0.5, 0) if k == "hover" else Vector3(8.0 * c - 3.6, 0, 0)
			n.rotation.z = 0.0 if k == "hover" else -0.4
		o.append([k, h, Vector3.ZERO, Vector3(0.2, 0.1, 1), [8.0, 18.0]])
	# a Scrap Roller at a run, and lit and launched (enemy_roller.gd SPEED, LAUNCH_SPEED)
	for k in ["roll", "launch"]:
		var h := Node3D.new(); var n := Node3D.new(); h.add_child(n); var m := _bot(n, "res://models/roller.glb"); var ball := m.find_child("ball", true, false) as Node3D; var v := 4.4 if k == "roll" else 19.0; var b := ball.basis
		movers[k] = func(c: float) -> void:
			n.position.x = v * (c - (0.45 if k == "roll" else 0.2)); ball.basis = Basis(Vector3(0, 0, -1), v * c / 0.55) * b
		o.append([k, h, Vector3(0, 0.6, 0), Vector3(0, 0.15, 1), [8.0, 18.0]])
	# the Crane Bot's jib and magnet on a sweep (its tip does about 31 m/s), and the magnet dropping at 60 m/s
	var h := Node3D.new(); var n := Node3D.new(); h.add_child(n); var bo := _bot(n, "res://models/chars/crane_boom.glb"); var mg := _bot(n, "res://models/chars/crane_magnet.glb"); mg.position = Vector3(0, -1.0, 10.0)
	bo.position.y = 0.6
	movers.jib = func(c: float) -> void: n.rotation.y = 3.1 * (c - 0.2)
	o.append(["jib", h, Vector3(2, 0, 7), Vector3(0.1, 0.35, 1), [14.0, 26.0]])
	var h2 := Node3D.new(); var g2 := Node3D.new(); h2.add_child(g2); _bot(g2, "res://models/chars/crane_magnet.glb")
	movers.drop = func(c: float) -> void: g2.position.y = maxf(0.3, 6.3 - maxf(0.0, c - 0.02) * 60.0)
	o.append(["drop", h2, Vector3(0, 1.8, 0), Vector3(0, 0.1, 1), [14.0, 26.0]])

## enemy.gd _collect's paint, without a bot
func _bot(p: Node3D, path: String) -> Node3D:
	var m: Node3D = load(path).instantiate(); p.add_child(m); var had := {}
	for g: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		for k in g.mesh.get_surface_count():
			var src := g.get_active_material(k) as StandardMaterial3D
			if not had.has(src):
				var c := src.duplicate() as StandardMaterial3D; c.emission_enabled = true; c.emission = Color.WHITE; c.emission_energy_multiplier = 0.0
				load("res://scripts/level/metal507/metal507.gd").wear(c, 2.6); load("res://scripts/level/rim124/rim124.gd").bot(c); had[src] = c
			g.set_surface_override_material(k, had[src])
	return m

static func _part(prop: String, part: String) -> Node3D:
	var at := Node3D.new(); var n: Node3D = load("res://scripts/kit.gd").place(at, prop, Vector3.ZERO, 0.0, 1.0, false)
	var src := n.find_child(part + "*", true, false) as Node3D; var c := Node3D.new()
	for g: MeshInstance3D in (src.find_children("*", "MeshInstance3D", true, false) + ([src] if src is MeshInstance3D else [])):
		var m := MeshInstance3D.new(); m.mesh = g.mesh; m.material_override = g.material_override; m.transform = Transform3D.IDENTITY if g == src else g.transform; c.add_child(m)
		for k in g.mesh.get_surface_count(): m.set_surface_override_material(k, g.get_active_material(k))
	at.free(); return c

static func flag_material(m: Material) -> Material:      # (its own sway, without wind225's shared gusts: the same kind of motion)
	var R = load("res://scripts/level/routes/route_life.gd"); var sh := Shader.new(); sh.code = R.SWAY_SHADER
	return R.new()._sway_material(m, 0.0, sh)

func _box(p: Node3D, at: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var g := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size; g.mesh = b; g.material_override = m; g.position = at; p.add_child(g); return g

## a wall of scenery-like detail behind the thing: on a plain sky TAA throws the old picture away by itself, on this it can't
func _wall() -> void:
	var sh := Shader.new(); sh.code = """shader_type spatial; render_mode unshaded;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
void fragment() { vec2 q = UV * 60.0; q.x += 0.5 * mod(floor(q.y), 2.0); vec2 f = fract(q); float j = step(0.08, f.x) * step(0.12, f.y);
	ALBEDO = mix(vec3(0.05, 0.05, 0.07), mix(vec3(0.16, 0.12, 0.10), vec3(0.62, 0.52, 0.42), h(floor(q))), j); }"""
	var m := ShaderMaterial.new(); m.shader = sh
	for p in props:
		for d in p[4]:
			var g := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2.ONE * d * 1.2; g.mesh = q; g.material_override = m; g.set_meta("at", d); root.add_child(g)
			var n: Vector3 = (p[3] as Vector3).normalized(); g.look_at_from_position(p[2] - n * maxf(d * 0.35, 6.0), p[2] - n * d); g.visible = false; walls["%s %d" % [p[0], int(d)]] = g
var walls := {}
var G = null

## --fix: the named things (all without a list) get g661's shader
func _fix() -> void:
	G = load("res://scripts/level/g661/g661.gd").new(); G.ready_param(); var names := _a("--fix").split(",")
	for p in props:
		if _a("--fix") == "1" or names.has(p[0]): for g in G._pieces(p[1]): G._dress(g, p[0])
	print("[g661] ", G.stats, " left alone ", G.left)

## --g706: the props are treated as g706.gd treats the bots, nothing else
func _foes_fix() -> void:
	F = load("res://scripts/level/g706/g706.gd").new(); var o := []; for p in props: o += F._pieces(p[1], [])
	F._bots[0] = [0, o]; keep.append(F)
	RenderingServer.frame_post_draw.connect(func() -> void: F._n += 1; F.refresh(F.pick(cams[0].global_position, 1.0 / 60.0), root.world_3d.scenario))
var F = null

func _process(dt: float) -> bool:
	if ready_ and i < steps.size():
		if walls.is_empty():
			_wall(); views[0].size = Vector2i(1920, 1080); cams[0].fov = 70.0
			if _a("--fix") != "": _fix()
			if _a("--g706") != "": _foes_fix()
		if t == 0: for k in walls: walls[k].visible = k == "%s %d" % [steps[i][0][0], int(steps[i][1])]
		if _a("--empty") != "": steps[i][0][1].position.y = -500.0
		if t == 0: clock = 0.0
		var f = movers.get(steps[i][0][0]); if f: f.call(clock)
		if _a("--freeze") == "": clock += 1.0 / 60.0
		elif t == 0: clock = 0.45
	var end := super(dt)
	for c in cams: c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if G: G.beat(cams[0], true)
	return end
