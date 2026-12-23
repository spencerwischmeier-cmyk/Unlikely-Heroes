extends RefCounted
## gond527 (`--no-gond527` = off; PC only, nothing changes on phones or the web): the bodies of the two cable gondolas
## (models/chaos/gondola.glb). They were one smooth yellow box and a plain dark lid. The surface now carries what a cabin has: rubber
## round the windows, a sliding door on both long sides, panel seams with rivets, a bumper strip, a ribbed roof, and wear where it
## would be. Same meshes, places, motion and colour. Called from cab514.gd node(), which both gondolas already go through.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-gond527")
static var _mats := {}

static func node(root: Node) -> void:
	if root == null or not ON or Device.tier() != "pc" or Device.lite(): return
	for k in [["cabin", 0.0], ["roof", 1.0]]:
		var mi := root.find_child(k[0], true, false) as MeshInstance3D
		if mi == null: continue
		if not _mats.has(k[0]):
			var m := ShaderMaterial.new(); m.shader = preload("res://scripts/level/gond527/gond527.gdshader")
			m.set_shader_parameter("roof", k[1]); m.set_shader_parameter("belly", 1.0 if preload("res://scripts/level/g874/g874.gd").ON else 0.0)
			_mats[k[0]] = m
		mi.material_override = _mats[k[0]]
