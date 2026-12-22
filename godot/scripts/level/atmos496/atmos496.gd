extends Node
## atmos496 (2026-12-22, environment and atmosphere round 9): the mid-distance city, 100-400 m out: the floating districts'
## rooftops and facades (docks/sky.gd districts, env402's houses) come to life. Between air496's near air and atmos495's
## far view. Everything is read from what env402 built (its batch keeps every transform in the "xforms" meta: the house
## bodies are its 5-8.5 x 4.5-9 x 4.5-7 m boxes, the flat roofs its 0.4 m parapets) and lives in SkyWorld's frame:
##   windows   facade windows on the house walls that face the islands: unshaded quads (no lights, nothing past 1.0, so the
##             glow is not fed), one MultiMesh with per-instance colour. About a third are lit (warm or cool); every
##             25-140 s (seeded, each its own clock) one is switched on or off, easing over 2.5 s, so a district's windows
##             change over a few minutes like rooms being used. Reduced flashing (Game.calm()): held as they are.
##   fans      rooftop vent fans on the flat roofs: a housing and a turning blade cross (15 Hz transform writes).
##   laundry   washing lines on flat roofs between two posts; the sheets swing in the shared wind (wind225's gust band at
##             that spot, script-driven at 8 Hz, as wind225 does for script sways), less in reduced-flashing mode.
##   figures   now and then a small figure (an impostor: a capsule and a head, two MultiMeshes) steps out onto a balcony,
##             stays 8-30 s and goes back in (it slides out of the solid wall, so it never pops). Balconies (slab, rail,
##             a dark door) are added on tall facades that face the islands.
## Distance-gated: nothing animates when the camera is more than GATE from a district. Seeded (496xxx). No colliders, no
## lights, no new shaders (StandardMaterial3D only), no additive particles, no instance uniforms; grade / tonemap / glow /
## fog / Vesk's rim untouched; signs untouched. PC only: phones build nothing.
## `--no-atmos496` = off; `--no-atmos496-<windows|fans|laundry|figures>`; `--atmos496-log` = census.
const Device := preload("res://scripts/device.gd")
const Fix499 := preload("res://scripts/level/fix499/fix499.gd")
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const W225 := preload("res://scripts/level/wind225/wind225.gd")
const F := preload("res://scripts/level/flake265/flake265.gd")
const O623 := preload("res://scripts/level/o623/o623.gd")
const MID := Vector3(25, 0, -5)            # the middle of the islands (docks/sky.gd frame)
const GATE := 500.0

var L
var log_on := OS.get_cmdline_user_args().has("--atmos496-log")
var stats := { districts = 0, houses = 0, flat = 0, windows = 0, lit = 0, fans = 0, sheets = 0, balconies = 0 }
var shown := true                          # (dev) atmos495_shots.gd hides it all for the paired 'before' still
var _sw: Node3D
var _host: Node3D
var _districts: Array = []                 # deck centres (SkyWorld frame)
var _rng := RandomNumberGenerator.new()
var _near := true
var _gate_t := 0.0
# windows
var _wmm: MultiMesh
var _win: Array = []                       # { on: bool, lit: Color, k: float (0 dark..1 lit), next: float }
var _wt := 0.0
var _o6: O623.Windows                      # o623: only the windows with something to do
var _figs_t := 0.0
var _figs_go := false                      # a figure is on its way out or in
# fans
var _fmm: MultiMesh
var _fans: Array = []                      # { p: Vector3, a: float, w: float }
var _ft := 0.0
# laundry
var _lmm: MultiMesh
var _sheets: Array = []                    # { top: Vector3, axis: Vector3, n: Vector3, s: Vector2, ph: float }
var _lt := 0.0
# figures
var _bmm: MultiMesh
var _hmm: MultiMesh
var _figs: Array = []                      # { o: Vector3 (inside), n: Vector3, out: float 0..1, state: int, t: float, h: float }
# atmos497 (the city after the Crane Bot): `rec` 0..1 = how far the city has recovered. More windows lit (rooms lit longer,
# dark for less), figures out on the balconies more often and for longer. 0 = as before (atmos496 alone never changes it).
var rec := 0.0
# atmos501 (the panic's outages and the ease-back): per window 0 (as atmos496) .. 1 (out: held dark), written by atmos501;
# `outage_dirty` makes the next 4 Hz pass rewrite every window. Empty = no outages (atmos496 alone never fills it).
var outage := PackedFloat32Array()
var outage_dirty := false
var win_at := PackedVector3Array()         # each window's spot (SkyWorld frame), for atmos501's districts
var roofs: Array = []                      # the flat roofs: { hs (house), fan: bool, line: float (+-1 the edge its line is on, 0 none) }

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-atmos496") and not Device.phone()

