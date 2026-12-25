extends RefCounted
## heap518: the kit's junk piles and scrap heaps are made of scrap (PC tier only; `--no-heap518` = as before).
## They were a smooth clay-like mound with plain coloured cubes on it. The mound stays inside as the dark core, and the
## Junkyard's own bevelled scrap (plates, beams, drums, gears, pipes, tyres; models/junkyard/scrap_hd.glb) lies on it like
## shingles, in the colours the cubes had. Same place, footprint, height and colliders.
## Each kind is baked once into one mesh with three or four surfaces (it had eight or twelve) and its own detail levels.
const Device := preload("res://scripts/device.gd")
const JK := preload("res://scripts/level/junkyard/junk_kit.gd")

const BRASS := Color(0.85, 0.62, 0.24)
const BLUE := Color(0.32, 0.5, 0.7)
const PAINTS := [JK.RUST, JK.RUST, JK.GUN, JK.GUN, JK.TEAL, JK.CREAM, JK.RED, JK.ORANGE, BLUE]
## radius and height of the slope the pieces lie on, and how many of each piece, big ones first
const KINDS := {
	"scrap_heap": { r = 2.4, h = 2.0, seed = 5181, glow = 10, n = { block = 6, plate = 34, tire = 2, drum = 2, beam = 11, pipe = 5, gear = 3 } },
	"junk_pile": { r = 1.42, h = 1.15, seed = 5182, glow = -1, n = { block = 4, plate = 24, tire = 1, drum = 1, beam = 6, pipe = 3, gear = 2 } },
}

static var ON := not OS.get_cmdline_user_args().has("--no-heap518")
static var _made := {}

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite() and JK.hd_on()

## called by Kit.place with the model it just made
static func dress(prop: String, model: Node) -> void:
	if not KINDS.has(prop) or not on(): return
	var body := model.find_child(prop + "_body", true, false) as MeshInstance3D
	if body == null or body.mesh == null: return
	if not _made.has(prop): _made[prop] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("h518 " + prop, _bake.bind(KINDS[prop], body.mesh), [JK.mat("dark"), _paint(), JK.mat("rubber")] + preload("res://scripts/level/load614/load614_mesh.gd").mats(body.mesh))   # load614: kept on disk
	if _made[prop] != null: body.mesh = _made[prop]

static func _bake(k: Dictionary, old: Mesh) -> Mesh:
	if JK.mesh("plate") is PrimitiveMesh: return null     # the bevelled pieces are missing: keep the model
	var rng := RandomNumberGenerator.new(); rng.seed = k.seed
	var scrap := SurfaceTool.new(); scrap.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rubber := SurfaceTool.new(); rubber.begin(Mesh.PRIMITIVE_TRIANGLES)
	var core := SurfaceTool.new(); core.begin(Mesh.PRIMITIVE_TRIANGLES)
	core.append_from(old, 0, Transform3D(Basis.from_scale(Vector3(0.74, 0.68, 0.74)), Vector3.ZERO))
	var turn := 0.0
	for kind: String in k.n:
		var many: int = k.n[kind]
		for i in many:
			turn += 2.39996                                # the golden angle: no two neighbours, no bald side
			var u := sqrt((i + rng.randf_range(0.2, 0.8)) / many)
			var a := turn + rng.randf_range(-0.3, 0.3)
			var col: Color = PAINTS[rng.randi() % PAINTS.size()] * rng.randf_range(0.95, 1.2); col.a = 1.0
			var xf := _lay(k, u, a, rng)
			var big: float = k.r / 2.2
			match kind:
				"plate": xf.basis = xf.basis.scaled_local(Vector3(rng.randf_range(0.6, 1.25), 1.0, rng.randf_range(0.5, 1.0)) * lerpf(1.0, big, 0.7))
				"block": xf.basis = xf.basis.scaled_local(Vector3(rng.randf_range(0.5, 0.85), rng.randf_range(0.35, 0.6), rng.randf_range(0.5, 0.85)) * lerpf(1.0, big, 0.7))
				"beam":
					xf.basis = xf.basis * Basis.from_euler(Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, 0))
					xf.basis = xf.basis.scaled_local(Vector3(0.8, 0.8, rng.randf_range(0.9, 1.9) * big))
				"pipe":
					xf.basis = xf.basis * Basis.from_euler(Vector3(PI * 0.5 + rng.randf_range(-0.4, 0.2), rng.randf() * TAU, 0), EULER_ORDER_YXZ)
					var w := rng.randf_range(0.14, 0.24)
					xf.basis = xf.basis.scaled_local(Vector3(w, rng.randf_range(0.8, 1.4) * big, w))
				"drum": xf.basis = (xf.basis * Basis.from_euler(Vector3(PI * 0.5, 0, rng.randf_range(-0.5, 0.5)))).scaled_local(Vector3.ONE * 0.85)
				"gear":
					xf.origin += xf.basis.y * 0.08
					xf.basis = xf.basis.scaled_local(Vector3.ONE * rng.randf_range(0.6, 0.95)); col = BRASS
				"tire": xf.origin += xf.basis.y * 0.08
			var src := JK.mesh(kind)
			if kind == "tire":
				rubber.append_from(src, 0, xf)
				scrap.append_from(_tinted(src, 1, JK.GUN), 0, xf)
			else:
				scrap.append_from(_tinted(src, 0, col), 0, xf)
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, core.commit_to_arrays(), [], {}, JK.mat("dark"), "core")
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, scrap.commit_to_arrays(), [], {}, _paint(), "scrap")
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, rubber.commit_to_arrays(), [], {}, JK.mat("rubber"), "rubber")
	im.generate_lods(60.0, 0.0, [])
	var out := im.get_mesh()
	if k.glow >= 0 and k.glow < old.get_surface_count():      # the heap's little lamp, as it was
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, old.surface_get_arrays(k.glow))
		out.surface_set_material(out.get_surface_count() - 1, old.surface_get_material(k.glow))
	return out

## the Junkyard's scrap surface with less rust, so the paint colours show
static func _paint() -> Material:
	if not _made.has("_paint"): _made["_paint"] = JK.G1140.scrap(JK.scrap_shader_mat(0.45, 0.85))
	return _made["_paint"]

## a spot on the slope (u 0 top .. 1 foot, a round it), with y pointing out of the slope and a loose tilt
static func _lay(k: Dictionary, u: float, a: float, rng: RandomNumberGenerator) -> Transform3D:
	var out := Vector3(cos(a), 0, sin(a))
	var p: Vector3 = out * u * k.r * 0.92 + Vector3.UP * (k.h * (1.0 - pow(u, 1.35)) * 0.92 + 0.08)
	var slope := atan2(k.h * 1.35 * pow(maxf(u, 0.05), 0.35), k.r)
	var b := Basis(out.cross(Vector3.UP), -slope)
	b = b * Basis.from_euler(Vector3(rng.randf_range(-0.28, 0.28), rng.randf() * TAU, rng.randf_range(-0.28, 0.28)))
	return Transform3D(b, p)

## one piece with its paint in the vertex colours (the scrap shader reads its paint there)
static func _tinted(src: Mesh, s: int, col: Color) -> ArrayMesh:
	var arr := src.surface_get_arrays(s)
	var c := PackedColorArray(); c.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()); c.fill(col)
	arr[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
