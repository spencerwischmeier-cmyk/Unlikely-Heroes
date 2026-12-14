extends RefCounted
## env361 wall styles: composes env361_kit.gd pieces onto a blank face. `dress(B, W, style, seed)`; every style keeps a
## margin from the edges and from the floor line, spaces its windows on a grid and uses few pieces per metre (crisp, not
## cluttered). Styles: tenement (windows, shutters, flower boxes, awning, air-con, laundry), shop (windows + awnings),
## rust (tin patches, pipes, cables, lamps: the Junkyard), ivy (vines, lamps, small windows), works (pipe bundle, vents,
## ladder, lamps), trim (a band and lamps only).
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const Y := preload("res://scripts/level/yard/yard_kit.gd")

static func dress(B, W, style: String, seed_ := 0, tint := Color(0.93, 0.9, 0.82)) -> void:
	W.rng.seed = seed_ * 7919 + 13
	match style:
		"tenement": _tenement(B, W, tint, true)
		"shop": _tenement(B, W, tint, false)
		"rust": _rust(B, W)
		"ivy": _ivy(B, W, tint)
		"works": _works(B, W)
		"trim": _trim(B, W)

static func _awn_col(r: RandomNumberGenerator) -> Color:
	return [Color(0.85, 0.3, 0.28), Color(0.2, 0.55, 0.58), Color(0.95, 0.7, 0.22), Color(0.6, 0.35, 0.6)][r.randi() % 4]

static func _tenement(B, W, tint: Color, upper: bool) -> void:
	var r: RandomNumberGenerator = W.rng
	var cols := maxi(int((W.w - 1.8) / 3.0), 1)
	var pitch: float = (W.w - 1.8) / cols
	var rows := maxi(floori((W.h - 1.2) / 2.5), 1)
	var rpitch: float = minf((W.h - 1.6) / rows, 3.2)
	var a0: float = -W.w * 0.5 + 0.9 + pitch * 0.5
	var first_row := 1.9
	var pipe_col := r.randi() % maxi(cols, 1)
	for ci in cols:
		var a: float = a0 + ci * pitch
		for ri in rows:
			var b: float = first_row + ri * rpitch
			if b + 0.9 > W.h - 0.4: continue
			if not upper and ri > 0: continue
			var lit := r.randf() < 0.28
			var awn := Color(0, 0, 0, 0)
			if ri == 0 and r.randf() < 0.5: awn = _awn_col(r)
			Kit.window(B, W, a + r.randf_range(-0.12, 0.12), b, 1.0, 1.35, lit, r.randf() < 0.45, r.randf() < 0.4 and awn.a == 0.0, awn, tint)
			if ri > 0 and r.randf() < 0.18: Kit.vent_box(B, W, a + pitch * 0.5, b - 0.2, 0.7)
	# one drain pipe on a column seam, one cable swag along the top, a lamp low and to the side, a laundry line on a wall that is wide enough
	Kit.pipe_v(B, W, a0 + (pipe_col + 0.5) * pitch, 0.0, W.h - 0.5)
	if W.w > 7.0:
		Kit.cable(B, W, -W.w * 0.5 + 0.6, W.h - 0.7, W.w * 0.5 - 0.6, W.h - 0.9, 0.4, 8)
	Kit.lamp(B, W, a0 + 0.5 * pitch + (pitch if cols > 1 else 0.0) * 0.0, 2.4)
	if W.w > 9.0 and W.h > 6.0 and r.randf() < 0.8:
		var ra := r.randi() % maxi(cols - 1, 1)
		Kit.laundry(B, W, a0 + ra * pitch + 0.5, a0 + (ra + 1) * pitch - 0.5 + (0.0), first_row + rpitch + 1.2, r.randi())
	Kit.band(B, W, "ten", tint.darkened(0.22), W.h - 0.2, 0.16, 0.0, -1.0, 0.07)

