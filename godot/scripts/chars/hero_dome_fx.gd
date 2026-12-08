extends RefCounted
## The dome-suit hero's add-ons that Meshy can't model (2026-12-07): the clear glass dome over the pilot's head, riding
## the "head" bone (the suit's own collar holds it). The pilot's face (eyes, brows, rebreather) is
## painted on the model; the dome adds a glassy sheen and a rim highlight so it reads as a helmet.
##   HeroDomeFx.attach(model_root)   call once, after the model is in the tree (player.gd, cutscene/vesk_actor.gd)
## `--no-dome` to compare.

const CENTER := Vector3(0.0, 1.40, 0.2)   # model space (unscaled glb, metres, +Z = forward)
const RADIUS := 0.235
## clear glass: almost invisible face-on, a bright tinted rim at grazing angles, sharp sun glints
const GLASS := preload("res://scripts/chars/hero_dome_glass.gdshader")

static func attach(model: Node3D) -> Node3D:
	if OS.get_cmdline_user_args().has("--no-dome"): return null
	var sk := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk == null: return null
	var hb := sk.find_bone("head")
	if hb < 0: return null
	var ba := BoneAttachment3D.new(); ba.bone_name = "head"; sk.add_child(ba)
	var rest_head := sk.global_transform * sk.get_bone_global_rest(hb)
	var at := model.global_transform * Transform3D(Basis(), CENTER)
	var holder := Node3D.new(); holder.name = "Dome"; ba.add_child(holder)
	holder.transform = rest_head.affine_inverse() * at
	# the glass: thin, clear, bright fresnel rim; no shadow so the face stays lit
	var g := MeshInstance3D.new(); var sm := SphereMesh.new()
	sm.radius = RADIUS; sm.height = RADIUS * 2.0; sm.radial_segments = 48; sm.rings = 24
	g.mesh = sm; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new(); m.shader = GLASS
	g.material_override = m; holder.add_child(g)
	# scale-proof: the holder's world scale follows the model's, whatever the rig's own units are
	var ws := holder.global_transform.basis.get_scale()
	var want := model.global_transform.basis.get_scale()
	holder.scale = holder.scale * Vector3(want.x / ws.x, want.y / ws.y, want.z / ws.z)
	return holder
