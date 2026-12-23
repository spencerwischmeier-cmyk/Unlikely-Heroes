extends RefCounted
## look52, Container Row (see look52_kit.gd). Visual only: no colliders, nothing in the lanes.
##   - container dressing: faded invented logos, colour bands, rust streaks, open doors with cargo, lock bars
##   - the gantry: knee braces, ladders, hazard feet, a festoon of bulbs under each girder and across the back
##   - glossy puddles, a dashed fight ring and exit chevrons on the floor, roof work lamps, two cool/warm lights

const G633 := preload("res://scripts/level/g633/g633.gd")
const G812 := preload("res://scripts/level/g812/g812.gd")
const Kit := preload("res://scripts/level/yard/look52_kit.gd")
const AL := preload("res://scripts/level/yard/arena_look.gd")
const K := preload("res://scripts/level/yard/yard_kit.gd")

const BANDS := [Color(0.93, 0.9, 0.82), Color(0.9, 0.62, 0.15), Color(0.17, 0.22, 0.34), Color(0.78, 0.3, 0.2), Color(0.25, 0.5, 0.5)]
const CARGO := [Color(0.52, 0.36, 0.2), Color(0.62, 0.52, 0.36), Color(0.28, 0.4, 0.5), Color(0.7, 0.28, 0.2), Color(0.45, 0.46, 0.4)]

static var BAND594 := not OS.get_cmdline_user_args().has("--no-band594")

static func build(L: Node3D, host: Node3D) -> int:
	var R: Rect2 = L.islands.yard_row
	var off := Vector3(R.position.x + 58.0, 0, R.position.y + 100.0)
	var boxes := Kit.find_containers(L, R.grow(1.5))
	print("[look52] row containers found: %d (offset %s)" % [boxes.size(), off])
	var D := Kit.Batch.new()      # alpha decals
	var S := Kit.Batch.new()      # solid bits
	G812.clear()
	for i in boxes.size(): _container(boxes, i, D, S)
	_gantry(off, boxes, S)
	_floor(L, off, boxes, D)
	_lamps(off, boxes, S)
	preload("res://scripts/level/row555/row555.gd").dress(S, AL.steel_mat)
	var n := D.flush(host, false, 90.0) + S.flush(host, false, 100.0)
	for l in [[Vector3(-44, 8.6, -88), Color(1, 0.86, 0.66), 1.6, 14.0], [Vector3(-37, 7.5, -68.5), Color(0.72, 0.92, 1.0), 1.3, 12.0]]:
		var o := OmniLight3D.new(); o.light_color = l[1]; o.light_energy = l[2]; o.omni_range = l[3]; o.omni_attenuation = 1.3
		o.shadow_enabled = false; o.light_specular = 0.4; o.position = l[0] + off
		o.distance_fade_enabled = true; o.distance_fade_begin = 50.0; o.distance_fade_length = 12.0
		host.add_child(o)
	return n