static func _rust(B, W) -> void:
	var r: RandomNumberGenerator = W.rng
	var n := maxi(int(W.w / 3.5), 1)
	var tins := [Color(0.62, 0.34, 0.2), Color(0.42, 0.5, 0.5), Color(0.7, 0.55, 0.3), Color(0.5, 0.3, 0.26)]
	for i in n:
		var a: float = -W.w * 0.5 + 1.2 + (W.w - 2.4) * (float(i) + r.randf()) / n
		var b: float = r.randf_range(1.6, maxf(W.h - 2.4, 1.8))
		Kit.tin(B, W, a, b, r.randf_range(1.6, 2.6), r.randf_range(1.0, 1.8), tins[r.randi() % tins.size()], r.randf_range(-0.05, 0.05))
	Kit.pipe_v(B, W, -W.w * 0.5 + 0.9 + r.randf() * (W.w - 1.8), 0.0, W.h - 0.6)
	if W.w > 8.0: Kit.pipe_h(B, W, minf(W.h - 1.2, 3.4), -W.w * 0.5 + 1.0, W.w * 0.5 - 1.0, 0.07)
	Kit.cable(B, W, -W.w * 0.5 + 0.7, W.h - 0.8, W.w * 0.5 - 0.7, W.h - 1.0, 0.35, 8)
	Kit.lamp(B, W, -W.w * 0.5 + 1.3 + r.randf() * (W.w - 2.6), 3.0)
	Kit.vent_box(B, W, -W.w * 0.5 + 1.8 + r.randf() * (W.w - 3.6), minf(W.h - 1.6, 4.2), 0.8)

static func _ivy(B, W, tint: Color) -> void:
	var r: RandomNumberGenerator = W.rng
	var n := maxi(int(W.w / 4.0), 1)
	for i in n:
		var a: float = -W.w * 0.5 + 1.4 + (W.w - 2.8) * (float(i) + 0.5) / n
		Kit.ivy(B, W, a, 0.2, minf(W.h - 0.8, 2.8 + r.randf() * (W.h - 3.0)), 0.55, r.randi())
	for i in maxi(int(W.w / 5.0), 1):
		Kit.window(B, W, -W.w * 0.5 + 2.5 + (W.w - 5.0) * (float(i) + r.randf()) / maxi(int(W.w / 5.0), 1), minf(W.h * 0.55, 3.8), 0.9, 1.25, r.randf() < 0.3, true, true, Color(0, 0, 0, 0), tint)
	Kit.lamp(B, W, -W.w * 0.5 + 1.0, 2.6)

static func _works(B, W) -> void:
	var r: RandomNumberGenerator = W.rng
	var pm := [Kit.paint("pipe_cream", Color(0.8, 0.78, 0.68), 0.5, 0.3), Kit.paint("pipe_blue", Color(0.32, 0.5, 0.62), 0.5, 0.3), Kit.paint("pipe_yel", Color(0.9, 0.7, 0.2), 0.5, 0.3)]
	var span: float = W.w - 2.0
	for k in 2:
		Kit.pipe_h(B, W, 1.7 + k * 0.3, -W.w * 0.5 + 1.0, W.w * 0.5 - 1.0, 0.055, pm[(k + int(W.rng.seed)) % 3])
	var n := maxi(int(W.w / 7.0), 1)
	for i in n:
		var a: float = -W.w * 0.5 + 1.0 + span * (float(i) + 0.3 + r.randf() * 0.4) / n
		var m: Material = pm[r.randi() % 3]
		Kit.pipe_v(B, W, a, 1.7, W.h - 0.9, 0.055, m)
		Kit.vent_box(B, W, a + 1.6, minf(W.h * 0.5, 5.0), 0.95, r.randf() < 0.6)
	var ld: float = -W.w * 0.5 + 1.0 + span * (0.15 + r.randf() * 0.7)
	if W.h > 6.0: Kit.ladder(B, W, ld, 0.4, W.h - 1.0)
	Kit.cable(B, W, -W.w * 0.5 + 0.8, W.h - 0.9, W.w * 0.5 - 0.8, W.h - 0.9, 0.25, 8)
	Kit.lamp(B, W, -W.w * 0.5 + 1.2, 3.2, Color(1.0, 0.75, 0.4))
	Kit.lamp(B, W, W.w * 0.5 - 1.2, 3.2, Color(1.0, 0.75, 0.4))

static func _trim(B, W) -> void:
	var r: RandomNumberGenerator = W.rng
	Kit.band(B, W, "trim", Color(0.6, 0.55, 0.5), W.h - 0.6, 0.3, 0.0, -1.0, 0.1)
	Kit.lamp(B, W, -W.w * 0.5 + 1.2, 2.6)
	Kit.lamp(B, W, W.w * 0.5 - 1.2, 2.6)
	Kit.pipe_v(B, W, -W.w * 0.5 + 0.7 + r.randf() * (W.w - 1.4), 0.0, W.h - 1.0)

