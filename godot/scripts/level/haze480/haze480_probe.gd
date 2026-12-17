extends Node
## haze480 probe (dev, `--haze480-probe`; xvfb + `--rendering-method gl_compatibility`, --resolution 640x360 is enough,
## with --no-title --no-capture --no-bots --no-cutscenes). Lists every soft see-through sprite / particle material in
## level 1 (transparent and unshaded, billboard or particles), groups them by kind and tests one per look (material +
## sprite size). A test is an ARRIVAL, the way dark479's canyon stills caught the docks haze: Vesk (hidden) goes far away
## so the follow-me airs and the wake-on-approach emitters stop, then he and the lens arrive together (follow-me airs:
## Vesk in the air's area, lens 1 m over him and again in the air's own layer; static emitters: lens at the nozzle and
## again in the middle of where its particles went; meshes: lens at the box centre). The frame's mean brightness is
## sampled every 8 physics frames for 240, then once more with the piece hidden. HIT = the darkest sample is under half
## of the hidden frame and 25+ darker (a blackout, not a soft haze). FX bursts (dust, puff, wisp, smoke trail, kick216's
## dust path) are fired at the lens. Prints `[haze480p]` lines and quits.
## Options: `--haze480-list` (list only), `--haze480-only=a,b` (kind substrings), `--haze480-nodedup` (every kind),
## `--haze480-up` (look a little up, sky behind), `--haze480-force-emit` (show and start hidden pieces: env477 calm),
## `--haze480-nofx`, `--haze480-shots=<prefix>` (A/B stills of hits), `--haze480-still` (also a still copy of one sprite
## held 0.15-3 m in front of the lens), `--haze480-from=n --haze480-to=m`.
var _a := OS.get_cmdline_user_args()
var cam: Camera3D
var shots := ""

static func _mat_of(g: GeometryInstance3D) -> Material:
	if g.material_override != null: return g.material_override
	var mesh: Mesh = null
	if g is MeshInstance3D: mesh = (g as MeshInstance3D).mesh
	elif g is CPUParticles3D: mesh = (g as CPUParticles3D).mesh
	elif g is GPUParticles3D: mesh = (g as GPUParticles3D).draw_pass_1
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh: mesh = (g as MultiMeshInstance3D).multimesh.mesh
	if g is MeshInstance3D and mesh and mesh.get_surface_count() > 0: return (g as MeshInstance3D).get_active_material(0)
	if mesh and mesh.get_surface_count() > 0: return mesh.surface_get_material(0)
	return null

static func soft(g: GeometryInstance3D) -> String:
	if g is Label3D: return ""
	var m := _mat_of(g)
	var parts := g is CPUParticles3D or g is GPUParticles3D
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		if b.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and b.blend_mode == BaseMaterial3D.BLEND_MODE_MIX: return ""
		if not (parts or b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or b.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED): return ""
		return "std tr%d bl%d sh%d bb%d fade%d %.1f-%.1f prox%s col %s" % [b.transparency, b.blend_mode, b.shading_mode, b.billboard_mode, b.distance_fade_mode, b.distance_fade_min_distance, b.distance_fade_max_distance, b.proximity_fade_enabled, b.albedo_color.to_html()]
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		var c := (m as ShaderMaterial).shader.code
		if not c.contains("ALPHA") and not c.contains("blend_add"): return ""
		if not (parts or c.contains("unshaded") or c.contains("billboard") or c.contains("MODELVIEW_MATRIX") or c.contains("blend_add")): return ""
		return "shader %s near-fade-in-code %s" % [(m as ShaderMaterial).shader.resource_path.get_file(), c.contains("VERTEX.z") or c.contains("-VERTEX")]
	return ""

static func kind(n: Node) -> String:
	var r := RegEx.create_from_string("[0-9@_]+$")
	var a := r.sub(String(n.name), "")
	var p := r.sub(String(n.get_parent().name), "") if n.get_parent() else ""
	return p + "/" + a

func _ready() -> void:
	for x in _a:
		if x.begins_with("--haze480-shots="): shots = x.substr(16)
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _mean() -> float:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(64, 36)
	var t := 0.0
	for y in 36:
		for x in 64:
			var c := img.get_pixel(x, y); t += (c.r + c.g + c.b) / 3.0
	return t / (64.0 * 36.0) * 255.0

