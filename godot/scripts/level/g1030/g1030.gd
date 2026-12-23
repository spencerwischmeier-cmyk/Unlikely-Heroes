extends RefCounted
## g1030 (`--no-g1030` = off, PC only): the Crane Bot arena up close, worst 5 spots. Looks only: same places, no collider touched.
##   - lid()    each cover block's glowing lip is a full slab under the block's top. The block is hidden behind scrap bales, so the slab
##              lay on them as a flat glowing sheet with lumps poking through. Now only its rim is left, as the lip looks from the side
##   - ring()   the stage ring's stripes ran straight across the world, so on two sides they lay along the ring: now they lean round it
##   - tex()    the glowing cracks were even orange tubes with blunt ends: now ragged, hot in the middle, with stretches gone cold
##   - MARK_Z   the small dashed ring was painted across the big one: it lies just outside it now
##   - seam()   the slag line along the back edge burnt out to a flat yellow bar: now a ragged hot line between dark crust
## textures/g1030 is drawn from g745's crack pictures (same paths).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g1030") and preload("res://scripts/device.gd").tier() == "pc"
const MARK_Z := 9.3          # the small ring's middle, from the arena's (was 6.0)
const RIM := 0.1             # metres of lip left at each side
static var _seam: ShaderMaterial

static func on() -> bool:
	return ON and not preload("res://scripts/device.gd").lite()

static func tex(key: String) -> Texture2D:
	return load("res://textures/g1030/%s.png" % key) if on() else null

static func seam() -> ShaderMaterial:
	if _seam == null: _seam = ShaderMaterial.new(); _seam.shader = load("res://scripts/level/g1030/seam.gdshader"); _seam.resource_name = "g1030_seam"
	return _seam

## `lip`: the glowing slab of a hidden cover block (yard501.lip_of), or null
static func lid(lip: MeshInstance3D) -> void:
	if not on() or lip == null or not lip.mesh is BoxMesh: return
	var s: Vector3 = (lip.mesh as BoxMesh).size
	var st := SurfaceTool.new()
	for k in 4:
		var b := BoxMesh.new(); var along := k < 2; var sgn := -1.0 if k % 2 == 0 else 1.0
		b.size = Vector3(s.x, s.y, RIM) if along else Vector3(RIM, s.y, s.z - RIM * 2.0)
		st.append_from(b, 0, Transform3D(Basis(), Vector3(0, 0, sgn * (s.z - RIM) * 0.5) if along else Vector3(sgn * (s.x - RIM) * 0.5, 0, 0)))
	lip.mesh = st.commit()

## `ring`: the flattened torus on the stage, after arena_look gave it its worn paint
static func ring(ring_: MeshInstance3D) -> void:
	if not on() or ring_ == null or not ring_.material_override is ShaderMaterial: return
	var m: ShaderMaterial = ring_.material_override.duplicate()
	var p := ring_.global_position
	m.set_shader_parameter("round_at", Vector3(p.x, p.z, 44.0))      # 44 stripes: 0.7 m each, as on the straight edges
	ring_.material_override = m
