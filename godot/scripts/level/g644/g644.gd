extends RefCounted
## g644 (`--no-g644`, PC only): what the citizens are made of, up close. Their one material had cloth as shiny as plastic, dull eyes
## and no grain, so beside Vesk a coat, a face and a boot looked like the same painted clay. art/citizens/g644.py bakes two pictures a
## body from the paint and shape already there: twill, linen, knit, leather, fur, feathers and frog skin in the normals, matt cloth and
## wet eyes in the roughness, and soft shade in folds and under brims. All six outfits share them. Same bodies, colors and outlines, no
## new materials or draw calls; the grain is in the normal map's mipmaps, so it fades out with distance instead of shimmering.
## Called by close499.gd, which joins the bodies' normals the pictures are made for: without it this stays off.
const PIC := "res://models/citizens/looks/g644_%s_%s.webp"
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g644") and preload("res://scripts/device.gd").tier() == "pc"

static func finish(kind: String, mat: BaseMaterial3D) -> void:
	if not ON or mat == null or not ResourceLoader.exists(PIC % [kind, "normal"]) or not ResourceLoader.exists(PIC % [kind, "orm"]): return
	var t0 := Time.get_ticks_usec()
	var orm: Texture2D = load(PIC % [kind, "orm"])
	mat.normal_texture = load(PIC % [kind, "normal"]); mat.normal_scale = 1.0
	mat.roughness_texture = orm; mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN; mat.roughness = 1.0
	mat.metallic_texture = orm; mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE; mat.metallic = 1.0
	mat.ao_enabled = true; mat.ao_texture = orm; mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED; mat.ao_light_affect = 0.35
	if OS.get_cmdline_user_args().has("--g644-log"): print("[g644] %s finished in %.1f ms" % [kind, (Time.get_ticks_usec() - t0) / 1000.0])