func _arg(k: String, d: String) -> String:
	for x in _a: if x.begins_with(k + "="): return x.substr(k.length() + 1)
	return d

func _run() -> void:
	while Game.player == null or Game.level == null: await get_tree().process_frame
	await _frames(200)
	var L: Node = Game.level
	print("[haze480p] renderer %s tier %s vfx255 %s" % [RenderingServer.get_current_rendering_method(), preload("res://scripts/device.gd").tier(), preload("res://scripts/level/vfx255/vfx255.gd").wanted()])
	var groups := {}   # kind -> Array of instance ids
	var order: Array[String] = []
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if Game.player.is_ancestor_of(n): continue
		var s := soft(n as GeometryInstance3D)
		if s == "": continue
		var k := kind(n)
		if not groups.has(k): groups[k] = []; order.append(k)
		(groups[k] as Array).append(n.get_instance_id())
	var only := _arg("--haze480-only", "")
	var lo := int(_arg("--haze480-from", "0")); var hi := int(_arg("--haze480-to", "100000"))
	print("[haze480p] %d soft kinds, %d nodes" % [order.size(), groups.values().reduce(func(acc, v): return acc + v.size(), 0)])
	for i in order.size():
		var k := order[i]
		var n0 := instance_from_id(groups[k][0]) as GeometryInstance3D
		var ab := n0.global_transform * n0.get_aabb()
		print("[haze480p] kind %d %s x%d %s %s at %s size %s | %s" % [i, k, groups[k].size(), n0.get_class(), n0.get_path(), n0.global_position.snapped(Vector3.ONE * 0.1), ab.size.snapped(Vector3.ONE * 0.1), soft(n0)])
	if _a.has("--haze480-list"): get_tree().quit(); return
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	cam = Camera3D.new(); cam.fov = 70.0; cam.far = 1500.0; L.add_child(cam); cam.current = true
	Game.player.visible = false
	Game.player.set_physics_process(false)
	var spot := _floor(L, Vector2(0, 28)) + Vector3(0, 1.6, 0)   # Dock Plaza, eye height, Vesk parked under the lens
	Game.player.global_position = spot - Vector3(0, 1.0, 0)
	_look(spot)
	await _frames(10)
	if not shots.is_empty(): get_viewport().get_texture().get_image().save_png(shots + "_spot.png")
	# one test per look (material settings + sprite size): kinds that share a look share its result
	var sigs := {}
	for i in order.size():
		var k := order[i]
		if i < lo or i > hi: continue
		if only != "" and not Array(only.split(",")).any(func(o): return k.contains(o)): continue
		if not _volume(k):
			print("[haze480p] test %d %s skip (not a haze / dust / smoke / steam / veil volume)" % [i, k]); continue
		var g := instance_from_id(groups[k][0]) as GeometryInstance3D
		var sg := _sig(g)
		if sigs.has(sg) and not _a.has("--haze480-nodedup"):
			print("[haze480p] test %d %s same look as kind %d" % [i, k, sigs[sg]]); continue
		sigs[sg] = i
		var t0 := Time.get_ticks_msec()
		await _test(L, i, k, g)
		print("[haze480p] time %d %.1f s" % [i, (Time.get_ticks_msec() - t0) / 1000.0])
	if not _a.has("--haze480-nofx"): await _fx_tests()
	print("[haze480p] done")
	get_tree().quit()

## sky, sea, far skyline, traffic, signs and their plates, ground dots / decals / scorch marks, beacons and cues: not
## something the lens can sit inside, so not tested (they're listed)
const SKIP := ["SkyWorld/", "Below/Sea", "Jumpcue275Dot", "Contact/Contact434Dot", "@Label3D/", "WorldBeyond/", "Traffic/",
	"DodgerPing/", "Fx59Pool/", "ScorchMarks/", "WayBeacon/", "WayfindCues/", "Look/L52_", "FX/"]
static func _volume(k: String) -> bool:
	for s in SKIP: if k.begins_with(s) or k.contains(s): return false
	return true

