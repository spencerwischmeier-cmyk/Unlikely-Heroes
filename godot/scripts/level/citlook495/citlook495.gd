extends RefCounted
## citlook495: citizens stop looking like copies of each other. There are four citizen models, and until now everyone of
## a kind wore exactly the same clothes (crowd.gd's tints only shift the white by a few percent). Now each person gets:
##  - one of six outfits: the original texture or one of five recolored ones (models/citizens/looks/, baked by
##    art/citizens/citlook495.py; skin or fur and every garment change color, the painted folds stay)
##  - sometimes something to wear (WEAR below): modelled here in 200-1,000 triangles and merged into a copy of the
##    body mesh, rigid on one bone, colored by pointing its UVs at a plain patch of the same texture. No extra
##    nodes, materials or draw calls, and a hard hat changes color with the outfit.
##  - a slightly different height and girth.
## Crowd people get the look least worn by others of their kind nearby; spot people (life43/48/70) get theirs from where
## they stand, so the same person is there when Vesk comes back. Nothing here draws from the shared RNG (blob262: same level each launch).
## Mabbet (life102) is someone in particular and isn't touched. PC only: phones keep the plain bodies, and
## so does the website on a computer, because web/build.sh leaves the textures out and without them this stays off. Flags: `--no-citlook495`, `--no-citlook495-wear`; `--citlook495-log` prints the build time.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-citlook495") and not Device.phone() and ResourceLoader.exists("res://models/citizens/looks/cit_frog_1.webp")
static var WEAR_ON: bool = not OS.get_cmdline_user_args().has("--no-citlook495-wear")
const OUTFITS := 6
## what each kind can wear, with the bone it rides on
const WEAR := {
	"cit_frog": [["hardhat", "Head"], ["sunhat", "Head"]],
	"cit_bird": [["glasses", "Head"], ["tophat", "Head"]],
	"cit_mole": [["cap", "Head"], ["hardhat", "Head"]],
	"cit_goat": [["shades", "Head"], ["lei", "neck"]],
}
## plain patches of each color texture (pixels of 512)
const PX := {
	"cit_frog": {main = Vector2(155, 510), dark = Vector2(218, 278), strap = Vector2(286, 307), alt = Vector2(453, 331)},
	"cit_bird": {main = Vector2(217, 144), dark = Vector2(0, 298), strap = Vector2(392, 97), alt = Vector2(437, 244)},
	"cit_mole": {main = Vector2(315, 226), dark = Vector2(275, 294), strap = Vector2(275, 294), alt = Vector2(269, 249)},
	"cit_goat": {main = Vector2(317, 158), dark = Vector2(14, 0), strap = Vector2(170, 250), alt = Vector2(472, 511)},
}
static var _mats := {}      # "<material id>:<outfit>" -> Material
static var _meshes := {}    # "<mesh path>:<wear>" -> Mesh
static var _keep: Array = []   # the base materials, so an id in _mats is never reused
static var all: Array = []     # instance ids of every dressed holder, crowd and spots (citlook497)
static var SPOTS_ON := not OS.get_cmdline_user_args().has("--no-citlook497")
static var _spots: Array = []
static var _worn: Array = []   # crowd people: [holder instance id, species, outfit, wear, position]

# ------------------------------------------------------------------ who wears what
## a crowd person (crowd.gd _spawn): the look the fewest people of their kind nearby have
static func crowd(holder: Node3D, species: String, pos: Vector3, idx: int) -> void:
	if not ON: return
	var h := hash("%s:%d" % [species, idx])
	var use := PackedFloat32Array(); use.resize(OUTFITS)
	var wuse := PackedFloat32Array(); wuse.resize(3)
	var live: Array = []
	for w in _worn:
		if not is_instance_id_valid(w[0]): continue
		live.append(w)
		if w[1] != species: continue
		var near := 1.0 / (1.0 + pos.distance_to(w[4]) / 15.0)
		use[w[2]] += near; wuse[w[3]] += near
	_worn = live
	var o := _least(use, h, 0.0)
	# about half wear nothing extra
	wuse[0] *= 0.5
	var a := _least(wuse, h >> 8, 0.0)
	_worn.append([holder.get_instance_id(), species, o, a, pos])
	holder.scale *= 0.94 + 0.12 * _f(h, 16)
	_dress(holder, species, o, a, h)

