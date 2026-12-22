extends RefCounted
## guard609 (PC only, `--no-guard609` leaves it out): the two guard booths Vesk walks past, Checkpoint 7 on the freight
## approach (areas/w_routes.gd) and the Crane Yard gate (areas/yard.gd). They were a bare box, a slab for a roof and sheets
## of glass stuck on the outside. Now: panelled walls with corner posts and a skirting, real window openings with frames,
## sill and a desk to look in at, a door, a roof with an eave, seams and a downpipe. Same places, sizes, colours, colliders,
## signs, punch clock and light; the lit booth gets a tube under its ceiling where its light hangs.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-guard609") and preload("res://scripts/device.gd").tier() == "pc"
const D505 := preload("res://scripts/level/debris505/debris505.gd")
const YK := preload("res://scripts/level/yard/yard_kit.gd")
const T := 0.1                 # wall thickness

static var _st := {}           # the tools of the booth being built: paint, dark, trim, glow
static var _glass: StandardMaterial3D

## `body` (the walls' box, its collider hangs under it), `roof`, `panes` (the glass sheets, each outside its wall), all
## under one parent and unrotated. `door`: the outward direction of the door's wall. `lit`: a lamp burns inside.
static func dress(body: MeshInstance3D, roof: MeshInstance3D, panes: Array, door: Vector3, lit := false) -> void:
	if not ON: return
	var h: Vector3 = (body.mesh as BoxMesh).size * 0.5; var r: Vector3 = (roof.mesh as BoxMesh).size
	_st = {}
	for k in ["paint", "dark", "trim", "glow", "roof"]: _st[k] = _tool()
	for n: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var hw := (h.z if absf(n.x) > 0.5 else h.x) - T; var out := h.x if absf(n.x) > 0.5 else h.z
		var b := Basis(Vector3.UP.cross(n), Vector3.UP, n)      # x along the wall, y up, z outward
		var pane: MeshInstance3D = null
		for p: MeshInstance3D in panes: if (p.position - body.position).dot(n) > out - 0.2: pane = p
		if pane: _window_wall(b, hw, h.y, out, pane, body)
		else: _plain_wall(b, hw, h.y, out, n.is_equal_approx(door))
		_box("dark", b, Vector3(hw * 2.0 + T * 2.0 + 0.05, 0.14, 0.03), Vector3(0, -h.y + 0.07, out + 0.012))
		_box("dark", b, Vector3(hw * 2.0, 0.06, 0.025), Vector3(0, h.y - 0.09, out + 0.008))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]: _box("paint", Basis.IDENTITY, Vector3(0.13, h.y * 2.0, 0.13), Vector3(sx * (h.x - 0.05), 0, sz * (h.z - 0.05)), 0.02)
	_inside(h, lit)
	_roof(r, h, body, roof)
	body.mesh = _st.paint.commit()
	var root := Node3D.new(); root.name = "Guard609"; root.position = body.position; body.get_parent().add_child(root)
	_part(root, "dark", YK.mat("dark")); _part(root, "trim", YK.mat("steel") if roof.material_override == YK.mat("dark") else roof.material_override)
	if lit: _part(root, "glow", YK.mat("glow_white")).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_st = {}