static func _sig(g: GeometryInstance3D) -> String:
	var mesh: Mesh = null
	if g is CPUParticles3D: mesh = (g as CPUParticles3D).mesh
	elif g is GPUParticles3D: mesh = (g as GPUParticles3D).draw_pass_1
	elif g is MeshInstance3D: mesh = (g as MeshInstance3D).mesh
	var sz := (mesh.get_aabb().size.snapped(Vector3.ONE * 0.05)) if mesh else Vector3.ZERO
	return "%s|%s|%s" % [g.get_class(), soft(g), sz]

func _floor(L: Node, xz: Vector2) -> Vector3:
	var sp := (L as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(xz.x, 30, xz.y), Vector3(xz.x, -40, xz.y)); q.collision_mask = 0xFFFFF
	var h := sp.intersect_ray(q)
	return (h.position as Vector3) + Vector3(0, 0.1, 0) if not h.is_empty() else Vector3(xz.x, 2.0, xz.y)

## follow-me airs: where Vesk has to stand for each to be around him (INF = a static emitter / mesh)
func _zone(L: Node, g: Node) -> Vector3:
	var nm := String(g.name)
	var par := String(g.get_parent().name)
	if not par.ends_with("Air"): return Vector3.INF
	if nm == "Calm_veil": return _floor(L, Vector2(0, 28))
	if nm == "Haze_routes":
		for r in ["pier_gangway", "plaza_viaduct", "causeway"]:
			if L.islands.has(r):
				var c: Vector2 = (L.islands[r] as Rect2).get_center()
				return Vector3(c.x, float(L.heights.get(r, 0.0)) + 0.1, c.y)
	var at := {"junk": Vector2(0, 137), "plaza": Vector2(0, 28), "docks": Vector2(96, 30), "mast": Vector2(27, -55),
		"arena": Vector2(0, -160), "yard": Vector2(-20, -130), "terrace": Vector2(-83, 35), "gardens": Vector2(-60, -5)}
	for z in at:
		if nm.ends_with("_" + z):
			if z == "docks": return Vector3(96, 4.0, 30)   # dark479's canyon view (Pier D / Depot 7), camera 1 m over Vesk
			return _floor(L, at[z])
	return Vector3.INF

const DISTS := [0.15, 0.4, 0.8, 1.3, 2.0, 3.0]   # metres in front of the lens

## peak colour of a CPU emitter (its colour x the brightest-alpha point of its ramp)
static func _peak(g: GeometryInstance3D) -> Color:
	var c := Color(1, 1, 1, 0.7)
	if g is CPUParticles3D:
		var cp := g as CPUParticles3D
		c = cp.color
		if cp.color_ramp:
			var best := Color(1, 1, 1, 0)
			for o in 21:
				var x := cp.color_ramp.sample(o / 20.0)
				if x.a > best.a: best = x
			c = c * best
	elif g is GPUParticles3D and (g as GPUParticles3D).process_material is ParticleProcessMaterial:
		var pm := (g as GPUParticles3D).process_material as ParticleProcessMaterial
		c = pm.color
		if pm.color_ramp is GradientTexture1D and (pm.color_ramp as GradientTexture1D).gradient:
			var gr := (pm.color_ramp as GradientTexture1D).gradient
			var best := Color(1, 1, 1, 0)
			for o in 21:
				var x := gr.sample(o / 20.0)
				if x.a > best.a: best = x
			c = c * best
	return c

static func _scale_max(g: GeometryInstance3D) -> float:
	if g is CPUParticles3D: return (g as CPUParticles3D).scale_amount_max
	if g is GPUParticles3D and (g as GPUParticles3D).process_material is ParticleProcessMaterial: return ((g as GPUParticles3D).process_material as ParticleProcessMaterial).scale_max
	return 1.0

## a still copy of one of its sprites (same mesh, material, biggest size, peak colour), or of the mesh itself
func _clone(g: GeometryInstance3D) -> GeometryInstance3D:
	if g is CPUParticles3D or g is GPUParticles3D:
		var p := CPUParticles3D.new()
		p.mesh = (g as CPUParticles3D).mesh if g is CPUParticles3D else (g as GPUParticles3D).draw_pass_1
		p.material_override = _mat_of(g)
		p.amount = 1; p.lifetime = 600.0; p.explosiveness = 1.0; p.local_coords = true
		p.direction = Vector3.UP; p.spread = 0.0; p.initial_velocity_min = 0.0; p.initial_velocity_max = 0.0
		p.gravity = Vector3.ZERO; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINT
		var sc := _scale_max(g)
		p.scale_amount_min = sc; p.scale_amount_max = sc
		p.color = _peak(g)
		if g is CPUParticles3D: p.particle_flag_align_y = (g as CPUParticles3D).particle_flag_align_y
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return p
	var d := g.duplicate(0) as GeometryInstance3D
	for c in d.get_children(): c.free()
	return d

