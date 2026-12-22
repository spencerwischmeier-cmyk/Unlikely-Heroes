extends RefCounted
## tkit541 (`--no-tkit541` leaves it out; PC only): Market Terrace is dressed from a handful of shared shapes
## (terrace/tkit.gd), and up close their corners showed: five to twelve-sided pipes, posts, pots, ropes and jars, a
## twelve-sided ball, an eight-sided cone, a gear emblem of boxes on a disc, and six-sided boulders and cliff spikes. The
## same shapes now have smooth outlines, and the rocks are broken into ledges and chips. Same sizes, places, materials.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-tkit541") and preload("res://scripts/device.gd").tier() == "pc"

## A pipe, post or cone from the kit, still a CylinderMesh so passes that look for one find it.
static func smooth(c: CylinderMesh) -> void:
	if ON: c.radial_segments = 12 if c.radial_segments < 6 else (16 if c.radial_segments == 6 else (24 if c.radial_segments < 10 else maxi(36, c.radial_segments)))

static func ball(s: SphereMesh) -> void:
	if ON: s.radial_segments = 28; s.rings = 14

## The gear emblem, 0.34 across the teeth and lying in the XY plane like the old one.
static func gear(old: Mesh) -> Mesh:
	if not ON: return old
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(preload("res://scripts/level/cele533/cele533.gd").cog(0.09, 0.34, 0.09, 8), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	return st.commit()

## A finer copy of a rock: every face split into sixteen, then pushed out into ledges and chipped. Keeps the outline.
static func rock(old: Mesh, spike: bool) -> Mesh:
	if not ON: return old
	var tris := (old as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	for pass_ in 2:
		var more := PackedVector3Array()
		for i in range(0, tris.size(), 3):
			var a := tris[i]; var b := tris[i + 1]; var c := tris[i + 2]
			var ab := (a + b) * 0.5; var bc := (b + c) * 0.5; var ca := (c + a) * 0.5
			more.append_array([a, ab, ca, ab, b, bc, ca, bc, c, ab, bc, ca])
		tris = more
	var n := FastNoiseLite.new(); n.seed = 541; n.frequency = 2.2; n.fractal_octaves = 3
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)      # crisp facets
	for p in tris:
		var side := Vector2(p.x, p.z); var k := n.get_noise_3dv(p)
		var ledge := smoothstep(0.35, 0.65, fposmod((p.y + k * 0.12) * (9.0 if spike else 5.0), 1.0))
		side *= 1.0 + k * 0.22 + (ledge - 0.5) * 0.07
		st.add_vertex(Vector3(side.x, p.y + n.get_noise_3dv(p + Vector3(7, 3, 5)) * 0.05 * (0.0 if p.y > 0.42 else 1.0), side.y))
	st.generate_normals()
	return st.commit()