## a person at a fixed spot (life43, life48, life70): from the spot itself
static func spot(holder: Node3D, species: String, pos: Vector3) -> void:
	if not ON: return
	if not species.begins_with("cit_"): species = "cit_" + species
	var h := hash("%s:%d:%d" % [species, roundi(pos.x * 2.0), roundi(pos.z * 2.0)])
	var o := posmod(h, OUTFITS); var w := maxi(0, posmod(h >> 8, 4) - 1)
	if SPOTS_ON:                       # citlook497: not the double of someone standing close by
		var k := 0
		while k < 6 and _spots.any(func(q): return q[0] == species and q[1] == o and q[2] == w and (q[3] as Vector3).distance_to(pos) < 16.0 and is_instance_id_valid(q[4])):
			k += 1; o = (o + 1) % OUTFITS
		_spots.append([species, o, w, pos, holder.get_instance_id()])
	_dress(holder, species, o, w, h)

static func _f(h: int, shift: int) -> float: return float((h >> shift) & 255) / 255.0

static func _least(use: PackedFloat32Array, h: int, slack: float) -> int:
	var lo := INF
	for u in use: lo = minf(lo, u)
	var ties: Array = []
	for i in use.size(): if use[i] <= lo + slack + 0.001: ties.append(i)
	return ties[posmod(h, ties.size())]

static func _dress(holder: Node3D, species: String, outfit: int, wear: int, h: int) -> void:
	if wear > (WEAR[species] as Array).size() or not WEAR_ON: wear = 0
	preload("res://scripts/level/close499/close499.gd").warm()   # close499: smooth bodies first
	holder.set_meta("citlook495", [species, outfit, wear]); all.append(holder.get_instance_id())
	var body: Node3D = null
	for c in holder.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.skin == null or mi.mesh == null: continue
		if body == null: body = mi
		var base := mi.mesh.surface_get_material(0)
		if not (base is StandardMaterial3D): continue
		if wear > 0: mi.mesh = _mesh(mi, species, wear)
		mi.set_surface_override_material(0, _mat(base, species, outfit) if outfit > 0 else null)
	# girth goes on the model inside the holder: the holder's own scale is read as the person's height and stride
	var m := holder.get_child(0) as Node3D if holder.get_child_count() > 0 else null
	if m and body:
		var g := 0.94 + 0.13 * _f(h, 24)
		m.scale = Vector3(m.scale.x * g, m.scale.y, m.scale.z * g)

## citlook497: the same person in other clothes; height and girth stay theirs
static func relook(holder: Node3D, species: String, outfit: int, wear: int) -> void:
	if not WEAR_ON: wear = 0
	holder.set_meta("citlook495", [species, outfit, wear])
	for c in holder.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.skin == null or mi.mesh == null: continue
		if mi.mesh.has_meta("citlook495"): mi.mesh = mi.mesh.get_meta("citlook495_src")
		var base := mi.mesh.surface_get_material(0)
		if not (base is StandardMaterial3D): continue
		if wear > 0: mi.mesh = _mesh(mi, species, wear)
		mi.set_surface_override_material(0, _mat(base, species, outfit) if outfit > 0 else null)