func _still(L: Node, i: int, k: String, g: GeometryInstance3D) -> String:
	var spot := _floor(L, Vector2(0, 28)) + Vector3(0, 1.6, 0)
	Game.player.global_position = spot - Vector3(0, 1.0, 0)
	_look(spot)
	await _frames(4)
	var c := _clone(g)
	c.name = "Haze480Clone"
	L.add_child(c)
	if c is CPUParticles3D: (c as CPUParticles3D).emitting = true
	var fwd := -cam.global_basis.z
	c.visible = false
	await _frames(3)
	var b: float = await _mean()
	var worst := 1e9; var wd := 0.0; var row := ""
	for d in DISTS:
		var pos: Vector3 = cam.global_position + fwd * d
		if c is CPUParticles3D:
			c.global_position = pos
			(c as CPUParticles3D).restart()
		else:   # a mesh: its box centre at that distance, keeping its rotation
			c.global_position = pos - (c.global_basis * g.get_aabb().get_center())
		c.visible = true
		await _frames(3)
		var a: float = await _mean()
		row += " %.2f:%.0f" % [d, a]
		if a < worst: worst = a; wd = d
		if shots != "" and a < 0.5 * b and b - a > 25.0 and d == wd:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%d_%s_%.2fm.png" % [shots, i, String(g.name), d])
	c.queue_free()
	var hit := worst < 0.5 * b and b - worst > 25.0
	return "still sprite at the lens: B %.0f%s %s" % [b, row, "HIT" if hit else "ok"]

const FAR := Vector3(0, 300, 700)        # out of every follow-me air's rectangle and every emitter's wake distance
const ARRIVE_PF := 240                    # physics frames sampled after Vesk arrives (dark479: the canyon went black
const EVERY := 8                          # 40-80 physics frames after the docks haze restarted, then came back)

func _pf(n: int) -> void:
	for i in n: await get_tree().physics_frame

## one arrival: Vesk away (emitters stop), then at `vesk` with the lens at `lens`; the darkest sample
func _arrive(g: GeometryInstance3D, vesk: Vector3, lens: Vector3, tgt: Vector3) -> Array:
	Game.player.global_position = FAR; Game.player.velocity = Vector3.ZERO
	cam.global_position = FAR + Vector3(0, 1, 0)
	await _pf(6)
	Game.player.global_position = vesk
	cam.global_position = lens; cam.look_at(tgt)
	var a := 1e9; var at := 0; var vis := false; var pf := 0; var b := 0.0
	if _a.has("--haze480-force-emit"):   # pieces that only show once the level is done (env477 calm): shown and started here
		await _pf(2)
		var n: Node = g
		while n != null and n is Node3D:
			(n as Node3D).visible = true; n = n.get_parent()
		if g.name == &"Calm_veil": (g as Node3D).global_position = vesk + Vector3(0, 1.6, 0)   # env477: follows Vesk once the level is done
		if (g is CPUParticles3D or g is GPUParticles3D) and not bool(g.get("emitting")):
			g.call("restart"); g.set("emitting", true)
	while pf < ARRIVE_PF:
		await _pf(EVERY); pf += EVERY
		var m: float = await _mean()
		vis = vis or g.is_visible_in_tree()
		if m < a: a = m; at = pf
		if m > b: b = m
	var was := g.visible
	g.visible = false
	await _pf(3)
	var hb: float = await _mean()
	g.visible = was
	return [a, maxf(b, hb), at, vis, hb]