# ------------------------------------------------------------------ containers
static func _container(boxes: Array, idx: int, D, S) -> void:
	var b: Dictionary = boxes[idx]
	var c: Vector3 = b.c; var sz: Vector3 = b.s; var tint: Color = b.tint
	var rng := RandomNumberGenerator.new(); rng.seed = int(absf(c.x) * 131.0 + absf(c.z) * 977.0 + c.y * 31.0)
	var long_x := sz.x > sz.z
	var ldir := Vector3.RIGHT if long_x else Vector3.BACK
	var sdir := Vector3.BACK if long_x else Vector3.RIGHT
	var H := sz.y
	var lum := tint.get_luminance()
	# which faces show
	var ends := []; var sides := []
	for sg in [-1.0, 1.0]:
		if not Kit.inside_any(_others(boxes, idx), c + ldir * sg * 2.95): ends.append(sg)
		if not Kit.inside_any(_others(boxes, idx), c + sdir * sg * 1.65): sides.append(sg)
	var open_sg := 0.0
	if not ends.is_empty() and rng.randf() < 0.42: open_sg = ends[rng.randi() % ends.size()]
	var logo_col := Color(0.1, 0.12, 0.18, 0.6) if lum > 0.42 else Color(0.93, 0.9, 0.8, 0.55)
	for sg in sides:
		var n: Vector3 = sdir * sg
		var fc := c + n * 1.215
		# colour band
		var band: Color = BANDS[rng.randi() % BANDS.size()]
		band.a = 0.62
		var shift := -open_sg * 0.7
		var bk := "band|%s" % band.to_html()
		var bw := 4.6 - absf(open_sg) * 0.6
		var bp := fc + ldir * _keep(shift, bw) + Vector3(0, H * 0.5 - 0.55, 0)
		if G812.bands(): G812.band(c, n, band, bp, bw, 0.26)
		else: D.add(bk, Kit.uquad(), Kit.decal_mat(bk, null, band), Kit.face_tf(bp, n, bw, 0.26))
		# faded logo
		var kind := rng.randi() % 5
		var u := rng.randf_range(-1.1, 1.1) + shift
		var lw := rng.randf_range(1.6, 2.2)
		var lkey := "logo%d|%s" % [kind, logo_col.to_html()]
		D.add(lkey, Kit.uquad(), Kit.decal_mat(lkey, Kit.logo_tex(kind), logo_col), Kit.face_tf(fc + ldir * _keep(u, lw) + Vector3(0, 0.1, 0), n, lw, lw * 0.5, rng.randf_range(-0.012, 0.012)))
		# rust streaks from the top edge and corrosion up from the foot
		for k in rng.randi_range(1, 3):
			var v := rng.randi() % 3
			var w := rng.randf_range(0.5, 1.3); var h := rng.randf_range(0.9, 1.7)
			var su := rng.randf_range(-2.1, 2.1) + shift * 0.5
			D.add("streak%d" % v, Kit.uquad(), Kit.decal_mat("streak%d" % v, Kit.streak_tex(v), Color.WHITE), Kit.face_tf(c + n * 1.218 + ldir * _keep(su, w) + Vector3(0, H * 0.5 - h * 0.5, 0), n, w, h))
		var fw := rng.randf_range(1.6, 2.6)
		D.add("streak1", Kit.uquad(), Kit.decal_mat("streak1", Kit.streak_tex(1), Color.WHITE), Kit.face_tf(c + n * 1.219 + ldir * _keep(rng.randf_range(-1.6, 1.6), fw) + Vector3(0, -H * 0.5 + 0.3, 0), n, fw, 0.6, PI))
	# end faces
	for sg in ends:
		var n: Vector3 = ldir * sg
		var fc := c + n * 2.515
		if sg == open_sg:
			D.add("inside", Kit.uquad(), Kit.flat_mat("inside", Color(0.025, 0.025, 0.03), 1.0, 0.0), Kit.face_tf(fc + n * 0.012 + Vector3(0, -0.05, 0), n, 2.05, H - 0.2))
			# cargo in the opening, kept shallow (0.2 m proud of the face)
			var cols := rng.randi_range(2, 3)
			for cx in cols:
				var cw := 2.0 / cols
				var rows := rng.randi_range(1, 2)
				for ry in rows:
					var h := rng.randf_range(0.65, 0.95)
					var col: Color = CARGO[rng.randi() % CARGO.size()]
					var p := fc + sdir * (-0.95 + cw * (cx + 0.5) + rng.randf_range(-0.05, 0.05)) + n * 0.11 + Vector3(0, -H * 0.5 + 0.1 + ry * 0.9 + h * 0.5, 0)
					if ry == 1 and cx == 0 and cols == 2: continue
					S.add("cargo|%s" % col.to_html(), Kit.ubox(), Kit.flat_mat("cargo|%s" % col.to_html(), col, 0.85), Kit.tf(p, (sdir.abs() * (cw - 0.1) + ldir.abs() * 0.24 + Vector3(0, h, 0)), 0.0))
			# door leaves swung flat against the side walls
			var dc := tint.darkened(0.25)
			for ss in [-1.0, 1.0]:
				var p: Vector3 = c + ldir * sg * (2.5 - 0.6) + sdir * ss * 1.255
				S.add("leaf|%s" % dc.to_html(), Kit.ubox(), Kit.flat_mat("leaf|%s" % dc.to_html(), dc, 0.55, 0.15), Kit.tf(p, (ldir.abs() * 1.18 + sdir.abs() * 0.07 + Vector3(0, H - 0.1, 0))))
				S.add("lockbar", Kit.ubox(), K.mat("steel"), Kit.tf(p + sdir * ss * 0.06 + ldir * sg * -0.45, (Vector3(0, H - 0.25, 0) + ldir.abs() * 0.05 + sdir.abs() * 0.05)))
		elif not (G633.ON and sg == (1.0 if long_x else -1.0)):   # g633: the container's own door end has its lock rods now
			# closed door: two lock bars each side of the seam, a dark seam line
			for bx in [-0.8, -0.45, 0.45, 0.8]:
				S.add("lockbar", Kit.ubox(), K.mat("steel"), Kit.tf(fc + sdir * bx + n * 0.03, (Vector3(0, H - 0.3, 0) + ldir.abs() * 0.06 + sdir.abs() * 0.05)))
			D.add("seam", Kit.uquad(), Kit.flat_mat("seam", Color(0.02, 0.02, 0.02, 0.7), 1.0, 0.0, true), Kit.face_tf(fc + n * 0.014, n, 0.05, H - 0.1))