## rows: [x, floor y, z, normal x, normal z, width, height, style, seed, (tint), (offset out)] with (x, y, z) = the face's bottom-centre.
## Returns the world points where vents should steam (at most `max_steam`).
static func build(B, rows: Array, max_steam := 3) -> Array:
	var steam: Array = []
	for r in rows:
		var off: float = float(r[10]) if r.size() > 10 else 0.0   # the visible face stands a little proud of the collision plane
		var W = Kit.Wall.new(Vector3(r[0], r[1], r[2]) + Vector3(r[3], 0, r[4]) * off, Vector3(r[3], 0, r[4]), r[5], r[6], int(r[8]))
		dress(B, W, r[7], int(r[8]), r[9] if r.size() > 9 else Color(0.93, 0.9, 0.82))
		steam.append_array(W.steam)
	steam.resize(mini(steam.size(), max_steam))
	return steam

## the steam wisps for those points (small, soft, no shadows)
static func steam_at(host: Node3D, pts: Array) -> void:
	# own pale emitter: additive and unshaded so a puff can only ever brighten the wall, never smudge it
	var g := GradientTexture2D.new(); g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1, 0.5)
	var gr := Gradient.new(); gr.set_color(0, Color(1, 1, 1, 1)); gr.set_color(1, Color(0, 0, 0, 1)); g.gradient = gr
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true
	m.albedo_texture = g; m.no_depth_test = false
	var q := QuadMesh.new(); q.size = Vector2(0.7, 0.7)
	var ramp := Gradient.new(); ramp.set_color(0, Color(0.34, 0.36, 0.38)); ramp.set_color(1, Color(0, 0, 0))
	var sc := Curve.new(); sc.add_point(Vector2(0, 0.5)); sc.add_point(Vector2(1, 2.2))
	for p in pts:
		var s := CPUParticles3D.new()
		s.name = "E361_steam"; s.mesh = q; s.material_override = m
		s.amount = 8; s.lifetime = 3.2; s.direction = Vector3.UP; s.spread = 12
		s.initial_velocity_min = 0.3; s.initial_velocity_max = 0.7
		s.gravity = Vector3(0.35, 0.5, 0.0)
		s.color_ramp = ramp; s.scale_amount_curve = sc
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.visibility_range_end = 70.0
		host.add_child(s); s.position = p

# ------------------------------------------------------------------ round 2: deck-edge faces
## The outward faces of an island's deck slab (about 1.2 m deep, found by rays: they sit exactly on the island rectangle) take
## dressing that hangs under the lip, clear of the play surface. `edges()` walks each island side in 0.8 m cells and only keeps
## the stretches where nothing is attached to the face (no bridge, post or neighbouring deck within 1.6 m out), trimmed 0.9 m
## from the corners, so nothing can clip a connection. `names` are keys of L.islands (final coordinates).
const FACE_H := 1.1
const EDGE_DROP := 1.15     # the face's bottom is this far under the deck top

static func _cell_free(sp: PhysicsDirectSpaceState3D, p: Vector3, n: Vector3, y: float) -> bool:
	for dy in [-0.9, -0.5, -0.1]:
		var o := Vector3(p.x, y + dy, p.z) + n * 0.12
		var q := PhysicsRayQueryParameters3D.create(o, o + n * 1.6); q.collision_mask = 0xFFFFF
		if not sp.intersect_ray(q).is_empty(): return false
	return true