static func part(p: String) -> bool:
	return on() and not OS.get_cmdline_user_args().has("--no-atmos496-" + p)

func _ready() -> void:
	if not on():
		queue_free(); return
	process_priority = 231
	set_process(false)
	_rng.seed = 496000
	_build.call_deferred()

## (dev) show or hide everything atmos496 built, for paired stills in one run
func set_shown(v: bool) -> void:
	shown = v
	if _host: _host.visible = v

# ------------------------------------------------------------------ build
func _build() -> void:
	for i in 14:                     # after env402 (its district roofs)
		if not await F.frame(self, true): return
	_sw = (L as Node).find_child("SkyWorld", false, false) as Node3D
	if _sw == null:
		if log_on: print("[atmos496] no SkyWorld: nothing built")
		return
	var houses := _houses()
	if houses.is_empty():
		if log_on: print("[atmos496] no env402 district houses (env402 sky off?): nothing built")
		return
	_host = Node3D.new(); _host.name = "Atmos496"; _sw.add_child(_host)
	var B = Kit.CBatch.new()
	if part("windows") or part("figures"): _build_facades(B, houses)
	if part("fans") or part("laundry"): _build_roofs(B, houses)
	B.flush(_host, false, 0.0)
	stats.districts = _districts.size()
	stats.houses = houses.size()
	if log_on: print("[atmos496] built ", stats)
	set_process(true)

## env402's district houses, from its batch transforms: [{ xf: Transform3D (body box, SkyWorld frame), flat: bool, top: float }]
func _houses() -> Array:
	var out: Array = []
	var host := _sw.find_child("Env402_sky", false, false) as Node3D
	if host == null: return out
	for c in _sw.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is CylinderMesh:
			var cm := (c as MeshInstance3D).mesh as CylinderMesh
			if is_equal_approx(cm.height, 3.0) and cm.radial_segments == 20: _districts.append((c as Node3D).position + Vector3.UP * 1.5)
	var to_sw := _sw.global_transform.affine_inverse() * host.global_transform
	var bodies: Array = []; var parapets: Array = []
	for c in host.get_children():
		if not (c is MultiMeshInstance3D) or not c.has_meta("xforms"): continue
		var mm := (c as MultiMeshInstance3D).multimesh
		if mm == null or not (mm.mesh is BoxMesh): continue
		for t in (c.get_meta("xforms") as Array):
			var x: Transform3D = to_sw * (t as Transform3D)
			var sx := x.basis.x.length(); var sy := x.basis.y.length(); var sz := x.basis.z.length()
			if sx >= 4.9 and sx <= 8.6 and sz >= 4.4 and sz <= 7.1 and sy >= 4.4 and sy <= 9.1: bodies.append(x)
			elif absf(sy - 0.4) < 0.02 and sx >= 5.0 and sx <= 9.0: parapets.append(x)
	bodies.sort_custom(func(a, b): return a.origin.x * 1000.0 + a.origin.z < b.origin.x * 1000.0 + b.origin.z)
	for x in bodies:
		var top: float = x.origin.y + x.basis.y.length() * 0.5
		var flat := false
		for p in parapets:
			if Vector2(p.origin.x - x.origin.x, p.origin.z - x.origin.z).length() < 0.3 and absf(p.origin.y - top - 0.2) < 0.1: flat = true; break
		out.append({ xf = x, flat = flat, top = top })
	return out