## band594 (`--no-band594`): where along a 5 m side a mark `wide` metres wide may sit without its end hanging in the air
## (on a container with an open door the colour band, some logos and rust streaks stuck out up to 0.6 m past the corner).
static func _keep(at: float, wide: float) -> float:
	if not BAND594: return at
	var room := maxf(0.0, 2.48 - wide * 0.5)
	return clampf(at, -room, room)

static func _others(boxes: Array, idx: int) -> Array:
	var o := boxes.duplicate()
	o.remove_at(idx)
	return o

# ------------------------------------------------------------------ the gantry over the Row
const G635 := preload("res://scripts/level/g635/g635.gd")      # rolled braces, round rungs (PC)
static func _gantry(off: Vector3, boxes: Array, S) -> void:
	var hz := AL.steel_mat("hazard", true)
	var yl := AL.steel_mat("yellow", true)
	var dk := AL.steel_mat("dark", true)
	for x in [-58.3, -30.6]:
		for z in [-68.5 if x > -40 else -62.6, -99.4]:
			var p := Vector3(x, 0, z) + off
			var inward := 1.0 if x < -44 else -1.0
			var dirz := -1.0 if z > -80 else 1.0
			S.add("g_haz", Kit.ubox(), hz, Kit.tf(p + Vector3(0, 0.62, 0), Vector3(0.78, 1.24, 0.78)))
			S.add("g_haz", Kit.ubox(), hz, Kit.tf(p + Vector3(0, 3.0, 0), Vector3(0.7, 0.4, 0.7)))
			for s in [-1.0, 1.0]:
				# knee braces to the girder (along the girder's z), and a pair across it
				if not G635.knee(S, p + Vector3(0, 7.6, 0), p + Vector3(0, 10.1, dirz * 2.6), 0.2): S.add("g_yel", Kit.ubox(), yl, Kit.beam_tf(p + Vector3(0, 7.6, 0), p + Vector3(0, 10.1, dirz * 2.6), 0.2))
				if s > 0: continue
				if not G635.knee(S, p + Vector3(0, 8.4, 0), p + Vector3(inward * 1.5, 10.1, 0), 0.18): S.add("g_yel", Kit.ubox(), yl, Kit.beam_tf(p + Vector3(0, 8.4, 0), p + Vector3(inward * 1.5, 10.1, 0), 0.18))
			# ladder on the inward face
			var lf := p + Vector3(inward * 0.38, 0, 0)
			for r in [-0.2, 0.2]: S.add("g_dark", Kit.ubox(), dk, Kit.tf(lf + Vector3(0, 5.2, r), Vector3(0.05, 9.4, 0.05)))
			for k in 22: if not G635.rung(S, lf + Vector3(0, 1.0 + k * 0.4, -0.2), lf + Vector3(0, 1.0 + k * 0.4, 0.2)): S.add("g_dark", Kit.ubox(), dk, Kit.tf(lf + Vector3(0, 1.0 + k * 0.4, 0), Vector3(0.05, 0.05, 0.4)))
			# lamp cage near the top and a cable run down the post
			S.add("g_dark", Kit.ubox(), dk, Kit.tf(p + Vector3(inward * 0.5, 8.9, 0.0), Vector3(0.45, 0.4, 0.5)))
			S.add("glow_white", Kit.ubox(), K.mat("glow_white"), Kit.tf(p + Vector3(inward * 0.76, 8.9, 0.0), Vector3(0.06, 0.28, 0.36)))
			S.add("cable", Kit.ubox(), K.mat("cable"), Kit.tf(p + Vector3(-inward * 0.34, 5.0, 0.2), Vector3(0.06, 9.6, 0.06)))
	# festoons: under each girder and across the back wall of the Row
	for x in [-58.3, -30.6]:
		Kit.festoon(S, Vector3(x, 9.7, -62.9) + off, Vector3(x, 9.7, -99.0) + off, 1.5, 0.07, 3.2, 14)
	Kit.festoon(S, Vector3(-58.3, 9.0, -99.4) + off, Vector3(-30.6, 9.0, -99.4) + off, 1.3, 0.07, 3.0, 12)