static func edge_faces(L, names: Array, min_len := 2.4) -> Array:
	var out: Array = []
	var sp: PhysicsDirectSpaceState3D = (L as Node).get_world_3d().direct_space_state
	for nm in names:
		if not L.islands.has(nm): continue
		var rc: Rect2 = L.islands[nm]
		var y: float = float(L.heights.get(nm, 0.0))
		# side: [start point, direction along, normal, length]
		var sides := [
			[Vector2(rc.position.x, rc.position.y), Vector2(0, 1), Vector2(-1, 0), rc.size.y],
			[Vector2(rc.end.x, rc.position.y), Vector2(0, 1), Vector2(1, 0), rc.size.y],
			[Vector2(rc.position.x, rc.position.y), Vector2(1, 0), Vector2(0, -1), rc.size.x],
			[Vector2(rc.position.x, rc.end.y), Vector2(1, 0), Vector2(0, 1), rc.size.x]]
		for s in sides:
			var st: Vector2 = s[0]; var dr: Vector2 = s[1]; var nr: Vector2 = s[2]; var ln: float = s[3]
			var n3 := Vector3(nr.x, 0, nr.y)
			var ts: Array = []
			var t := 0.9
			while t <= ln - 0.9 + 0.001:
				var c0 := st + dr * t
				ts.append([t, _cell_free(sp, Vector3(c0.x, 0, c0.y), n3, y)])
				t += 0.8
			var i := 0
			while i < ts.size():
				if not ts[i][1]: i += 1; continue
				var j := i
				while j + 1 < ts.size() and ts[j + 1][1]: j += 1
				var t0: float = ts[i][0] - 0.2; var t1: float = ts[j][0] + 0.2
				if t1 - t0 >= min_len:
					var m := st + dr * ((t0 + t1) * 0.5)
					out.append([Vector3(m.x, y - EDGE_DROP, m.y), n3, t1 - t0, nm])
				i = j + 1
	return out

static func edges(L, B, names: Array, style: String, seed_ := 1, min_len := 2.4) -> void:
	var i := 0
	for f in edge_faces(L, names, min_len):
		i += 1
		var W = Kit.Wall.new(f[0], f[1], f[2], FACE_H, seed_ + i * 13)
		match style:
			"garden": _e_garden(B, W)
			"mast": _e_mast(B, W)
			"junk": _e_junk(B, W)
			"yard": _e_yard(B, W)

static func _e_garden(B, W) -> void:
	var r: RandomNumberGenerator = W.rng
	var n := maxi(int(W.w / 2.1), 1)
	for k in n:
		var a: float = -W.w * 0.5 + W.w * (k + 0.5) / n
		if k % 2 == 0: Kit.planter(B, W, a, 0.5, minf(1.5, W.w / n - 0.4), r.randi())
		else:
			Kit.vine_drip(B, W, a - 0.35, -0.8, FACE_H - 0.05, r.randi())
			Kit.vine_drip(B, W, a + 0.3, -0.5, FACE_H - 0.05, r.randi())

static func _e_mast(B, W) -> void:
	var r: RandomNumberGenerator = W.rng
	Kit.cable_tray(B, W, 0.62, -W.w * 0.5 + 0.4, W.w * 0.5 - 0.4)
	Kit.conduit(B, W, 0.2, -W.w * 0.5 + 0.4, W.w * 0.5 - 0.4)
	var x: float = -W.w * 0.5 + 1.2 + r.randf() * 0.8
	while x < W.w * 0.5 - 0.8:
		Kit.insulator(B, W, x, 0.94, 3)
		x += 2.6 + r.randf() * 1.2

static func _e_junk(B, W) -> void:
	var r: RandomNumberGenerator = W.rng
	var tcols := [Color(0.34, 0.45, 0.5), Color(0.55, 0.42, 0.26), Color(0.42, 0.5, 0.36), Color(0.5, 0.3, 0.26)]
	var x: float = -W.w * 0.5 + 0.3
	while x < W.w * 0.5 - 1.2:
		var seg := minf(r.randf_range(2.2, 3.6), W.w * 0.5 - 0.3 - x)
		if seg < 1.6: break
		match r.randi() % 3:
			0, 1: Kit.tarp(B, W, x + seg * 0.5, 0.0, FACE_H - 0.05, seg - 0.1, tcols[r.randi() % tcols.size()], r.randi())
			2: Kit.conduit(B, W, 0.45, x + 0.1, x + seg - 0.1)
		x += seg + 0.35

static func _e_yard(B, W) -> void:
	var r: RandomNumberGenerator = W.rng
	Kit.conduit(B, W, 0.2, -W.w * 0.5 + 0.4, W.w * 0.5 - 0.4)
	var x: float = -W.w * 0.5 + 1.4 + r.randf() * 1.2
	while x < W.w * 0.5 - 1.0:
		Kit.floodlight(B, W, x, 0.62)
		x += 4.8 + r.randf() * 2.0
