extends RefCounted
## face538 (`--no-face538` leaves it out; PC only): Gizmart's face was a sharp black box with cornered pills stuck on it.
## It is now a screen: a rounded frame, a dark tube behind and a bulging pane of glass in front with faint scan lines, and
## the eyes and grin are smooth. Same size, place, colours, faces and timing (chars/gizmart_actor.gd still moves them).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-face538") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const W := 0.9
const H := 0.5
const R := 0.09
static var _back: Mesh
static var _frame: Mesh
static var _glass: Mesh

static func screen(scr: MeshInstance3D) -> void:
	if not ON: return
	if _back == null:
		_back = _pane(W, H, 0.0, 1); _glass = _pane(W, H, 0.035, 10)
		var st := J535._tool(); var line := _outline(W, H, R, 8); var n := line.size()
		var prof := [Vector2(-0.012, 0.0), Vector2(-0.012, 0.045), Vector2(0.004, 0.062), Vector2(0.03, 0.062), Vector2(0.045, 0.045), Vector2(0.045, -0.02)]     # out from the glass's edge, forward
		for i in n:
			var a: Array = line[i]; var b: Array = line[(i + 1) % n]
			for k in prof.size() - 1:
				var p: Vector2 = prof[k]; var q: Vector2 = prof[k + 1]; var d := q - p; var up := Vector2(-d.y, d.x).normalized()      # away from the glass and to the front
				var c := [_at(a, p), _at(b, p), _at(b, q), _at(a, q)]; var na := Vector3(a[1].x * up.x, a[1].y * up.x, up.y); var nb := Vector3(b[1].x * up.x, b[1].y * up.x, up.y)
				var ns := [na, nb, nb, na]; var flip := ((c[1] - c[0]) as Vector3).cross(c[2] - c[0]).dot(na + nb) > 0.0
				for j in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]): st.set_normal((ns[j] as Vector3).normalized()); st.set_uv(Vector2.ZERO); st.add_vertex(c[j])
		st.index(); _frame = st.commit()
	scr.mesh = _back
	var f := StandardMaterial3D.new(); f.albedo_color = Color(0.13, 0.15, 0.16); f.roughness = 0.38; f.metallic = 0.4
	var fr := J535._mesh(scr, _frame, f); fr.position.z = 0.0
	var g := ShaderMaterial.new(); g.shader = preload("res://shaders/face538.gdshader")
	var gl := J535._mesh(scr, _glass, g); gl.position.z = 0.03; gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func pill(cm: CapsuleMesh) -> void:
	if ON: cm.radial_segments = 28; cm.rings = 8

static func _at(p: Array, q: Vector2) -> Vector3: return Vector3(p[0].x + p[1].x * q.x, p[0].y + p[1].y * q.x, q.y)

## A rounded rectangle as [point, outward] pairs.
static func _outline(w: float, h: float, r: float, steps: int) -> Array:
	var out := []
	for c in 4:
		var mid := Vector2((w * 0.5 - r) * (1 if c in [0, 3] else -1), (h * 0.5 - r) * (1 if c < 2 else -1))
		for i in steps + 1:
			var a := PI * 0.5 * (c + float(i) / steps); var d := Vector2(cos(a), sin(a)); out.append([mid + d * r, d])
	return out

## The rounded rectangle filled in, bulging `bulge` toward the front.
static func _pane(w: float, h: float, bulge: float, rings: int) -> Mesh:
	var st := J535._tool(); var line := _outline(w, h, R, 8); var n := line.size()
	var put := func(p: Vector2) -> void:
		var x := p.x / (w * 0.5); var y := p.y / (h * 0.5); var z := bulge * (1.0 - x * x) * (1.0 - y * y)
		st.set_normal(Vector3(2.0 * bulge * x * (1.0 - y * y) / (w * 0.5), 2.0 * bulge * y * (1.0 - x * x) / (h * 0.5), 1.0).normalized()); st.set_uv(Vector2(x, -y) * 0.5 + Vector2(0.5, 0.5)); st.add_vertex(Vector3(p.x, p.y, z))
	for i in n:
		var a: Vector2 = line[i][0]; var b: Vector2 = line[(i + 1) % n][0]
		for k in rings:
			var u := float(k) / rings; var v := float(k + 1) / rings
			for p in [a * u, b * v, a * v, a * u, b * u, b * v]: put.call(p)
	st.index(); return st.commit()
