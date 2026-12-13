extends Node
## lightsrc356 census: `--lightsrc356-probe[=file]` (headless OK: --no-title --no-cutscenes --no-bots), after
## `--lightsrc356-wait=s` (default 32: the late look passes and lights226 have made their lights by then).
## One row per omni/spot light in the level (cutscene sets, Vesk, bots and effects left out):
##   src_m      metres from the light to the nearest glowing surface (an emissive mesh vertex); "no lamp" when > 2 m
##   src_rgb / dhue / dsat   that glow's colour against the light's (hue degrees, saturation)
##   leak       directions (of 42) where a shadowless light reaches a lit surface behind the first thing in its way
##              (a deck, roof or wall), and the worst one: first hit d1, surface behind d2, and which way (down/up/side)
##   fade       distance fade begin+length, or "-" (no fade); sign = under a sign (listed, not touched)
## Plus DARK rows: bright glowing patches (lamp-sized, emission >= 2) with no light within 3 m on this tier.
var args := OS.get_cmdline_user_args()
var out := "user://lightsrc356.tsv"
var gtime := 0.0
var emit_pts: Array = []     # [Vector3, Color(emission*energy), node path]
var grid := {}               # Vector3i(2 m cells) -> [indices]
const CELL := 2.0

func _physics_process(dt: float) -> void: gtime += dt

func _arg(k: String, d := "") -> String:
	for a in args:
		if a == k: return d
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	out = _arg("--lightsrc356-probe", out)
	if args.has("--lightsrc356-no3d"): get_viewport().disable_3d = true     # (xvfb census: skip drawing, keep the real storage)
	var wait := float(_arg("--lightsrc356-wait", "32"))
	while gtime < wait: await get_tree().physics_frame
	var lvl: Node = Game.level
	if lvl == null: print("[lightsrc356] no level"); get_tree().quit(); return
	_index(lvl)
	var lights := lvl.find_children("*", "Light3D", true, false).filter(func(l): return not (l is DirectionalLight3D))
	var rows := PackedStringArray(["id\tkind\tpos\towner\tcolor\tenergy\trange\tshadow\tsrc_m\tsrc_rgb\tdhue\tdsat\tleak\tleak_worst\tfade\tsign\tvisible\tsrc_vec\tfar_m\tfar_vec\tfar_lit\tfx\tpath\tinside"])
	var space := (lvl as Node3D).get_world_3d().direct_space_state
	var parts := lvl.find_children("*", "GPUParticles3D", true, false) + lvl.find_children("*", "CPUParticles3D", true, false)
	var i := 0
	var lpos: Array = []
	for l: Light3D in lights:
		if not l.is_inside_tree(): continue
		var p := l.global_position
		lpos.append(p)
		var kind := "omni" if l is OmniLight3D else "spot"
		var rng: float = (l as OmniLight3D).omni_range if l is OmniLight3D else (l as SpotLight3D).spot_range
		var src := _nearest(p, 3.0)
		var src_m: float = src[0]; var sc: Color = src[1]
		var lc := l.light_color
		var dh := -1.0; var ds := -1.0
		if src_m < 3.0:
			dh = absf(fposmod(lc.h - sc.h + 0.5, 1.0) - 0.5) * 360.0 if (lc.s > 0.12 and sc.s > 0.12) else 0.0
			ds = sc.s - lc.s
		var leak := ["0", "-"]
		if not l.shadow_enabled and l.visible: leak = _leak(space, l, p, rng)
		var fade := "-"
		if l.distance_fade_enabled: fade = "%.0f+%.0f" % [l.distance_fade_begin, l.distance_fade_length]
		var sign := _is_sign(l)
		var far := _nearest(p, 8.0)
		var inside := _inside(space, p)
		var fx := "-"
		for pe in parts: if (pe as Node3D).global_position.distance_to(p) < 1.5: fx = String(pe.name).left(20); break
		var far_lit := 0      # other lights within 1 m of that far glow
		if far[0] < 8.0:
			for l2: Light3D in lights:
				if l2 != l and l2.is_inside_tree() and l2.global_position.distance_to(far[2]) < 1.0: far_lit += 1
		rows.append("%d\t%s\t%s\t%s\t%s\t%.2f\t%.1f\t%s\t%.2f\t%s\t%.0f\t%.2f\t%s\t%s\t%s\t%s\t%s\t%s\t%.2f\t%s\t%d\t%s\t%s\t%s" % [i, kind, p.snapped(Vector3.ONE * 0.1), _owner(l), _hex(lc), l.light_energy, rng,
			"y" if l.shadow_enabled else "n", src_m, _hex(sc) if src_m < 3.0 else "-", dh, ds, leak[0], leak[1], fade, "sign" if sign else "-", "y" if l.is_visible_in_tree() else "n", (src[2] - p).snapped(Vector3.ONE * 0.1) if src_m < 3.0 else "-", far[0], (far[2] - p).snapped(Vector3.ONE * 0.1) if far[0] < 8.0 else "-", far_lit, fx, str(l.get_path()).right(70), inside])
		i += 1
	# bright glowing patches with no light near them
	var seen := {}
	var dark := 0
	for e in emit_pts:
		var c: Color = e[1]
		if c.get_luminance() < 2.0: continue
		var k := Vector3i((e[0] / 1.5).floor())
		if seen.has(k): continue
		seen[k] = true
		var near := false
		for q in lpos: if (q as Vector3).distance_to(e[0]) < 3.0: near = true; break
		if not near:
			dark += 1
			rows.append("DARK\t-\t%s\t%s\t-\t%.2f\t-\t-\t-\t%s\t-\t-\t-\t-\t-\t%s\t-" % [(e[0] as Vector3).snapped(Vector3.ONE * 0.1), e[2], c.get_luminance(), _hex(c), "sign" if String(e[2]).contains("ign") else "-"])
	var f := FileAccess.open(out, FileAccess.WRITE)
	for r in rows: f.store_line(r)
	f.close()
	print("[lightsrc356] %d lights, %d emissive points, %d dark patches -> %s" % [i, emit_pts.size(), dark, out])
	if not args.has("--lightsrc356-stay"): get_tree().quit()

