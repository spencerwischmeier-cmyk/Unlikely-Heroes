extends RefCounted
## hornet456 (`--no-hornet456`, PC only): Tin Hornets read against the bright sky and the sun.
## The hornet's shot tell, a thin red aim line from the hornet to Vesk, had two problems:
##   - it was drawn with Basis.scaled() (world-axis scale, see scaled453), so a level-ish line, which is most of them,
##     came out as a short stub hanging off the hornet, pointing down, not a line to Vesk;
##   - it is additive red: on pale sky additive light adds almost nothing, so even the stub barely showed.
## aim(): the line runs hornet to target (scaled_local), and a dark ink line rides under it (a child, so it shows and
## hides with it), as wide again, so the red keeps an edge on bright sky. Colours, timing and aim are the hornet's own.
## (Paint/rim findings: see the hornet456 report.)
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-hornet456")
static var PC := not Device.phone()
const INK_W := 2.6
static var DBG := OS.get_cmdline_user_args().has("--hornet456-dbg")
static var _dbg_n := 0

static func aim(h: Node3D, line: MeshInstance3D, mat: StandardMaterial3D, from: Vector3, d: Vector3, l: float, charge: float) -> void:
	var w := 1.0 + charge * 1.5
	var q := Basis(Quaternion(Vector3.UP, d / l))
	if not (ON and PC):
		line.global_transform = Transform3D(q.scaled(Vector3(w, l, w)), from + d * 0.5); return
	line.global_transform = Transform3D(q.scaled_local(Vector3(w, l, w)), from + d * 0.5)
	var ink: MeshInstance3D = line.get_node_or_null("Ink456")
	if ink == null:
		ink = MeshInstance3D.new(); ink.name = "Ink456"; ink.mesh = line.mesh
		var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.render_priority = -1
		ink.material_override = m; ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ink.scale = Vector3(INK_W, 1.0, INK_W)
		line.add_child(ink)
	if DBG and _dbg_n < 6 and charge > 0.5:
		_dbg_n += 1
		print("[hornet456] aim line drawn %.2f m for a %.2f m lane, end %.2f m from Vesk's mark, ink %s" % [line.global_transform.basis.y.length(), l, (line.global_transform.origin + line.global_transform.basis.y * 0.5).distance_to(from + d), str(ink.is_visible_in_tree())])
	(ink.material_override as StandardMaterial3D).albedo_color = Color(0.06, 0.02, 0.03, clampf(mat.albedo_color.a * 0.75, 0.0, 0.65))