static func _unshaded() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true
	return m

static func _lit_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.8
	return m

func _mmi(mm: MultiMesh, mat: Material, nm: String) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new(); mi.name = nm; mi.multimesh = mm; mi.material_override = mat
	Fix499.drawn(mi)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_host.add_child(mi)
	return mi

const WIN_LIT := [Color(1.0, 0.8, 0.5), Color(1.0, 0.86, 0.62), Color(0.98, 0.74, 0.46), Color(0.82, 0.88, 0.98)]
const WIN_DARK := Color(0.2, 0.22, 0.27)
const MAX_BALCONIES := 12

## facades that face the islands: window grids, and on tall ones a balcony with a door and (now and then) a figure
func _build_facades(B, houses: Array) -> void:
	var wx: Array = []
	var balconies: Array = []
	var rng := RandomNumberGenerator.new(); rng.seed = 496001
	var slab := Kit.paint("bal496", Color(0.78, 0.74, 0.68), 0.85)
	var rail := Kit.paint("rail496", Color(0.3, 0.3, 0.32), 0.6, 0.4)
	var door := Kit.paint("door496", Color(0.16, 0.15, 0.17), 0.9)
	for hs in houses:
		var x: Transform3D = hs.xf
		var to_mid := Vector3(MID.x - x.origin.x, 0, MID.z - x.origin.z).normalized()
		var h: float = x.basis.y.length()
		var bottom: float = x.origin.y - h * 0.5
		for ax in [0, 2]:
			for sg in [-1.0, 1.0]:
				var col: Vector3 = x.basis.x if ax == 0 else x.basis.z
				var n: Vector3 = col.normalized() * float(sg)
				if n.dot(to_mid) < 0.3: continue                    # only the walls the islands can see
				var tan_: Vector3 = (x.basis.z if ax == 0 else x.basis.x)
				var fw := tan_.length(); var t := Vector3.UP.cross(n).normalized()   # right-handed with n: the quads face out
				var c: Vector3 = x.origin + col * 0.5 * float(sg)
				var ncol := clampi(int((fw - 1.0) / 1.7), 1, 4)
				var nrow := clampi(int((h - 1.4) / 2.4), 1, 3)
				var bal := part("figures") and nrow >= 2 and balconies.size() < MAX_BALCONIES and rng.randf() < 0.35
				var bal_c := ncol / 2
				for r in nrow:
					var y := bottom + 1.7 + r * 2.4
					for k in ncol:
						var a := (float(k) - (ncol - 1) * 0.5) * (fw - 1.0) / float(ncol)
						var p: Vector3 = Vector3(c.x, y, c.z) + t * a + n * 0.07
						if bal and r == 1 and k == bal_c:
							_balcony(B, p - n * 0.07, n, t, slab, rail, door, balconies, rng)
							continue
						if part("windows"): wx.append([p, n, t, rng.randf()])
	if part("windows") and not wx.is_empty():
		_wmm = MultiMesh.new(); _wmm.transform_format = MultiMesh.TRANSFORM_3D; _wmm.use_colors = true
		var q := QuadMesh.new(); q.size = Vector2(1, 1); _wmm.mesh = q
		_wmm.instance_count = wx.size()
		for i in wx.size():
			var e: Array = wx[i]
			var n: Vector3 = e[1]; var t: Vector3 = e[2]
			_wmm.set_instance_transform(i, Transform3D(Basis(t * 0.85, Vector3.UP * 1.05, n), e[0]))
			var on_ := float(e[3]) < 0.34
			var lit: Color = WIN_LIT[rng.randi() % WIN_LIT.size()]
			_win.append({ on = on_, lit = lit, k = 1.0 if on_ else 0.0, next = rng.randf_range(10.0, 140.0) })
			win_at.append(e[0])
			_wmm.set_instance_color(i, WIN_DARK.lerp(lit, 1.0 if on_ else 0.0))
			if on_: stats.lit += 1
		_mmi(_wmm, _unshaded(), "Atmos496Windows")
		stats.windows = wx.size()
	if not balconies.is_empty():
		_bmm = MultiMesh.new(); _bmm.transform_format = MultiMesh.TRANSFORM_3D; _bmm.use_colors = true
		var cap := CapsuleMesh.new(); cap.radius = 0.24; cap.height = 1.35; cap.radial_segments = 8; cap.rings = 2; _bmm.mesh = cap
		_hmm = MultiMesh.new(); _hmm.transform_format = MultiMesh.TRANSFORM_3D; _hmm.use_colors = true
		var hd := SphereMesh.new(); hd.radius = 0.15; hd.height = 0.3; hd.radial_segments = 8; hd.rings = 4; _hmm.mesh = hd
		_bmm.instance_count = balconies.size(); _hmm.instance_count = balconies.size()
		var shirts := [Color(0.72, 0.3, 0.26), Color(0.3, 0.45, 0.66), Color(0.86, 0.78, 0.5), Color(0.4, 0.58, 0.4), Color(0.6, 0.5, 0.66), Color(0.9, 0.9, 0.86)]
		var skins := [Color(0.92, 0.76, 0.62), Color(0.72, 0.52, 0.38), Color(0.52, 0.36, 0.26), Color(0.84, 0.66, 0.5)]
		for i in balconies.size():
			_bmm.set_instance_color(i, shirts[rng.randi() % shirts.size()])
			_hmm.set_instance_color(i, skins[rng.randi() % skins.size()])
			var b: Dictionary = balconies[i]
			b.t = rng.randf_range(5.0, 120.0)
			_figs.append(b)
			_place_fig(i)
		_mmi(_bmm, _lit_mat(), "Atmos496Figures")
		_mmi(_hmm, _lit_mat(), "Atmos496Heads")
		stats.balconies = balconies.size()

