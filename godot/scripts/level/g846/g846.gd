extends RefCounted
## g846 (PC only, `--no-g846` = off; needs g649): Dodger's worst spots at arm's length. Same model, size, eye, colours and moods.
## All in the textures (art/dodger846.py, from his own set): sharp paint edges, chips and panel gaps at twice the size, fine dust on the belly
## in place of soft grey clouds, turned marks on the dark metal instead of blotches, one even orange on the antenna's cap, and eyelids with
## their own set: chips along the edge that shuts and a dark rubber lip where a white sliver shone beside the eye.
const TEX := "res://models/citizens/looks/dodger846_%s.png"      # (this folder stays out of the web build)
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g846") and preload("res://scripts/device.gd").tier() == "pc"

static func lid(m: StandardMaterial3D) -> void:
	var orm: Texture2D = load(TEX % "lid_orm")
	m.albedo_color = Color.WHITE; m.albedo_texture = load(TEX % "lid_albedo")
	m.roughness_texture = orm; m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN; m.roughness = 1.0
	m.metallic_texture = orm; m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE; m.metallic = 1.0
	m.normal_enabled = true; m.normal_texture = load(TEX % "lid_normal")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

static func with_tangents(mesh: ArrayMesh) -> ArrayMesh:
	var st := SurfaceTool.new(); st.create_from(mesh, 0); st.generate_tangents()
	return st.commit()
