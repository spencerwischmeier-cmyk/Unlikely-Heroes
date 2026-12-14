extends Node
## hitsurf381 probe (`--hitsurf381-probe=<file>`, with --no-title --no-bots --no-cutscenes --no-capture --no-audio-guard):
## what a shot does to each thing you can SEE. Phase A shoots a ray from up to five sides at every visible level mesh
## (like impactfx336's probe) and, per sample, writes the look of the mesh (texture / shader key, albedo, metal, rough,
## alpha, glow), its primitive shape, its names, the class impactfx336 knows, the surface weapon_feel.impact() picks now
## and hitsurf381's answer, and checks a scorch mark: hangs over an edge, sits on a curve (corner normals / depths), on a
## glowing piece, on a sign board. Phase B fires each weapon for real (combat.try_fire) at every Nth sample from 6 m out
## and swings the wrench at walls; hitsurf381.wrap logs what each impact really spawned (particles, sounds, the mark).
const S := preload("res://scripts/level/step204/step204.gd")
const I := preload("res://scripts/level/impactfx336/impactfx336.gd")
const H := preload("res://scripts/level/hitsurf381/hitsurf381.gd")
var out := "user://hitsurf381_probe"
var rows: PackedStringArray = []
var samples: Array = []
var every := 25
var only_a := false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hitsurf381-probe="): out = a.substr(19)
		if a.begins_with("--hitsurf381-every="): every = int(a.substr(19))
		if a == "--hitsurf381-a": only_a = true
	_run.call_deferred()

func _fr() -> bool:
	return await preload("res://scripts/level/flake265/flake265.gd").frame(self, true)

func _run() -> void:
	var gt := 0.0
	while gt < 45.0:      # the level builds until ~10 s and clean106 / the indexes after that: game time, not frames
		if not await _fr(): return
		gt += get_process_delta_time()
	S.styles()
	if not I.ON: I.index_slices(self)       # (impactfx336's own node builds it at 12 s when it is on)
	while not I.ready: await get_tree().process_frame
	if H.ON and not H.ready:
		H.index_slices(self)
	while H.ON and not H.ready: await get_tree().process_frame
	Game.player.set_physics_process(false)
	Game.player.global_position = Vector3(0, -500, 0)
	print("[hitsurf381] probe start (hitsurf381 %s)" % ("on" if H.ON else "off"))
	var space := (Game.level as Node3D).get_world_3d().direct_space_state
	var meshes: Array = []
	_collect(get_tree().current_scene, meshes)
	var feel: Node = Game.combat.feel
	var t0 := Time.get_ticks_msec()
	for gi in meshes:
		var mi := gi as MeshInstance3D
		var bb: AABB = mi.global_transform * mi.get_aabb()
		if bb.size.length() < 0.3 or bb.size.length() > 400.0: continue
		var m: Material = S._mat(mi)
		var look := S._key(m) if m else "nomat"
		var c := bb.get_center()
		var got := 0
		for d in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3.DOWN]:
			var r: float = bb.size.length() * 0.5 + 2.0
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(c - d * r, c + d * 0.5))
			if h.is_empty() or not bb.grow(0.08).has_point(h.position): continue
			var p: Vector3 = h.position; var n: Vector3 = h.normal
			var now := I.resolve(h.collider, p)
			if now == "": now = feel._surface(h.collider)
			var mine: String = H.surf(h.collider, p, now, n) if H.ON else now
			var mk_now := I.markable(h.collider, now)
			var fit_now := I.fit(space, p, n, 0.32) if mk_now else 0.0
			var curve := H.curve_err(space, p, n, 0.32)
			var fl: int = H.flags_at(p, n) if H.ready else 0
			var row := [look, _names(mi), _mname(mi), _prim(mi), _alb(m), _num(m, "metallic"), _num(m, "roughness"), _alpha(m), _glow(m),
				I.of_mesh(mi), now, mine, "%.2f" % fit_now, "%.3f/%.2f" % [curve.x, curve.y], str(fl),
				(h.collider as Object).get_class(), str(p.snapped(Vector3(0.1, 0.1, 0.1))), str(n.snapped(Vector3(0.01, 0.01, 0.01))),
				"%.1f" % bb.size.length(), str(_inside(space, p, n)), str(d.dot(n) > 0.05), H.class_at(p, n) if H.ready else "", H.class_of(mi)]
			if not H.ON: row.insert(21, "%.2f" % fit_now)
			if H.ON:
				var mk := H.mark(h.collider, p, n, mine, fit_now if I.markable(h.collider, mine) else 0.0, space)
				row.insert(21, "%.2f" % mk)
			rows.append("\t".join(row.map(func(x): return str(x))))
			samples.append([p, n, h.collider, mine])
			got += 1
			if got >= 2: break
	# cost: hitsurf381's own work per world hit (surf + mark), and impactfx336's resolve + fit for scale
	if H.ON:
		var tu := Time.get_ticks_usec()
		for sm in samples: H.mark(sm[2], sm[0], sm[1], H.surf(sm[2], sm[0], "metal", sm[1]), 0.32, space)
		var us := float(Time.get_ticks_usec() - tu) / maxf(1, samples.size())
		tu = Time.get_ticks_usec()
		for sm in samples: I.fit(space, sm[0], sm[1], 0.32 if I.resolve(sm[2], sm[0]) != "x" else 0.3)
		print("[hitsurf381] cost per world hit: hitsurf381 %.1f us, impactfx336 resolve+fit %.1f us" % [us, float(Time.get_ticks_usec() - tu) / maxf(1, samples.size())])
		H._marks.clear()
	_save("_a.tsv")
	print("[hitsurf381] phase A: %d meshes, %d samples, %d ms" % [meshes.size(), samples.size(), Time.get_ticks_msec() - t0])
	if only_a: get_tree().quit(); return
	await _phase_b(space)
	get_tree().quit()