static func _mat(base: Material, species: String, outfit: int) -> Material:
	var key := "%d:%d" % [base.get_instance_id(), outfit]
	if not _mats.has(key):
		var path := "res://models/citizens/looks/%s_%d.webp" % [species, outfit]
		var g754: String = preload("res://scripts/level/g754/g754.gd").paint(species, outfit)      # g754: the cleaned paint
		if g754 != "": path = g754
		if not ResourceLoader.exists(path): return null
		var m := base.duplicate() as StandardMaterial3D
		m.albedo_texture = load(path)
		_mats[key] = m; _keep.append(base)
	return _mats[key]

## everything the level needs, made while it loads (crowd.gd setup), so nobody met later costs a hitch
static func warm(scenes: Dictionary) -> void:
	if not ON: return
	var t0 := Time.get_ticks_usec()
	_worn.clear(); all = all.filter(func(id): return is_instance_id_valid(id))
	for sp: String in WEAR:
		for sc: PackedScene in [scenes.get(sp), load("res://models/citizens/%s.glb" % sp)]:
			if sc == null: continue
			var n := sc.instantiate()
			for c in n.find_children("*", "MeshInstance3D", true, false):
				var mi := c as MeshInstance3D
				if mi.skin == null or mi.mesh == null: continue
				var base := mi.mesh.surface_get_material(0)
				if not (base is StandardMaterial3D): continue
				for o in range(1, OUTFITS): _mat(base, sp, o)
				if WEAR_ON:
					for w in range(1, (WEAR[sp] as Array).size() + 1): _mesh(mi, sp, w)
			n.free()
	if OS.get_cmdline_user_args().has("--citlook495-log"):
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		for k in _meshes:
			var tris := func(m: Mesh) -> int: return m.surface_get_array_index_len(0) / 3
			var n: Node = load(String(k).get_slice("::", 0)).instantiate()
			var src: Mesh = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
			n.free()
			print("[citlook495] %s: %d triangles, %d with it on; format %s" % [k, tris.call(src), tris.call(_meshes[k]), "same" if src.surface_get_format(0) == _meshes[k].surface_get_format(0) else "CHANGED"])
		print("[citlook495] %d materials, %d meshes in %.1f ms" % [_mats.size(), _meshes.size(), ms])