static func _plain_wall(b: Basis, hw: float, hy: float, out: float, door: bool) -> void:
	_box("paint", b, Vector3(hw * 2.0, hy * 2.0, T), Vector3(0, 0, out - T * 0.5), 0.0)
	var n := maxi(2, roundi(hw * 2.0 / 0.62))
	for i in range(1, n):
		var x := -hw + hw * 2.0 * i / n
		if door and absf(x) < 0.56: continue
		_box("paint", b, Vector3(0.05, hy * 2.0 - 0.3, 0.02), Vector3(x, 0.02, out + 0.008), 0.006)
	if not door: return
	var y0 := -hy + 0.1; var dh := 2.0
	for s in [-1.0, 1.0]: _box("dark", b, Vector3(0.07, dh + 0.07, 0.07), Vector3(s * 0.465, y0 + dh * 0.5 + 0.035, out + 0.02))
	_box("dark", b, Vector3(1.0, 0.07, 0.09), Vector3(0, y0 + dh + 0.035, out + 0.03))
	_box("dark", b, Vector3(1.1, 0.1, 0.3), Vector3(0, -hy + 0.05, out + 0.14), 0.015)      # step
	_box("trim", b, Vector3(0.86, dh, 0.045), Vector3(0, y0 + dh * 0.5, out + 0.012))
	for k in [[0.52, 0.62], [1.05, 0.28]]:      # pressed panels
		_box("trim", b, Vector3(0.62, k[1], 0.02), Vector3(0, y0 + k[0], out + 0.036), 0.009)
	_box("dark", b, Vector3(0.52, 0.5, 0.02), Vector3(0, y0 + 1.6, out + 0.034))            # a small dark pane
	for s in [-1.0, 1.0]: _box("trim", b, Vector3(0.03, 0.56, 0.035), Vector3(s * 0.265, y0 + 1.6, out + 0.04), 0.006)
	for s in [-1.0, 1.0]: _box("trim", b, Vector3(0.56, 0.03, 0.035), Vector3(0, y0 + 1.6 + s * 0.265, out + 0.04), 0.006)
	_box("dark", b, Vector3(0.8, 0.16, 0.012), Vector3(0, y0 + 0.11, out + 0.04), 0.003)    # kick plate
	_box("dark", b, Vector3(0.04, 0.17, 0.02), Vector3(0.35, y0 + 1.02, out + 0.043))       # lock plate and lever
	_box("dark", b, Vector3(0.14, 0.03, 0.03), Vector3(0.31, y0 + 1.05, out + 0.085), 0.01)
	for y in [0.25, 1.0, 1.75]: _box("dark", b, Vector3(0.05, 0.12, 0.05), Vector3(-0.44, y0 + y, out + 0.045), 0.015)

static func _window_wall(b: Basis, hw: float, hy: float, out: float, pane: MeshInstance3D, body: MeshInstance3D) -> void:
	var c := (pane.position - body.position) * b; var sz: Vector3 = (pane.mesh as BoxMesh).size
	var w := minf(maxf(sz.x, sz.z), hw * 2.0 - 0.3); var hh := sz.y * 0.5; var y0 := c.y - hh; var y1 := c.y + hh; var z := out - T * 0.5
	_box("paint", b, Vector3(hw * 2.0, y0 + hy, T), Vector3(0, (y0 - hy) * 0.5, z), 0.0)
	_box("paint", b, Vector3(hw * 2.0, hy - y1, T), Vector3(0, (y1 + hy) * 0.5, z), 0.0)
	var side := hw - w * 0.5
	for s in [-1.0, 1.0]: _box("paint", b, Vector3(side, hh * 2.0, T), Vector3(s * (hw - side * 0.5), c.y, z), 0.0)
	var n := maxi(2, roundi(hw * 2.0 / 0.62))
	for i in range(1, n): _box("paint", b, Vector3(0.05, y0 + hy - 0.32, 0.02), Vector3(-hw + hw * 2.0 * i / n, (y0 - hy) * 0.5, out + 0.008), 0.006)
	for s in [-1.0, 1.0]: _box("dark", b, Vector3(0.06, hh * 2.0 + 0.06, T + 0.05), Vector3(s * w * 0.5, c.y, z))
	_box("dark", b, Vector3(w + 0.06, 0.06, T + 0.05), Vector3(0, y1, z))
	_box("dark", b, Vector3(w + 0.18, 0.05, T + 0.16), Vector3(0, y0, z + 0.04), 0.012)      # sill
	for i in range(1, 3): _box("dark", b, Vector3(0.035, hh * 2.0, 0.05), Vector3(w * (i / 3.0 - 0.5), c.y, z), 0.008)
	if _glass == null:
		_glass = StandardMaterial3D.new(); _glass.albedo_color = Color(0.62, 0.74, 0.78, 0.2); _glass.roughness = 0.06
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _glass.metallic_specular = 0.8; _glass.resource_name = "guard609_glass"
	var g := BoxMesh.new(); g.size = Vector3(w, hh * 2.0, 0.012); pane.mesh = g; pane.material_override = _glass
	pane.transform = Transform3D(b, body.position + b * Vector3(0, c.y, z)); pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# what one sees through it: a desk along the wall, a switched-off screen, papers, a mug
	var d := out - T - 0.3; var top := minf(y0 - 0.06, -hy + 1.0)
	_box("trim", b, Vector3(minf(w, hw * 2.0 - 0.7), 0.04, 0.46), Vector3(0, top, d))
	for s in [-1.0, 1.0]: _box("dark", b, Vector3(0.05, top + hy, 0.4), Vector3(s * (minf(w, hw * 2.0 - 0.7) * 0.5 - 0.06), (top - hy) * 0.5, d))
	_box("dark", b, Vector3(0.46, 0.32, 0.04), Vector3(w * 0.22, top + 0.27, d - 0.05), 0.012); _box("dark", b, Vector3(0.08, 0.14, 0.08), Vector3(w * 0.22, top + 0.08, d - 0.07))
	_box("paint", b, Vector3(0.22, 0.012, 0.3), Vector3(-w * 0.12, top + 0.027, d), 0.003)
	_box("paint", b, Vector3(0.075, 0.09, 0.075), Vector3(-w * 0.32, top + 0.066, d - 0.04), 0.03)