# ------------------------------------------------------------------ floor: puddles, fight ring, chevrons
static func _floor(L: Node3D, off: Vector3, boxes: Array, D) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 5252
	var centre := Vector3(-44, 0, -81) + off
	# dashed fight ring (the 8 m the waves keep open) and a small mark at the middle
	D.add("ring_a", Kit.uquad(), Kit.decal_mat("ring_a", Kit.ring_tex(22, 0.05), Color(0.96, 0.78, 0.28, 0.5)), Kit.floor_tf(centre + Vector3(0, 0.034, 0), 16.4, 16.4))
	D.add("ring_b", Kit.uquad(), Kit.decal_mat("ring_b", Kit.ring_tex(1, 0.16, false), Color(0.96, 0.78, 0.28, 0.35)), Kit.floor_tf(centre + Vector3(0, 0.0355, 0), 3.2, 3.2))
	# chevrons from the ring to the catwalk gate (north-east corner), pointing out of the Row
	var exit := Vector3(-31.5, 0, -96.0) + off
	var dir := (exit - centre); dir.y = 0; dir = dir.normalized()
	var yaw := atan2(-dir.x, -dir.z)
	for k in 5:
		var p := centre + dir * (9.4 + k * 1.9) + Vector3(0, 0.034, 0)
		D.add("chev", Kit.uquad(), Kit.decal_mat("chev", Kit.chevron_tex(), Color(0.96, 0.78, 0.28, 0.75 - k * 0.07)), Kit.floor_tf(p, 1.5, 1.5, yaw))
	# puddles away from the cover
	var spots := [Vector3(-49.5, 0, -73.5), Vector3(-40.5, 0, -84.5), Vector3(-35.0, 0, -66.0), Vector3(-52.0, 0, -80.5), Vector3(-45.0, 0, -93.0),
			Vector3(-34.0, 0, -91.5), Vector3(-42.5, 0, -64.5), Vector3(-47.0, 0, -97.0), Vector3(-55.0, 0, -91.5), Vector3(-39.5, 0, -76.5)]
	var used := 0
	for sp in spots:
		var p: Vector3 = sp + off
		if Kit.inside_any(boxes, Vector3(p.x, 0.5, p.z), 1.9): continue
		var s := rng.randf_range(0.9, 1.5)
		var v := used % 3
		D.add("puddle%d" % v, Kit.puddle_mesh(v), Kit.puddle_mat(), Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s * 1.5, 1, s * 1.5)), p + Vector3(0, 0.042, 0)))
		used += 1

# ------------------------------------------------------------------ roof work lamps
static func _lamps(off: Vector3, boxes: Array, S) -> void:
	# [container centre xz, roof y, corner dx, corner dz]
	for sp in [[Vector3(-50.0, 0, -86.0), 2.4, 0.9, 0.5], [Vector3(-36.5, 0, -71.0), 2.4, -1.9, -0.7], [Vector3(-38.0, 0, -91.6), 4.8, 0.7, 1.9]]:
		var base: Vector3 = sp[0] + off + Vector3(sp[2], sp[1], sp[3])
		var yaw := atan2(sp[2], sp[3])
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		S.add("l_pole", Kit.ubox(), K.mat("dark"), Kit.tf(base + Vector3(0, 0.65, 0), Vector3(0.08, 1.3, 0.08)))
		S.add("l_foot", Kit.ubox(), K.mat("yellow"), Kit.tf(base + Vector3(0, 0.06, 0), Vector3(0.5, 0.12, 0.5)))
		S.add("l_head", Kit.ubox(), K.mat("yellow"), Kit.tf(base + Vector3(0, 1.35, 0), Vector3(0.7, 0.4, 0.3), yaw, 0.35))
		S.add("glow_white", Kit.ubox(), K.mat("glow_white"), Kit.tf(base + Vector3(0, 1.3, 0) + fwd * 0.17, Vector3(0.6, 0.3, 0.04), yaw, 0.35))