## a balcony on a wall at p (on the face, at the window's height), facing n: slab, rail, a dark door behind; the figure's spot
func _balcony(B, p: Vector3, n: Vector3, t: Vector3, slab: Material, rail: Material, door: Material, out: Array, rng: RandomNumberGenerator) -> void:
	var floor_y := p.y - 0.75
	var base := Vector3(p.x, floor_y, p.z)
	B.add("bal496", Kit.K.ubox(), slab, Transform3D(Basis(t * 1.9, Vector3.UP * 0.14, n * 0.95), base + n * 0.47 - Vector3.UP * 0.07))
	B.add("door496", Kit.K.ubox(), door, Transform3D(Basis(t * 0.95, Vector3.UP * 2.0, n * 0.04), base + Vector3.UP * 1.0 + n * 0.02))
	for s in [-1.0, 1.0]:                                     # side rails and the front rail, one metre up
		B.add("rail496", Kit.K.ubox(), rail, Transform3D(Basis(t * 0.05, Vector3.UP * 0.05, n * 0.95), base + Vector3.UP * 1.0 + n * 0.47 + t * 0.93 * s))
		B.add("rail496", Kit.K.ubox(), rail, Transform3D(Basis(t * 0.05, Vector3.UP * 1.0, n * 0.05), base + Vector3.UP * 0.5 + n * 0.92 + t * 0.93 * s))
	B.add("rail496", Kit.K.ubox(), rail, Transform3D(Basis(t * 1.9, Vector3.UP * 0.05, n * 0.05), base + Vector3.UP * 1.0 + n * 0.92))
	out.append({ o = base, n = n, t = t, out = 0.0, state = 0, h = rng.randf_range(0.92, 1.06), stay = 0.0 })