func _hex(c: Color) -> String:
	var m := maxf(maxf(c.r, c.g), maxf(c.b, 1e-4))
	var n := Color(c.r / m, c.g / m, c.b / m) if m > 1.0 else c
	return n.to_html(false)

func _owner(n: Node) -> String:
	var o := n
	while o and o.get_script() == null: o = o.get_parent()
	var s := String(o.get_script().resource_path).get_file().get_basename() if o else "?"
	return "%s:%s" % [s, String(n.get_parent().name).left(24)]

func _is_sign(n: Node) -> bool:
	var o := n
	while o:
		var nm := String(o.name)
		if nm.contains("Sign") or nm.contains("sign"): return true
		if o.get_script() and String(o.get_script().resource_path).contains("sign"): return true
		o = o.get_parent()
	return false

## every emissive surface vertex in the level (world space), on a 2 m grid
func _index(lvl: Node) -> void:
	for g in lvl.find_children("*", "MeshInstance3D", true, false):
		var mi := g as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree(): continue
		for si in mi.mesh.get_surface_count():
			var m: Material = mi.material_override if mi.material_override else mi.get_surface_override_material(si)
			if m == null: m = mi.mesh.surface_get_material(si)
			var ec := _emission(m)
			if ec.get_luminance() < 0.4: continue
			var arr = mi.mesh.surface_get_arrays(si)
			if arr == null or arr.is_empty(): continue
			var xf := mi.global_transform
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var step := maxi(1, vs.size() / 400)
			for vi in range(0, vs.size(), step):
				var w := xf * vs[vi]
				var k := Vector3i((w / CELL).floor())
				if not grid.has(k): grid[k] = []
				grid[k].append(emit_pts.size())
				emit_pts.append([w, ec, str(mi.get_path()).right(48)])

	# batched pieces (lamps merged into multimeshes): headless reads every instance as identity, so run this under
	# xvfb (gl_compatibility + --draw309-pc) to see them
	for g in lvl.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := g as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm == null or mm.mesh == null or not mmi.is_visible_in_tree(): continue
		for si in mm.mesh.get_surface_count():
			var m: Material = mmi.material_override if mmi.material_override else mm.mesh.surface_get_material(si)
			var ec := _emission(m)
			if ec.get_luminance() < 0.4: continue
			var arr = mm.mesh.surface_get_arrays(si)
			if arr == null or arr.is_empty(): continue
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var step := maxi(1, vs.size() / 40)
			for ii in mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count:
				var xf := mmi.global_transform * mm.get_instance_transform(ii)
				for vi in range(0, vs.size(), step):
					var w := xf * vs[vi]
					var k := Vector3i((w / CELL).floor())
					if not grid.has(k): grid[k] = []
					grid[k].append(emit_pts.size())
					emit_pts.append([w, ec, "MM:" + str(mmi.get_path()).right(44)])

func _emission(m: Material) -> Color:
	if m is StandardMaterial3D or m is ORMMaterial3D:
		var b := m as BaseMaterial3D
		if not b.emission_enabled: return Color.BLACK
		var c := b.emission * b.emission_energy_multiplier
		if b.emission_texture: c *= 0.6
		return c
	if m is ShaderMaterial:
		var sm := m as ShaderMaterial
		for nm in ["emission", "glow_color", "emit", "glow"]:
			var v = sm.get_shader_parameter(nm)
			if v is Color:
				var e := 1.0
				for en in ["emission_energy", "glow_energy", "energy", "emit_energy"]:
					var ev = sm.get_shader_parameter(en)
					if ev is float: e = ev
				return (v as Color) * e
	return Color.BLACK

