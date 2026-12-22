extends RefCounted
## g643 (`--no-g643` = as before; PC only): the freight gantries' dark sign board ended exactly where the light strip round it does,
## on top and on the underside, which you run under: two paints in one plane, which crawled with stripes as the camera moved.
## The board now ends 2.5 mm short of it. The sign's face, the strip and all else stay. Found with g643_check.py.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g643") and preload("res://scripts/device.gd").tier() == "pc"
const T600 := preload("res://scripts/level/tram600/tram600.gd")
const BOARD := 3; const LOW := 4.95; const HIGH := 6.45; const SINK := 0.0025
static var _made: ArrayMesh

static func shape(path: String, old: ArrayMesh) -> ArrayMesh:
	if not ON or old == null or path.get_file().get_basename() != "rt_sign_gantry" or old.get_surface_count() != 7: return old
	if _made != null: return _made
	var out := ArrayMesh.new(); var n := 0
	for i in old.get_surface_count():
		var a := old.surface_get_arrays(i)
		if i == BOARD:
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for k in v.size():
				if absf(v[k].y - LOW) < 0.001: v[k].y += SINK; n += 1
				elif absf(v[k].y - HIGH) < 0.001: v[k].y -= SINK; n += 1
			a[Mesh.ARRAY_VERTEX] = v
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(i, old.surface_get_material(i)); out.surface_set_name(i, old.surface_get_name(i))
	if n == 0: return old
	T600._shadows(old, out)
	_made = out
	return out
