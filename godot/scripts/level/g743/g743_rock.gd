extends Node3D
## g743, the rock: every deck made by level_skyharbor's island() stands on a smooth eight-sided cone. Where a path runs below a
## raised deck (the mast's east landing, the Market Terrace steps under the Roof Gardens) that cone is a wall right in front of
## Vesk, blank and purple at the mast, smeared across at the gardens. Now it is broken into layers with ledges, buttresses and
## undercuts, always inside the old cone, so nothing sticks out over a path. The gardens' rock is the Market Terrace's laid
## sandstone (rock608) in a darker tone, and the purple spikes and stubs hanging from the gardens' rim are that stone too.
## The mast gallery's rock stands in its own shade, where only the stone itself can tell: laid stone as well, in its old greys.
## Runs after vis190, keel544 and dangle687, which find and cut these pieces by their old shapes.
const Flake := preload("res://scripts/level/flake265/flake265.gd")
const R608 := preload("res://scripts/level/rock608/rock608.gd")
const E422 := preload("res://scripts/level/env422/env422_air.gd")
static var G994 := not OS.get_cmdline_user_args().has("--no-g994")
static var _far := 0
static var _log := OS.get_cmdline_user_args().has("--g743-log")
static var _meshes := {}      # kept over a reload
const GALLERY := Rect2(11, -57, 18, 18)      # the Signal Mast's gallery deck, 5 m above its east landing
static var _stones := {}

## the stone for a deck's rock at `at`, null = it keeps its own
static func stone(at: Vector3) -> ShaderMaterial:
	var k := "sand" if E422.in_gardens(Vector2(at.x, at.z)) else ("slate" if GALLERY.has_point(Vector2(at.x, at.z)) else "")
	if k == "": return null
	if not _stones.has(k):
		_stones[k] = R608.mat(Color(0.8, 0.59, 0.43), Color(0.47, 0.32, 0.25), "g743_sand") if k == "sand" else R608.mat(Color(0.7, 0.6, 0.55), Color(0.4, 0.355, 0.39), "g743_slate")
	return _stones[k]

func _ready() -> void:
	if not await Flake.wait(self, 4.0): return
	var t0 := Time.get_ticks_usec(); var worst := 0; var n := 0
	for g in get_tree().get_nodes_in_group("g743_keel"):
		if not is_instance_valid(g): continue
		var t1 := Time.get_ticks_usec()
		if _keel(g as MeshInstance3D): n += 1
		worst = maxi(worst, Time.get_ticks_usec() - t1)
		if not await Flake.frame(self): return
	var t2 := Time.get_ticks_usec(); var m := _spikes()
	if _log: print("[g743] rock: %d keels (worst %d us), %d spikes in new stone, %d of them out of the far stand-ins (%d us)" % [n, worst, m, _far, Time.get_ticks_usec() - t2])

func _keel(mi: MeshInstance3D) -> bool:
	if mi == null or mi.mesh == null: return false
	var box := mi.mesh.get_aabb(); var h := box.size.y; var r := box.size.x * 0.5
	var key := "%.2f_%.2f" % [r, h]
	if not _meshes.has(key): _meshes[key] = rock(int(r * 100.0), r, r * 0.22, h)
	var was := mi.mesh
	for c in mi.find_children("*", "MeshInstance3D", true, false):      # the copies that only cast its shadow
		if (c as MeshInstance3D).mesh == was or String(c.name).ends_with("Shadow"): (c as MeshInstance3D).mesh = _meshes[key]
	mi.mesh = _meshes[key]
	var m := stone(mi.global_position) if mi.global_position.y > -8.0 and mi.global_position.y < 10.0 else null
	if m: mi.material_override = m
	if _log: print("[g743] keel r %.1f h %.1f at %s %s" % [r, h, mi.global_position.snapped(Vector3.ONE * 0.1), m.resource_name if m else ""])
	return true