static func _inside(h: Vector3, lit: bool) -> void:
	_box("dark", Basis.IDENTITY, Vector3(h.x * 2.0 - T, 0.05, h.z * 2.0 - T), Vector3(0, -h.y + 0.03, 0), 0.0)
	# a stool
	_box("trim", Basis.IDENTITY, Vector3(0.38, 0.07, 0.38), Vector3(-0.1, -h.y + 0.62, 0.05), 0.03); _box("dark", Basis.IDENTITY, Vector3(0.07, 0.58, 0.07), Vector3(-0.1, -h.y + 0.31, 0.05))
	if lit:
		_box("dark", Basis.IDENTITY, Vector3(0.9, 0.05, 0.14), Vector3(0, h.y - 0.1, 0)); _box("glow", Basis.IDENTITY, Vector3(0.8, 0.04, 0.07), Vector3(0, h.y - 0.14, 0), 0.015)

static func _roof(r: Vector3, h: Vector3, body: MeshInstance3D, roof: MeshInstance3D) -> void:
	var I := Basis.IDENTITY
	_box("roof", I, Vector3(r.x, r.y * 0.55, r.z), Vector3(0, -r.y * 0.225, 0), 0.03)
	_box("roof", I, Vector3(r.x - 0.16, r.y * 0.45, r.z - 0.16), Vector3(0, r.y * 0.275 - 0.004, 0), 0.05)
	var n := maxi(3, roundi(r.x / 0.6))
	for i in range(1, n): _box("roof", I, Vector3(0.04, 0.035, r.z - 0.24), Vector3(-r.x * 0.5 + r.x * i / n, r.y * 0.5 + 0.01, 0), 0.01)
	# drip edge under the eave and a downpipe at one corner
	var y := roof.position.y - body.position.y - r.y * 0.5
	for s in [-1.0, 1.0]:
		_box("dark", I, Vector3(r.x - 0.03, 0.04, 0.03), Vector3(0, y - 0.01, s * (r.z * 0.5 - 0.03))); _box("dark", I, Vector3(0.03, 0.04, r.z - 0.03), Vector3(s * (r.x * 0.5 - 0.03), y - 0.01, 0))
	_box("dark", I, Vector3(0.07, h.y * 2.0 - 0.2, 0.07), Vector3(-h.x - 0.05, -0.05, -h.z + 0.16), 0.025)
	for k in [-0.55, 0.45]: _box("dark", I, Vector3(0.04, 0.05, 0.13), Vector3(-h.x - 0.03, h.y * k, -h.z + 0.16), 0.01)
	roof.mesh = _st.roof.commit()

static func _box(k: String, b: Basis, size: Vector3, at: Vector3, bev := 0.008) -> void:
	var one := _tool()
	if bev > 0.0: D505._add_box(one, size, Transform3D.IDENTITY, bev); one.index()
	else: var m := BoxMesh.new(); m.size = size; one.append_from(m, 0, Transform3D.IDENTITY)
	(_st[k] as SurfaceTool).append_from(one.commit(), 0, Transform3D(b, b * at))

static func _tool() -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); return st

static func _part(root: Node3D, k: String, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = (_st[k] as SurfaceTool).commit(); mi.material_override = m; root.add_child(mi); return mi