func _nearest(p: Vector3, r: float) -> Array:
	var best := INF; var bc := Color.BLACK; var bp := Vector3.ZERO
	var top := -1.0; var tc := Color.BLACK; var tp := Vector3.ZERO; var td := INF   # brightest by brightness / distance^2
	var c0 := Vector3i((p / CELL).floor())
	var n := int(ceil(r / CELL))
	for x in range(-n, n + 1): for y in range(-n, n + 1): for z in range(-n, n + 1):
		var k := c0 + Vector3i(x, y, z)
		if not grid.has(k): continue
		for idx in grid[k]:
			var d: float = (emit_pts[idx][0] as Vector3).distance_to(p)
			if d < best: best = d; bc = emit_pts[idx][1]; bp = emit_pts[idx][0]
			if d < r:
				var sc: float = (emit_pts[idx][1] as Color).get_luminance() / (d * d + 0.05)
				if sc > top: top = sc; tc = emit_pts[idx][1]; tp = emit_pts[idx][0]; td = d
	# average colour of the glow within 0.5 m of the nearest point
	if args.has("--lightsrc356-nearest"): return [best if best < r else 99.0, bc, bp]
	return [td if td < r else 99.0, tc, tp]      # the glow this light most plausibly belongs to (not a dim rail strip beside it)

## a shadowless light: in 42 directions, the first world surface in reach and whether a second (lit) surface lies
## behind it inside 75% of the range (light coming through a deck, roof or wall)
func _leak(space: PhysicsDirectSpaceState3D, l: Light3D, p: Vector3, rng: float) -> Array:
	var dirs := _dirs()
	var n := 0; var worst := "-"; var wd := INF
	for d: Vector3 in dirs:
		if l is SpotLight3D:
			var fwd := -l.global_basis.z
			if fwd.angle_to(d) > deg_to_rad((l as SpotLight3D).spot_angle): continue
		var q := PhysicsRayQueryParameters3D.create(p, p + d * rng); q.collision_mask = 1
		var h := space.intersect_ray(q)
		if h.is_empty(): continue
		var d1: float = p.distance_to(h.position)
		if d1 < 0.25: continue      # its own fixture
		if not (h.collider is StaticBody3D) or not _slab(h.collider, h.shape): continue   # a deck, roof or wall (not Vesk, a crate or a table)
		var q2 := PhysicsRayQueryParameters3D.create(h.position + d * 0.06, p + d * rng * 0.75); q2.collision_mask = 1
		q2.hit_from_inside = false
		var h2 := space.intersect_ray(q2)
		if h2.is_empty(): continue
		var d2: float = p.distance_to(h2.position)
		if d2 - d1 < 0.5: continue   # the same slab's far face, or a thin gap
		var att := 1.0 - d2 / rng
		if l.light_energy * att * att < 0.04: continue      # too faint there to see
		# lit side: the second surface faces back toward the light
		if (h2.normal as Vector3).dot(-d) < 0.2: continue
		n += 1
		if d2 < wd:
			wd = d2
			var way := "down" if d.y < -0.6 else ("up" if d.y > 0.6 else "side")
			worst = "%s d1 %.1f d2 %.1f through %s" % [way, d1, d2, str((h.collider as Node).get_path()).right(40) if h.collider else "?"]
	return [str(n), worst]

## a collider that reads as a floor, roof or wall: its box has two sides of 1.5 m or more
func _slab(co: Object, shape_i: int) -> bool:
	var n := co as Node
	var own := (co as CollisionObject3D).shape_find_owner(shape_i)
	var cs := (co as CollisionObject3D).shape_owner_get_owner(own) as CollisionShape3D
	if cs == null: return true
	var sh := cs.shape
	if sh is BoxShape3D:
		var z: Vector3 = (sh as BoxShape3D).size * cs.global_basis.get_scale()
		var big := int(z.x >= 1.5) + int(z.y >= 1.5) + int(z.z >= 1.5)
		return big >= 2
	if sh is ConcavePolygonShape3D or sh is WorldBoundaryShape3D or sh is HeightMapShape3D: return true
	return false

## is the light buried in a world collider (a container, a roof slab)? "-" or "<path> <box size>"
func _inside(space: PhysicsDirectSpaceState3D, p: Vector3) -> String:
	var q := PhysicsPointQueryParameters3D.new(); q.position = p; q.collision_mask = 1; q.collide_with_areas = false
	for h in space.intersect_point(q, 4):
		var co = h.collider
		if not (co is StaticBody3D or co is AnimatableBody3D): continue
		var own: int = (co as CollisionObject3D).shape_find_owner(h.shape)
		var cs := (co as CollisionObject3D).shape_owner_get_owner(own) as CollisionShape3D
		var sz := (cs.shape as BoxShape3D).size if cs and cs.shape is BoxShape3D else Vector3.ZERO
		return "%s %s" % [str((co as Node).get_path()).right(44), sz.snapped(Vector3.ONE * 0.01)]
	return "-"

var _dcache: Array = []
func _dirs() -> Array:
	if _dcache.size(): return _dcache
	var n := 42
	for i in n:          # Fibonacci sphere
		var y := 1.0 - (i + 0.5) / n * 2.0
		var r := sqrt(1.0 - y * y)
		var t := i * PI * (3.0 - sqrt(5.0))
		_dcache.append(Vector3(cos(t) * r, y, sin(t) * r))
	return _dcache
