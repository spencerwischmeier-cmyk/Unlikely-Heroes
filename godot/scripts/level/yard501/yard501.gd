extends RefCounted
## yard501 (`--no-yard501` = off): bare or broken-looking pieces up close in the Junkyard, the freight checkpoint and
## Container Row. No new props, colliders untouched. Dev stills and pickers: yard501_shots.gd.
##  - DECKS   plat173's textured tops for the eight floating ledges and pads were added before the Spread pass moved the
##            areas apart (areas.gd only calls "w_/x_/y_/zz_/zzz_" files late, a longer row of z's builds early). The plain
##            boxes moved and were hidden, their new tops stayed behind at the old coordinates: Vesk stood on the
##            glowing lip slab alone, and the lost decks hung elsewhere with nothing to stand on. home() puts each one back.
##  - LIPS    a block()'s glowing lip is a full slab just under the block's top. When a camera pass hid the block near the
##            lens, the slab stayed as a flat glowing sheet. lens_hide.gd now hides and shows the two together.
##  - TARPS   (PC) the junkyard tarps were a dome on a 12-sided drum. drape() is one cloth with a boxy top, folds that
##            deepen towards an uneven hem and some dirt at the bottom. Same size, colour and wind (life147).
##  - BOOTH   (PC) the checkpoint booth was a yellow box with see-through yellow glass. It gets a dark pane behind the
##            glass, a window frame, a door, a skirting, corner posts and wall seams, all within 6 cm of its walls.
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-yard501")
static func pc() -> bool: return ON and Device.tier() == "pc" and not Device.lite()

# ---------------------------------------------------------------- lips
static var _lips := {}   # block instance id -> lip instance id (ids, never nodes: see save397)

static func lip(block: Node, lip_: Node) -> void:
	if ON: _lips[block.get_instance_id()] = lip_.get_instance_id()

static func lips_reset() -> void: _lips.clear()

## the glowing lip of a block, or null
static func lip_of(m: Node) -> VisualInstance3D:
	var id: int = _lips.get(m.get_instance_id(), 0)
	return instance_from_id(id) as VisualInstance3D if id != 0 and is_instance_id_valid(id) else null

# ---------------------------------------------------------------- decks
## the new top `sl` belongs next to the box it stands in for
static func home(sl: Node3D, box: Node3D) -> bool:
	if not ON or sl.get_parent() == box.get_parent(): return false
	sl.reparent(box.get_parent(), false)
	sl.reset_physics_interpolation()
	return true

# ---------------------------------------------------------------- tarps
const SEG := 72
const RINGS := 14
## one cloth thrown over a lump of junk of `size` (junk_kit.tarp), feet at y 0
static func drape(size: Vector3) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = hash(size)
	var folds: Array = []   # [angle, half width, depth]
	var a := rng.randf() * 0.3
	while a < TAU - 0.15:
		folds.append([a, rng.randf_range(0.13, 0.2), rng.randf_range(0.45, 1.0)])
		a += rng.randf_range(0.42, 0.78)
	var lumps: Array = []
	for i in 3: lumps.append([Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.15, 0.55), rng.randf_range(0.07, 0.13)])
	var tone := rng.randf() * TAU
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0)
	for r in RINGS + 1:
		var t := float(r) / RINGS   # 0 = the middle of the top, 1 = the hem
		for s in SEG:
			var ang := s * TAU / SEG
			var dir := Vector2(cos(ang), sin(ang))
			var boxy := 1.0 / pow(pow(absf(dir.x), 3.4) + pow(absf(dir.y), 3.4), 1.0 / 3.4)   # a rounded box from above
			var out: float; var y: float; var side := 0.0
			if t < 0.45:                                      # the top: slumped, a few lumps under it
				var u := t / 0.45
				out = 0.43 * u
				y = 1.24 - 0.2 * u * u
				for l in lumps: y += float(l[1]) * exp(-(dir * u - (l[0] as Vector2)).length_squared() * 14.0)
			else:                                             # over the shoulder and down to the ground
				side = (t - 0.45) / 0.55
				out = 0.43 + 0.075 * sin(minf(side * 3.0, 1.0) * PI * 0.5) + 0.035 * side * side
				y = lerpf(1.04, 0.0, pow(side, 1.35))
			var f := 0.0
			for q in folds:
				var d := absf(angle_difference(ang, float(q[0]))) / float(q[1])
				if d < 1.0: f += float(q[2]) * (0.5 + 0.5 * cos(d * PI))
			out -= 0.055 * f * smoothstep(0.1, 1.0, side)
			if side > 0.0: y = maxf(y + (0.03 * f + 0.02 * sin(ang * 3.0 + tone)) * smoothstep(0.7, 1.0, side), 0.004)
			st.add_vertex(Vector3(dir.x * boxy * out * size.x, y * size.y, dir.y * boxy * out * size.z))
	for r in RINGS:
		for s in SEG:
			var a0 := r * SEG + s; var a1 := r * SEG + (s + 1) % SEG; var b0 := a0 + SEG; var b1 := a1 + SEG
			for i in [a0, b1, a1, a0, b0, b1]: st.add_index(i)   # clockwise from outside
	st.generate_normals()
	return st.commit()

## vertex colour: the cloth's own, dirtier over the bottom 25 cm
static func drape_col(c: Color, above: float) -> Color:
	return c.lerp(c * Color(0.42, 0.36, 0.32), 0.75 * (1.0 - smoothstep(0.0, 0.25, above)))