## atmos497: the city as recovered to v at once (a Continue on a finished save): windows lit at the share they settle to
## (seeded), and some figures already out at their rails. Their own clocks carry on from there.
func snap_rec(v: float) -> void:
	rec = v
	var rng := RandomNumberGenerator.new(); rng.seed = 497100
	var share := lerpf(0.36, 0.78, v)
	for i in _win.size():
		var w: Dictionary = _win[i]
		w.on = rng.randf() < share
		w.k = 1.0 if w.on else 0.0
		w.next = rng.randf_range(5.0, 140.0)
		if _wmm: _wmm.set_instance_color(i, win_col(i, w))
	if _o6: _o6.reset()
	for i in _figs.size():
		var f: Dictionary = _figs[i]
		var out_ := rng.randf() < 0.4 * v
		f.state = 2 if out_ else 0
		f.out = 1.0 if out_ else 0.0
		f.t = rng.randf_range(4.0, 30.0) if out_ else rng.randf_range(5.0, 60.0) * (1.0 - 0.65 * v)
		if _bmm: _place_fig(i)

## s until a window that has just been switched on / off switches again
func win_wait(on_: bool) -> float:
	return _rng.randf_range(25.0, 140.0) * ((1.0 + rec) if on_ else 0.6 * (1.0 - 0.5 * rec))

## window i's colour: dark .. its lit colour by its own ease, held down by atmos501's outage
func win_col(i: int, w: Dictionary) -> Color:
	var o := outage[i] if i < outage.size() else 0.0
	return WIN_DARK.lerp(w.lit, smoothstep(0.0, 1.0, float(w.k)) * (1.0 - o))

## figure i: inside the wall (out 0) .. on the balcony (out 1), standing at the rail
func _place_fig(i: int) -> void:
	var f: Dictionary = _figs[i]
	var e := smoothstep(0.0, 1.0, float(f.out))
	var n: Vector3 = f.n
	var h: float = f.h
	var p: Vector3 = (f.o as Vector3) + n * lerpf(-0.45, 0.55, e)
	var bs := Basis.looking_at(n, Vector3.UP).scaled(Vector3.ONE * h)
	_bmm.set_instance_transform(i, Transform3D(bs, p + Vector3.UP * (0.07 + 0.675 * h)))
	_hmm.set_instance_transform(i, Transform3D(bs, p + Vector3.UP * (0.07 + 1.5 * h)))

