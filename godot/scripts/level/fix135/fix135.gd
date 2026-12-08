extends RefCounted
## fix135 (beta pass 25 fixes). `--no-fix135` restores every old look/behaviour at once.
##   steam vent   kinds.gd SteamVent: a denser, lighter plume (more, bigger soft puffs of translucent off-white), and the dark
##                smoke ball over the grate (FX.puff in the hiss phase) is a light wisp
##   docks civ.   docks105/fight_clear.gd: any live bot within 16 m of Vesk, and any story guard rect Vesk stands in, count as a
##                fight, so citizens clear out of every docks fight spot (not only the "waves" zones)
##   roller death fx.gd / enemy122.pop_tell: the swell is a deep warm orange (not a cream silhouette), the white pop is a warm dim
##                glow, and the shock rings are about 60% of their old radius
##   subtitles    hud.gd/cutscenes: gameplay subtitle is cleared when a cutscene starts (see systems/fix135_subs.gd)
static var off: bool = OS.get_cmdline_user_args().has("--no-fix135")

# ---------------------------------------------------------------- steam vent
static var _vm: Material
## the plume card: soft off-white, translucent, denser than fix129's 40% copy (fix129's was almost invisible after the first ring)
static func vent_mat(base: Material) -> Material:
	if _vm == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.disable_fog = true
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD      # (alpha blending drew the stacked puffs as a dark ball here; added light cannot)
		m.albedo_color = Color(0.5, 0.48, 0.44, 1.0)
		m.albedo_texture = soft()      # (the gradient card had dark RGB at its soft edge: a dark ball over the grate)
		_vm = m
	return _vm

static var _pm: StandardMaterial3D
## a light steam wisp for the hiss (FX.puff is a mid-grey mixed puff that read as a dark ball over the grate)
static func wisp(pos: Vector3) -> void:
	if _pm == null:
		_pm = StandardMaterial3D.new()
		_pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; _pm.vertex_color_use_as_albedo = true
		_pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; _pm.albedo_color = Color(0.3, 0.29, 0.27, 1.0); _pm.albedo_texture = soft()
		_pm.cull_mode = BaseMaterial3D.CULL_DISABLED; _pm.disable_fog = true
	var p: GeometryInstance3D = FX._emit(pos, FX._smoke_mesh, _pm, 4, 0.7, Vector2(0.8, 2.2), Vector3(0, 0.6, 0), Vector2(0.5, 1.0), 40, Vector3.UP)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static var _tex: ImageTexture
## a round card: RGB pure white everywhere, only alpha falls off (so no dark fringe), 48 px
static func soft() -> Texture2D:
	if _tex == null:
		var im := Image.create(48, 48, false, Image.FORMAT_RGBA8)
		for y in 48:
			for x in 48:
				var d := Vector2(x - 23.5, y - 23.5).length() / 24.0
				im.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - d, 0.0, 1.0), 1.5)))
		_tex = ImageTexture.create_from_image(im)
	return _tex
