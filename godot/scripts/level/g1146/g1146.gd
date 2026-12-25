extends RefCounted
## g1146 (PC only): three faults on the enemies up close, each with its own switch.
## `--no-g1146-wings`: the Hornet's wings were cut off its body half way along the blades, so torn pieces of each wing stood still on its
##   shoulders while the rest flapped beside them. The same triangles are split again at the ball joint, and both ends are closed.
## `--no-g1146-sign`: the Crew Chief's name hung in the air in front of the helmet, across its lamp, and read backwards from behind. It
##   is now worn stencil paint on both sides of the helmet.
## `--no-g1146-hub`: the hub panels on the Work Crew's wheel (the Crew Chief's too) were a smeared patch with a stretched white card.
##   They get a round painted disc with a steel ring, bolts and a cog. Pictures only.
## Sizes, outlines at rest, hitboxes and eyes are unchanged. g1146_bake.gd makes the meshes, art/enemies/g1146.py the pictures; they sit
## in models/citizens/looks because web/build.sh already leaves that folder out.
const S501 := preload("res://scripts/level/seam501/seam501.gd")
const DIR := "res://models/citizens/looks/g1146_%s"
const WINGS := ["wing_L", "wing_R"]
static var PC: bool = preload("res://scripts/device.gd").tier() == "pc"
static var WINGS_ON: bool = PC and not OS.get_cmdline_user_args().has("--no-g1146-wings")
static var SIGN_ON: bool = PC and OS.get_cmdline_user_args().has("--g1146-sign")      # manager: held off (it replaces a Label3D; Spencer decides). --g1146-sign shows it
static var HUB_ON: bool = PC and not OS.get_cmdline_user_args().has("--no-g1146-hub")
static var _keep: Array = []      # the meshes stay loaded, or a second level load would bring the old ones back

## the Hornet, before anyone is built (level_skyharbor.gd). A model that no longer matches its baked file is left as imported.
static func warm() -> void:
	if not WINGS_ON or not _keep.is_empty(): return
	var src := wing_meshes()
	for part: String in src:
		if not ResourceLoader.exists(path_of(part)): src.clear(); break
	for part: String in src:
		var baked: ArrayMesh = load(path_of(part))
		if S501.print_of(src[part]) != int(baked.get_meta("print", 0)): src.clear(); break       # all three or none
	for part: String in src:
		_keep.append(src[part]); S501.apply(src[part], load(path_of(part)))
	if _keep.is_empty(): _keep.append(null)
	if OS.get_cmdline_user_args().has("--g1146-log"): print("[g1146] %d of 3 hornet meshes" % src.size())

static func path_of(part: String) -> String: return DIR % ("hornet_%s.res" % part)

static func wing_meshes() -> Dictionary:
	var p := "res://models/hornet.glb"; var out := {}
	if not ResourceLoader.exists(p): return out
	var n := (load(p) as PackedScene).instantiate()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh is ArrayMesh and mi.mesh.get_surface_count() == 1: out[_part(mi)] = mi.mesh
	n.free()
	return out

static func _part(mi: Node) -> String:
	var n := mi
	while n != null:
		if String(n.name) in WINGS: return String(n.name)
		n = n.get_parent()
	return "body"

## g645.gd finish(): the crew's pictures with the new hubs, or "" for g645's own
static func picture(kind: String, which: String) -> String:
	if not HUB_ON or kind != "crew_roller": return ""
	var p := DIR % ("%s_%s.webp" % [kind, which])
	return p if ResourceLoader.exists(p) else ""

## the bent sheets with the Crew Chief's name, or null where the old sign stays
static func sign_mesh() -> Mesh:
	var p := DIR % "chief.res"
	return load(p) if SIGN_ON and S501.ON and ResourceLoader.exists(p) and ResourceLoader.exists(DIR % "chief.webp") else null

static var _paint: StandardMaterial3D
static func paint() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.albedo_texture = load(DIR % "chief.webp"); _paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_paint.roughness = 0.55; _paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _paint

## enemy_chief.gd: the name painted on the helmet; false leaves the old sign
static func paint_name(head: Node3D) -> bool:
	var me := sign_mesh()
	if me == null: return false
	var mi := MeshInstance3D.new(); mi.name = "ChiefName"; mi.mesh = me; mi.material_override = paint()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(mi)
	return true