## flat roofs: fans (a housing and a turning blade cross) and washing lines
func _build_roofs(B, houses: Array) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 496002
	var housing := Kit.paint("fanbox496", Color(0.58, 0.6, 0.62), 0.6, 0.4)
	var post := Kit.paint("lpost496", Color(0.36, 0.3, 0.24), 0.8)
	var fans: Array = []; var lines: Array = []
	for hs in houses:
		if not hs.flat: continue
		stats.flat += 1
		var x: Transform3D = hs.xf
		var top: float = hs.top + 0.4
		var bx := x.basis.x; var bz := x.basis.z
		var roll := rng.randf()
		var info := { hs = hs, fan = part("fans") and roll < 0.6, line = 0.0 }
		roofs.append(info)
		if part("fans") and roll < 0.6:
			var p := Vector3(x.origin.x, top, x.origin.z) + bx * rng.randf_range(-0.22, 0.22) + bz * rng.randf_range(-0.22, 0.22)
			B.add("fanbox496", Kit.ucyl(), housing, Transform3D(Basis().scaled(Vector3(1.9, 0.7, 1.9)), p + Vector3.UP * 0.35))
			fans.append({ p = p + Vector3.UP * 0.74, a = rng.randf() * TAU, w = rng.randf_range(2.4, 4.2) * (1.0 if rng.randf() < 0.5 else -1.0) })
		if part("laundry") and (roll >= 0.45):
			# a line across the roof along its longer side, near one edge (clear of the fan in the middle)
			var along := bx if bx.length() >= bz.length() else bz
			var across := bz if along == bx else bx
			var half := along.length() * 0.5 - 0.5
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			info.line = side
			var c := Vector3(x.origin.x, top, x.origin.z) + across * 0.3 * side
			var u := along.normalized()
			var a0 := c - u * half; var a1 := c + u * half
			for q in [a0, a1]:
				B.add("lpost496", Kit.ucyl(), post, Transform3D(Basis().scaled(Vector3(0.08, 1.8, 0.08)), (q as Vector3) + Vector3.UP * 0.9))
			lines.append([a0 + Vector3.UP * 1.75, a1 + Vector3.UP * 1.75, across.normalized()])
	if not fans.is_empty():
		_fmm = MultiMesh.new(); _fmm.transform_format = MultiMesh.TRANSFORM_3D
		var bl := BoxMesh.new(); bl.size = Vector3(1.7, 0.05, 0.3); _fmm.mesh = bl
		_fmm.instance_count = fans.size() * 2
		_fans = fans
		_place_fans()
		var m := Kit.paint("fanblade496", Color(0.25, 0.26, 0.28), 0.5, 0.5)
		_mmi(_fmm, m, "Atmos496Fans")
		stats.fans = fans.size()
	if not lines.is_empty():
		var cable := Kit.paint("lline496", Color(0.82, 0.8, 0.74), 0.9)
		var cols := [Color(0.95, 0.92, 0.86), Color(0.34, 0.55, 0.78), Color(0.9, 0.42, 0.36), Color(0.95, 0.8, 0.32), Color(0.55, 0.75, 0.55), Color(0.86, 0.56, 0.7)]
		var cl: Array = []
		for ln in lines:
			var a0: Vector3 = ln[0]; var a1: Vector3 = ln[1]; var n: Vector3 = ln[2]
			var d := a1 - a0; var u := d.normalized()
			B.add("lline496", Kit.ucyl(), cable, Transform3D(Basis(n * 0.03, u * d.length(), u.cross(n) * 0.03), (a0 + a1) * 0.5))
			var s := 0.4
			while s < d.length() - 0.5:
				var w := rng.randf_range(0.7, 1.3); var hh := rng.randf_range(0.8, 1.3)
				_sheets.append({ top = a0 + u * (s + w * 0.5), axis = u, n = n, s = Vector2(w, hh), ph = rng.randf() * TAU })
				cl.append(cols[rng.randi() % cols.size()])
				s += w + rng.randf_range(0.2, 0.5)
		_lmm = MultiMesh.new(); _lmm.transform_format = MultiMesh.TRANSFORM_3D; _lmm.use_colors = true
		var q := QuadMesh.new(); q.size = Vector2(1, 1); _lmm.mesh = q
		_lmm.instance_count = _sheets.size()
		for i in _sheets.size(): _lmm.set_instance_color(i, cl[i])
		_place_sheets(0.0)
		var m := _lit_mat(); m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = 0.92
		_mmi(_lmm, m, "Atmos496Laundry")
		stats.sheets = _sheets.size()

func _place_fans() -> void:
	for i in _fans.size():
		var f: Dictionary = _fans[i]
		for k in 2:
			_fmm.set_instance_transform(i * 2 + k, Transform3D(Basis(Vector3.UP, float(f.a) + k * PI * 0.5), f.p))

func _place_sheets(t: float) -> void:
	var calm := Game.calm()
	var wdir := (_sw.global_transform.basis.inverse() * Vector3(W225.dir().x, 0, W225.dir().y)) if _sw else Vector3.FORWARD
	for i in _sheets.size():
		_lmm.set_instance_transform(i, sheet_xf(_sheets[i], t, calm, wdir, _sw))

