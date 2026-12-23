extends RefCounted
## g871 (`--no-g871` = off; PC only): the Dock Plaza up close, from the player's height (manager/g871/report.md).
##   walls    the houses' plaster was the painted sheet-metal picture (panel seams, rivets, scratches): now trowelled plaster.
##   stone    pilasters, wall feet and plinths were deck plates: now cut stone, in courses.
##   close    wall90's close-up layer had 1 cm lumps, so every painted crate and board looked like leather: the same faint
##            blotches from a finer picture. This one is level-wide, wherever wall90 is.
##   goods    the stalls' fruit, hats and sweets hung up to 10 cm over the counter or sat inside their tray: they rest on it.
##   boxes    the flat blocks on the stalls' shelves have a lid and a label, and the produce sacks are cloth.
## Colours stay: each picture has the average of the one it replaces (art/g871_textures.py). No colliders, no new pieces.
const Device := preload("res://scripts/device.gd")
const T := "res://textures/g871/"
const COUNTER := 1.07      # the top of a stall's counter board, and of the trays on it
const TRAY := 1.24
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g871") and Device.tier() == "pc" and not Device.lite()
static var _boxes := {}      # material instance id of the label -> mesh

## a wall material from Mats.surface(): `what` is "plaster" or "limestone"
static func wall(m: StandardMaterial3D, what: String) -> StandardMaterial3D:
	if not ON: return m
	m.albedo_texture = load(T + what + "_albedo.png"); m.normal_texture = load(T + what + "_normal.png")
	m.normal_enabled = true; m.normal_scale = 1.0
	m.roughness_texture = null; m.roughness = 0.88; m.metallic = 0.0
	m.uv1_scale = Vector3.ONE * 0.5
	m.detail_enabled = false
	return m

## wall90's two pictures, or [] when this is off
static func grime() -> Array:
	if not ON: return []
	var a: Texture2D = load(T + "grime_albedo.png"); var n: Texture2D = load(T + "grime_normal.png")
	return [a, n] if a != null and n != null else []

## what a stall sells stands on the counter, or on its tray
static func rest(ball: MeshInstance3D, on_tray: bool) -> void:
	if not ON or ball.mesh == null: return
	ball.position.y = (TRAY if on_tray else COUNTER) - 0.004 - ball.mesh.get_aabb().position.y * ball.scale.y

## a goods box of `size`: the block itself, a lid 1 cm proud, and a label on the front in `label`
static func box(mi: MeshInstance3D, size: Vector3, label: Material) -> void:
	if not ON: return
	var key := label.get_instance_id()
	if not _boxes.has(key):
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var lid := size.y * 0.24
		_block(st, Vector3(size.x - 0.02, size.y - lid, size.z - 0.02), Vector3(0, -lid * 0.5, 0))
		_block(st, Vector3(size.x, lid, size.z), Vector3(0, (size.y - lid) * 0.5, 0))
		var m := st.commit()
		st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_block(st, Vector3(size.x * 0.5, size.y * 0.36, 0.004), Vector3(0, -lid * 0.55, size.z * 0.5 - 0.01))
		st.commit(m)
		_boxes[key] = m
	var own := mi.material_override if mi.material_override else mi.mesh.surface_get_material(0)
	mi.mesh = _boxes[key]; mi.material_override = null
	mi.set_surface_override_material(0, own); mi.set_surface_override_material(1, label)

static func _block(st: SurfaceTool, size: Vector3, at: Vector3) -> void:
	var b := BoxMesh.new(); b.size = size
	st.append_from(b, 0, Transform3D(Basis(), at))