func _test(L: Node, i: int, k: String, g: GeometryInstance3D) -> void:
	var z := _zone(L, g)
	var parts := g is CPUParticles3D or g is GPUParticles3D
	var vesk: Vector3
	var lens: Vector3
	if z != Vector3.INF: vesk = z; lens = z + Vector3(0, 1.0, 0)
	elif parts: lens = g.global_position + Vector3(0, 0.5, 0); vesk = lens - Vector3(0, 1.0, 0)
	else: lens = (g.global_transform * g.get_aabb()).get_center(); vesk = lens - Vector3(0, 1.0, 0)
	var up := 4.0 if _a.has("--haze480-up") else -1.5   # pass 2: look a little up (sky behind), so a blackout shows anywhere
	var tgt := lens + Vector3(14, up, -1)
	if g.name == &"Haze_docks": tgt = Vector3(110, 3, 29)   # dark479's dark1 view
	var r: Array = await _arrive(g, vesk, lens, tgt)
	if z != Vector3.INF and absf(g.global_position.y - lens.y) > 0.4:   # a follow-me air: also with the lens in its own layer
		var l2 := g.global_position
		var r3: Array = await _arrive(g, vesk, l2, l2 + Vector3(14, up, -1))
		if float(r3[0]) - float(r3[4]) < float(r[0]) - float(r[4]): r = r3; lens = l2; tgt = l2 + Vector3(14, up, -1)
	if parts and z == Vector3.INF:   # a static emitter: a second arrival with the lens where its particles were (up the plume)
		var ab: AABB = g.global_transform * (g.call("capture_aabb") as AABB)
		var c2 := ab.get_center()
		if ab.size.length() > 0.01 and c2.distance_to(lens) > 0.8 and c2.distance_to(lens) < 40.0:
			var r2: Array = await _arrive(g, c2 - Vector3(0, 1.0, 0), c2, c2 + Vector3(14, up, -1))
			if float(r2[0]) - float(r2[4]) < float(r[0]) - float(r[4]): r = r2; lens = c2; vesk = c2 - Vector3(0, 1.0, 0); tgt = c2 + Vector3(14, up, -1)
	var hit := bool(r[3]) and float(r[0]) < 0.5 * float(r[4]) and float(r[4]) - float(r[0]) > 25.0
	var st := await _still(L, i, k, g) if _a.has("--haze480-still") else ""
	print("[haze480p] test %d %s %s vis %s vesk %s lens %s darkest %.1f (pf %d) brightest %.1f hidden %.1f %s %s" % [i, k, g.get_path(), r[3], vesk.snapped(Vector3.ONE * 0.1), lens.snapped(Vector3.ONE * 0.1), r[0], r[2], r[1], r[4], "HIT" if hit else "ok", st])
	if hit and shots != "":
		var pre := "%s_%d_%s" % [shots, i, String(g.name)]
		Game.player.global_position = FAR; cam.global_position = FAR; await _pf(6)
		Game.player.global_position = vesk; cam.global_position = lens; cam.look_at(tgt)
		await _pf(int(r[2]))
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(pre + "_A.png")
		var was2 := g.visible; g.visible = false; await _pf(3)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(pre + "_B.png")
		g.visible = was2

func _look(p: Vector3) -> void:
	var t := Vector3(60, p.y - 1.0, 20)   # roughly across the level, a little down
	if Vector2(t.x - p.x, t.z - p.z).length() < 8.0: t = p + Vector3(10, -1, 0)
	cam.global_position = p
	cam.look_at(t)

func _fx_tests() -> void:
	var p := _floor(Game.level, Vector2(0, 28)) + Vector3(0, 1.2, 0)   # Dock Plaza, eye height
	for name in ["dust", "puff", "wisp", "smoke_trail", "kick216"]:
		Game.player.global_position = p - Vector3(0, 1, 0)
		_look(p); await _frames(10)
		var b: float = await _mean()
		var a := 1e9
		for s in 3:
			match name:
				"dust": FX.dust(p - Vector3(0, 0.4, 0), 10, 1.4)
				"puff": FX.puff(p)
				"wisp": FX.wisp(p)
				"smoke_trail": FX.smoke_trail(p)
				"kick216": FX.dust(p - Vector3(0, 0.4, 0), 14, 2.0)   # kick216 tints FX.dust (same material path)
			for f in 4:
				await get_tree().process_frame
				a = minf(a, await _mean())
			await _frames(10)
		var hit := a < 0.5 * b and b - a > 25.0
		print("[haze480p] test fx %s at lens %s A %.1f B %.1f %s" % [name, p, a, b, "HIT" if hit else "ok"])