## a sheet on its line, swung downwind by the shared wind (wind225's gust band at that spot); wdir = the wind in sw's frame.
## `grow` 0..1 scales it from its peg (atmos497 hangs new ones)
static func sheet_xf(sh: Dictionary, t: float, calm: bool, wdir: Vector3, sw: Node3D, grow := 1.0) -> Transform3D:
	var top: Vector3 = sh.top
	var g := W225.strength_at(sw.to_global(top) if sw else top, t) / W225.STRENGTH     # ~0.7 .. 1.3
	var sway := (0.18 + 0.22 * (g - 0.7)) + 0.09 * sin(t * (1.4 + 0.3 * g) + float(sh.ph))
	if calm: sway *= 0.5
	var n: Vector3 = sh.n
	var sgn := 1.0 if wdir.dot(n) >= 0.0 else -1.0
	var axis: Vector3 = sh.axis
	var R := Basis(axis, -sway * sgn)
	var s: Vector2 = sh.s * maxf(grow, 0.001)
	var b := Basis(axis * s.x, Vector3.UP * s.y, n)
	return Transform3D(R * b, top + R * (Vector3.DOWN * s.y * 0.5))

# ------------------------------------------------------------------ per frame
func _process(dt: float) -> void:
	_gate_t -= dt
	if _gate_t <= 0.0:
		_gate_t = 0.5
		var cam := get_viewport().get_camera_3d()
		_near = false
		if cam and _sw:
			var cp := _sw.to_local(cam.global_position)
			for d in _districts:
				if cp.distance_to(d) < GATE: _near = true; break
		if _host: _host.visible = shown and _near
	if not _near or not shown: return
	var t := Time.get_ticks_msec() * 0.001
	var calm := Game.calm()
	if _wmm:
		_wt += dt
		if _wt >= 0.25 and O623.ON:
			if _o6 == null: _o6 = O623.Windows.new(self)
			_o6.step(_wt, calm)
			_wt = 0.0
		elif _wt >= 0.25:
			for i in _win.size():
				var w: Dictionary = _win[i]
				if not calm:
					w.next = float(w.next) - _wt
					if float(w.next) <= 0.0:
						w.on = not bool(w.on)
						w.next = win_wait(w.on)
				var goal := 1.0 if w.on else 0.0
				if not is_equal_approx(float(w.k), goal) or outage_dirty:
					w.k = move_toward(float(w.k), goal, _wt / 2.5)
					_wmm.set_instance_color(i, win_col(i, w))
			outage_dirty = false
			_wt = 0.0
	if _fmm:
		_ft += dt
		if _ft >= 1.0 / 15.0:
			for f in _fans: f.a = fposmod(float(f.a) + float(f.w) * _ft, TAU)
			_place_fans()
			_ft = 0.0
	if _lmm:
		_lt += dt
		if _lt >= 0.125:
			_place_sheets(t)
			_lt = 0.0
	if _bmm:
		_figs_t += dt
		if O623.ON and not _figs_go and _figs_t < 0.1: return     # (o623: all standing still, only their waits run)
		dt = _figs_t; _figs_t = 0.0; _figs_go = false
		for i in _figs.size():
			var f: Dictionary = _figs[i]
			if int(f.state) % 2 == 1: _figs_go = true
			f.t = float(f.t) - dt
			match int(f.state):
				0:      # inside
					if float(f.t) <= 0.0: f.state = 1
				1:      # stepping out
					f.out = minf(1.0, float(f.out) + dt / 1.6)
					_place_fig(i)
					if float(f.out) >= 1.0: f.state = 2; f.t = _rng.randf_range(8.0, 30.0) * (1.0 + 0.6 * rec)
				2:      # at the rail
					if float(f.t) <= 0.0: f.state = 3
				3:      # going back in
					f.out = maxf(0.0, float(f.out) - dt / 1.6)
					_place_fig(i)
					if float(f.out) <= 0.0: f.state = 0; f.t = _rng.randf_range(40.0, 160.0) * (1.0 - 0.65 * rec)