# ------------------------------------------------------------------ the body with something on
static func _mesh(mi: MeshInstance3D, species: String, wear: int) -> Mesh:
	var src := mi.mesh
	if src.has_meta("citlook495"): return src
	var key := "%s:%d" % [src.resource_path, wear]
	if _meshes.has(key): return _meshes[key]
	var item: Array = WEAR[species][wear - 1]
	var bone := -1
	var sk: Skeleton3D = mi.get_node_or_null(mi.skeleton) as Skeleton3D
	for b in mi.skin.get_bind_count():
		var bn := String(mi.skin.get_bind_name(b))
		if bn == "" and sk: bn = sk.get_bone_name(mi.skin.get_bind_bone(b))
		if bn == item[1]: bone = b
	var arr := src.surface_get_arrays(0)
	if bone < 0 or arr.is_empty() or (arr[Mesh.ARRAY_BONES] as PackedInt32Array).size() != (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 4:
		_meshes[key] = src
		return src
	var g := Geo.new(); g.px = PX[species]
	g.call(species.trim_prefix("cit_") + "_" + String(item[0]))
	var off := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	arr[Mesh.ARRAY_VERTEX] = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array) + g.v
	arr[Mesh.ARRAY_NORMAL] = (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array) + g.n
	arr[Mesh.ARRAY_TEX_UV] = (arr[Mesh.ARRAY_TEX_UV] as PackedVector2Array) + g.uv
	if arr[Mesh.ARRAY_TANGENT] != null:
		var tg := PackedFloat32Array()
		for n in g.n:
			var t := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
			tg.append_array([t.x, t.y, t.z, 1.0])
		arr[Mesh.ARRAY_TANGENT] = (arr[Mesh.ARRAY_TANGENT] as PackedFloat32Array) + tg
	var bs := PackedInt32Array(); var ws := PackedFloat32Array()
	for i in g.v.size(): bs.append_array([bone, 0, 0, 0]); ws.append_array([1.0, 0.0, 0.0, 0.0])
	arr[Mesh.ARRAY_BONES] = (arr[Mesh.ARRAY_BONES] as PackedInt32Array) + bs
	arr[Mesh.ARRAY_WEIGHTS] = (arr[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array) + ws
	var add := PackedInt32Array()
	for i in g.idx: add.append(i + off)
	arr[Mesh.ARRAY_INDEX] = (arr[Mesh.ARRAY_INDEX] as PackedInt32Array) + add
	# the imported distance levels keep working: each gets the same extra triangles
	var lods := {}
	for l in RenderingServer.mesh_get_surface(src.get_rid(), 0).get("lods", []):
		var data: PackedByteArray = l.index_data
		var li := PackedInt32Array()
		if off <= 65536:
			li.resize(data.size() / 2)
			for i in li.size(): li[i] = data.decode_u16(i * 2)
		else: li = data.to_int32_array()
		lods[float(l.edge_length)] = li + add
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods, src.surface_get_format(0) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	out.surface_set_material(0, src.surface_get_material(0))
	out.set_meta("citlook495", key); out.set_meta("citlook495_src", src)
	_meshes[key] = out
	return out

## small shapes in the body's own rest-pose space (meters, facing +Z)
class Geo:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var px := {}
	static var FINE: bool = preload("res://scripts/level/g754/g754.gd").ON      # g754: rounder
	static var SEG := 28 if FINE else 16

	func _uv(c: String) -> Vector2: return ((px[c] as Vector2) + Vector2(0.5, 0.5)) / 512.0

	## a grid of rings joined up; normals come from the finished surface. ring = Array of PackedVector3Array, closed loops
	func _loft(rings: Array, c: String) -> void:
		var w: int = (rings[0] as PackedVector3Array).size()
		var o := v.size(); var u := _uv(c)
		var nn := PackedVector3Array(); nn.resize(rings.size() * w)
		var tris := PackedInt32Array()
		for r in rings.size() - 1:
			for i in w:
				var a := r * w + i; var b := r * w + (i + 1) % w
				tris.append_array([a, a + w, b, b, a + w, b + w])
		for r in rings: v.append_array(r)
		for t in range(0, tris.size(), 3):
			var p0 := v[o + tris[t]]; var p1 := v[o + tris[t + 1]]; var p2 := v[o + tris[t + 2]]
			var fn := (p2 - p0).cross(p1 - p0)      # Godot's front faces are clockwise
			for k in 3: nn[tris[t + k]] += fn
		for i in nn.size():
			n.append(nn[i].normalized() if nn[i].length_squared() > 1e-16 else Vector3.UP); uv.append(u)
		for t in tris: idx.append(o + t)

	## a turned shape: profile of (radius, height), oval by `oval` (x, z), placed by xf. Runs top to bottom on the outside
	func _turn(prof: Array, oval: Vector2, xf: Transform3D, c: String, seg := SEG) -> void:
		var rings: Array = []
		for p: Vector2 in prof:
			var ring := PackedVector3Array()
			for i in seg:
				var a := TAU * i / seg
				ring.append(xf * Vector3(cos(a) * p.x * oval.x, p.y, sin(a) * p.x * oval.y))
			rings.append(ring)
		_loft(rings, c)

	## a tube of radius r along pts (closed = a ring)
	func _tube(pts: PackedVector3Array, r: float, c: String, closed := false, sides := 6, taper := 1.0) -> void:
		var rings: Array = []
		var m := pts.size()
		var up := Vector3(0.13, 0.31, 0.94).normalized()
		for i in (m + 1 if closed else m):
			var k := i % m
			var a := pts[(k - 1 + m) % m] if closed or k > 0 else pts[k]
			var b := pts[(k + 1) % m] if closed or k < m - 1 else pts[k]
			var d := (b - a).normalized()
			var x := d.cross(up).normalized(); var y := x.cross(d)
			var rr := r * lerpf(1.0, taper, float(i) / maxf(m - 1, 1))
			var ring := PackedVector3Array()
			for s in sides:
				var t := -TAU * s / sides
				ring.append(pts[k] + (x * cos(t) + y * sin(t)) * rr)
			rings.append(ring)
		_loft(rings, c)

	func _ball(at: Vector3, r: Vector3, c: String, turn := Basis.IDENTITY, seg := 12, steps := 5) -> void:
		var prof: Array = []
		for i in steps + 1: prof.append(Vector2(sin(PI * i / steps), cos(PI * i / steps)))
		_turn(prof, Vector2.ONE, Transform3D(turn * Basis.from_scale(r), at), c, seg)

	func _hoop(at: Vector3, rx: float, ry: float, xf: Basis, r: float, c: String) -> void:
		var pts := PackedVector3Array()
		var m := 26 if FINE else 14
		for i in m: pts.append(at + xf * Vector3(cos(TAU * i / m) * rx, sin(TAU * i / m) * ry, 0))
		_tube(pts, r, c, true, 8 if FINE else 5)

	func _hat(at: Vector3, tilt: float) -> Transform3D: return Transform3D(Basis(Vector3.RIGHT, tilt), at)

	## hard hat: shell, a rolled lip and a ridge from front to back, with a short peak in front
	func _hardhat(xf: Transform3D, r: Vector2, h: float) -> void:
		_turn([Vector2(0.001, h), Vector2(0.35, h * 0.95), Vector2(0.65, h * 0.78), Vector2(0.88, h * 0.48), Vector2(0.98, h * 0.12), Vector2(1.0, 0.0)], r, xf, "main")
		_turn([Vector2(0.99, 0.022), Vector2(1.13, 0.008), Vector2(1.15, -0.006), Vector2(1.12, -0.014), Vector2(0.96, -0.004)], r, xf, "main")
		var ridge := PackedVector3Array()
		var m := 18 if FINE else 8
		for i in m + 1:
			var a := lerpf(0.12, PI - 0.12, float(i) / m)
			ridge.append(xf * Vector3(0, sin(a) * h * 1.0 + 0.004, cos(a) * r.y * 0.97))
		_tube(ridge, 0.022, "main")
		var rings: Array = []
		for p: Vector2 in [Vector2(0.95, 0.016), Vector2(1.36, -0.012), Vector2(1.37, -0.022), Vector2(0.95, -0.004)]:
			var ring := PackedVector3Array()
			for i in SEG:
				var a := TAU * i / SEG
				var k := maxf(0.0, sin(a)); k = k * k
				var rr := lerpf(minf(p.x, 1.05), p.x, k)
				ring.append(xf * Vector3(cos(a) * rr * r.x, p.y, sin(a) * rr * r.y))
			rings.append(ring)
		_loft(rings, "main")

	func frog_hardhat() -> void: _hardhat(_hat(Vector3(0, 1.4, -0.1), -0.3), Vector2(0.228, 0.232), 0.2)
	func mole_hardhat() -> void: _hardhat(_hat(Vector3(0, 1.255, -0.03), 0.0), Vector2(0.215, 0.205), 0.15)

	func frog_sunhat() -> void:
		var xf := _hat(Vector3(0, 1.41, -0.1), -0.28)
		_turn([Vector2(0.001, 0.19), Vector2(0.5, 0.185), Vector2(0.8, 0.155), Vector2(0.95, 0.07), Vector2(1.0, 0.0), Vector2(1.3, -0.018), Vector2(1.62, -0.05),
			Vector2(1.63, -0.062), Vector2(1.3, -0.034), Vector2(0.98, -0.014)], Vector2(0.226, 0.23), xf, "main")
		_turn([Vector2(0.97, 0.062), Vector2(1.025, 0.056), Vector2(1.045, 0.012), Vector2(1.0, 0.004)], Vector2(0.226, 0.23), xf, "strap")

	func mole_cap() -> void:
		var xf := _hat(Vector3(0, 1.262, -0.02), 0.06)
		_turn([Vector2(0.001, 0.115), Vector2(0.55, 0.108), Vector2(0.95, 0.075), Vector2(1.08, 0.035), Vector2(1.0, 0.004), Vector2(0.94, -0.004)], Vector2(0.21, 0.205), xf, "main")
		_ball(xf * Vector3(0, 0.117, 0), Vector3(0.022, 0.014, 0.022), "main")
		var rings: Array = []
		for p: Vector2 in [Vector2(0.9, 0.03), Vector2(1.42, -0.004), Vector2(1.43, -0.014), Vector2(0.9, 0.0)]:
			var ring := PackedVector3Array()
			for i in SEG:
				var a := TAU * i / SEG
				var k := maxf(0.0, sin(a)); k = sqrt(k) * k
				var rr := lerpf(minf(p.x, 0.92), p.x, k)
				ring.append(xf * Vector3(cos(a) * rr * 0.21, p.y, sin(a) * rr * 0.205))
			rings.append(ring)
		_loft(rings, "alt")

	func bird_glasses() -> void:
		for s: float in [-1.0, 1.0]:
			var b := Basis(Vector3.UP, s * 1.0)
			var c := Vector3(s * 0.128, 1.62, 0.085)
			_hoop(c, 0.05, 0.05, b, 0.008, "dark")
			_tube(PackedVector3Array([c + b * Vector3(-s * 0.05, 0, 0) if s < 0.0 else c + b * Vector3(-0.05, 0, 0), Vector3(0, 1.645, 0.165)]), 0.007, "dark", false, 5)
			_tube(PackedVector3Array([c + b * Vector3(s * 0.05, 0.005, 0), Vector3(s * 0.15, 1.635, -0.06)]), 0.007, "dark", false, 5)

	func bird_tophat() -> void:
		# a tall crown over the bird's own little round one, with a band
		var xf := Transform3D(Basis(Vector3.RIGHT, -0.05) * Basis(Vector3.BACK, 0.05), Vector3(0, 1.765, -0.035))
		_turn([Vector2(0.001, 0.215), Vector2(0.1, 0.213), Vector2(0.106, 0.203), Vector2(0.097, 0.1), Vector2(0.1, 0.0)], Vector2.ONE, xf, "alt")
		_turn([Vector2(0.095, 0.056), Vector2(0.104, 0.053), Vector2(0.107, 0.016), Vector2(0.098, 0.01)], Vector2.ONE, xf, "main")

	func goat_shades() -> void:
		for s: float in [-1.0, 1.0]:
			var b := Basis(Vector3.UP, s * 0.75)
			var c := Vector3(s * 0.12, 1.53, 0.165)
			_ball(c, Vector3(0.062, 0.05, 0.018), "dark", b)
			_hoop(c, 0.062, 0.05, b, 0.009, "main")
			_tube(PackedVector3Array([c + b * Vector3(-s * 0.055, 0.015, 0), Vector3(0, 1.55, 0.235)]), 0.008, "main", false, 5)
			_tube(PackedVector3Array([c + b * Vector3(s * 0.06, 0.01, 0), Vector3(s * 0.2, 1.54, 0.0)]), 0.008, "main", false, 5)

	func goat_lei() -> void:
		# a flower garland hung round the neck, lower in front
		for i in 18:
			var a := TAU * i / 18
			var p := Vector3(sin(a) * 0.165, 1.235 - 0.07 * cos(a), 0.0 + cos(a) * 0.155)
			_ball(p, Vector3(0.036, 0.03, 0.036) * (1.0 if i % 2 == 0 else 0.86), "main" if i % 3 != 2 else "alt", Basis.IDENTITY, 11 if FINE else 7, 6 if FINE else 4)
