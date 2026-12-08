extends RefCounted
## The dome-suit hero's add-ons that Meshy can't model (2026-12-07): the clear glass dome over the pilot's head and the
## brass collar ring it sits in, both riding the "head"/"chest" bones. The pilot's face (eyes, brows, rebreather) is
## painted on the model; the dome adds a glassy sheen and a rim highlight so it reads as a helmet.
##   HeroDomeFx.attach(model_root)   call once, after the model is in the tree (player.gd, cutscene/vesk_actor.gd)
## `--no-dome` to compare.

const CENTER := Vector3(0.0, 1.37, 0.08)   # model space (unscaled glb, metres, +Z = forward)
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
	# brass collar ring the dome sits in
	var r := MeshInstance3D.new(); var tm := TorusMesh.new()
	tm.inner_radius = RADIUS * 0.86; tm.outer_radius = RADIUS * 1.02; tm.rings = 48; tm.ring_segments = 12
	r.mesh = tm; r.position.y = -RADIUS * 0.55
	var bm := StandardMaterial3D.new(); bm.albedo_color = Color(0.72, 0.55, 0.28); bm.metallic = 0.85; bm.roughness = 0.35
	r.material_override = bm; holder.add_child(r)
	# scale-proof: the holder's world scale follows the model's, whatever the rig's own units are
	var ws := holder.global_transform.basis.get_scale()
	var want := model.global_transform.basis.get_scale()
	holder.scale = holder.scale * Vector3(want.x / ws.x, want.y / ws.y, want.z / ws.z)
	return holder