# ---------------------------------------------------------------- phase B: real shots
func _phase_b(space: PhysicsDirectSpaceState3D) -> void:
	var c: Node = Game.combat
	var p: Node3D = Game.player
	for id in c.ORDER: Game.data.unlocked[id] = true
	c._load_weapons()
	c.invuln = 999.0
	H.log_rows.clear()
	H.LOG = true
	var shots := 0
	var t0 := Time.get_ticks_msec()
	for k in range(0, samples.size(), every):
		var sm: Array = samples[k]
		var at: Vector3 = sm[0]; var nn: Vector3 = sm[1]
		if nn.y < -0.5: continue
		var stand := at + nn * 6.0
		# a clear line from 6 m out: else skip (the shot would hit what is in front)
		var q := PhysicsRayQueryParameters3D.create(stand, at - nn * 0.05, 1 | 4, [p.get_rid()])
		var hh := space.intersect_ray(q)
		if hh.is_empty() or (hh.position as Vector3).distance_to(at) > 0.3: continue
		for id in c.ORDER:
			c.equip(id); c.heat = 0.0; c.overheated = false; c.cool = 0.0
			if c.uses_ammo(id): c.wdata[id].ammo = c.max_ammo(id)
			p.global_position = stand - Vector3(0, 1.35, 0)
			H.cur_tag = "%d\t%s" % [k, id]
			var dir := (at - stand).normalized()
			for f in 2:
				c.try_fire(1.0 / 60.0, f == 0, stand, at, dir)
				if not await _fr(): return
			for f in 70:
				if not await _fr(): return
				if c.bolts.is_empty(): break
			shots += 1
		if k % (every * 40) == 0: print("[hitsurf381] phase B at sample %d of %d, %d volleys" % [k, samples.size(), shots])
		# the wrench at walls
		if absf(nn.y) < 0.3:
			H.cur_tag = "%d\twrench" % k
			var wat: Vector3 = at + nn * 0.9 - Vector3(0, 1.0, 0)
			p.global_position = wat
			H.wrap_call(func(): c.melee(wat, -nn, 1), at, nn, null, "wrench", "wrench")
			if not await _fr(): return
	H.LOG = false
	var f := FileAccess.open(out + "_b.tsv", FileAccess.WRITE)
	f.store_string("\n".join(H.log_rows) + "\n#stats\t" + str(H.stats) + "\n"); f.close()
	print("[hitsurf381] phase B: %d volleys, %d impacts, %d ms" % [shots, H.log_rows.size(), Time.get_ticks_msec() - t0])

func _save(suf: String) -> void:
	var f := FileAccess.open(out + suf, FileAccess.WRITE)
	f.store_string("\n".join(rows) + "\n"); f.close()

func _collect(n: Node, acc: Array) -> void:
	if n == Game.player or n.is_in_group("targets"): return
	if n is MeshInstance3D and (n as MeshInstance3D).visible and (n as MeshInstance3D).mesh \
			and (n as MeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: acc.append(n)
	for c in n.get_children(): _collect(c, acc)

func _names(n: Node) -> String:
	var s := []
	var p := n
	for i in 4:
		if p == null or p == Game.level or p == get_tree().current_scene: break
		var nm := String(p.name)
		if not nm.begins_with("@"): s.append(nm)
		p = p.get_parent()
	return "/".join(s) if s.size() else "-"

func _mname(mi: MeshInstance3D) -> String:
	var r := String(mi.mesh.resource_name)
	if r == "" and mi.mesh.resource_path != "": r = mi.mesh.resource_path.get_file()
	if r == "": r = String(mi.name) if not String(mi.name).begins_with("@") else "?"
	return r

func _prim(mi: MeshInstance3D) -> String:
	return mi.mesh.get_class().replace("Mesh", "")

func _alb(m: Material) -> String:
	var lk := H.look_of(m)
	if not lk.is_empty(): return (lk[0] as Color).to_html(false)
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		var us := []
		for u in (m as ShaderMaterial).shader.get_shader_uniform_list(): us.append(u.name)
		return "U:" + ",".join(us.slice(0, 6))
	return "-"

func _num(m: Material, k: String) -> String:
	var lk := H.look_of(m)
	if not lk.is_empty(): return "%.2f" % float(lk[1] if k == "metallic" else lk[2])
	if m is ShaderMaterial:
		var v = (m as ShaderMaterial).get_shader_parameter(k)
		if v != null and (v is float or v is int): return "%.2f" % float(v)
	return "-"

func _alpha(m: Material) -> String:
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		return "%.2f" % (b.albedo_color.a if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else 1.0)
	return "-"

func _glow(m: Material) -> String:
	return "%.2f" % H.glow_of(m)

## is the spot just off the surface (where an effect spawns) inside some other body?
func _inside(space: PhysicsDirectSpaceState3D, p: Vector3, n: Vector3) -> int:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = p + n * 0.1; q.collision_mask = 1
	return space.intersect_point(q, 1).size()