## h high round its middle, r wide at the top, `tip` at the bottom, never wider than the cone between them. UV.y runs down.
static func rock(seed_: int, r: float, tip: float, h: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = 7430 + seed_
	var sides := clampi(int(r * 3.0), 14, 32); var layers := clampi(int(h / 1.15), 5, 14)
	var ribs := []; var turn := []; var jump := []
	var soft := rng.randf() * TAU
	for i in sides:
		turn.append(TAU * (i + rng.randf_range(-0.27, 0.27)) / sides)
		ribs.append(0.93 + 0.045 * sin(turn[i] * 3.0 + soft) + rng.randf_range(-0.05, 0.025))      # buttresses, the same all the way down
		jump.append((0.012 * sin(turn[i] + soft) + (0.014 if posmod(i, 6) < 3 else 0.0)) * h)       # the layers dip and break at a few cracks
	var rings := []; var t := 0.0
	for k in layers:
		var next := 1.0 if k == layers - 1 else (k + 1.0 + rng.randf_range(-0.42, 0.42)) / layers
		var out := rng.randf_range(0.88, 1.0); var way := rng.randf() * TAU      # a bed stands out more on one side
		for e: Array in [[t, out], [lerpf(t, next, 0.74), minf(out * 1.03, 1.0)], [lerpf(t, next, 0.96), out * 0.88]]:
			var ring := []
			for i in sides:
				var top: bool = k == 0 and e[0] == 0.0
				var u: float = e[0]
				var y: float = h * (0.5 - u) + (0.0 if top else float(jump[i]) * minf(1.0, u * 6.0) * (1.0 - u) + rng.randf_range(-0.006, 0.006) * h)
				var wide := lerpf(r, tip, clampf(0.5 - y / h, 0.0, 1.0))
				var rr: float = wide * (0.985 if top else minf((float(e[1]) + 0.055 * sin(float(turn[i]) * 2.0 + way)) * float(ribs[i]) * rng.randf_range(0.965, 1.035), 0.985))
				ring.append(Vector3(cos(turn[i]) * rr, y, sin(turn[i]) * rr))
			rings.append(ring)
		t = next
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array()      # flat faces, clockwise from outside
	var tri := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		var out := (b - a).cross(c - a).normalized()
		v.append(a); v.append(c); v.append(b); n.append(out); n.append(out); n.append(out)
		uv.append(Vector2(0, 0.5 - a.y / h)); uv.append(Vector2(0, 0.5 - c.y / h)); uv.append(Vector2(0, 0.5 - b.y / h))
	for k in rings.size() - 1:
		var up: Array = rings[k]; var low: Array = rings[k + 1]
		for i in sides:
			var j := (i + 1) % sides
			tri.call(up[i], up[j], low[j]); tri.call(up[i], low[j], low[i])
	for i in sides:
		tri.call(rings[-1][i], rings[-1][(i + 1) % sides], Vector3(0, -h * 0.5, 0))
		tri.call(Vector3(0, h * 0.5, 0), rings[0][(i + 1) % sides], rings[0][i])
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## below84's spikes under those rims (cut into squares by dangle687) move to a batch of their own in the same stone
func _spikes() -> int:
	var B := get_parent().get_node_or_null("Below84")
	if B == null: return 0
	var n := 0
	for g in B.get_children():
		var far := G994 and String(g.name).begins_with("Far732_UnderSpikes_")      # g994: o732's one draw for the far squares
		if not (g is MultiMeshInstance3D) or not (far or String(g.name).begins_with("UnderSpikes_")) or g.multimesh == null: continue
		var mm: MultiMesh = g.multimesh; var rest := []; var ours := {}      # stone's name -> [[place, colour], ...]
		for i in mm.instance_count:
			var x := mm.get_instance_transform(i); var at: Vector3 = g.global_transform * x.origin; var top := at.y + x.basis.y.length() * 0.5
			var m := stone(at) if top > 6.0 and top < 10.0 else null; var e := [x, mm.get_instance_color(i) if mm.use_colors else Color.WHITE]
			if m == null: rest.append(e); continue
			if not ours.has(m.resource_name): ours[m.resource_name] = [m]
			ours[m.resource_name].append(e); n += 1 if not far else 0
		if far:      # the spikes in new stone leave it, or they turned back to the old rock from 30 m off
			if ours.is_empty(): continue
			g.multimesh = _some(mm, rest); _far += mm.instance_count - rest.size(); continue
		for k: String in ours:
			var twin := g.duplicate() as MultiMeshInstance3D; twin.name = "%s_%s" % [g.name, k]
			twin.material_override = ours[k][0]; twin.multimesh = _some(mm, ours[k].slice(1)); g.add_sibling(twin)
			if G994: twin.visibility_parent = NodePath()      # drawn at any distance, nobody stands in for them
		if rest.is_empty(): g.visible = false
		elif not ours.is_empty(): g.multimesh = _some(mm, rest)
	return n

static func _some(mm: MultiMesh, list: Array) -> MultiMesh:
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_colors = mm.use_colors; m.mesh = mm.mesh; m.instance_count = list.size()
	for i in list.size():
		m.set_instance_transform(i, list[i][0])
		if m.use_colors: m.set_instance_color(i, list[i][1])
	return m
