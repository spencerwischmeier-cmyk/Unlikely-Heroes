extends RefCounted
## Enemy readability and hit-feel pass (foes21, 2026-12-04). Measured with systems/zz_foes_probe.gd
## (`--foes-probe`). `--no-foes21` turns all of it off; each part has its own flag:
##   --no-rivet-glint   Work-Crew Rollers (and the Crew Chief's rivet fan) hid their 0.6 s rivet wind-up behind their
##                      own barricades: only a hat lamp a few pixels wide flared. Now a glint swells at the exact
##                      spot the rivet will leave from (above the barricade), and the roller rises on its toes
##   --no-crew-rhythm   the crew fired in strict turns on a 1.5 s metronome; now each gap varies (same average)
##                      and the next shooter is any crewmate but the one that just fired
##   --no-turn-weight   heads turned at up to 1,400 deg/s (the Chief's 1.75x body whipped round) and a knocked-back
##                      roller spun its face to look where it was flying. Heads now turn at a capped rate (Chief
##                      slowest) and keep facing Vesk while staggered
##   --no-roller-pack   the Scrap Roller pack tactics (take turns to rush, prowl a ring, back off when hurt) were
##                      written but never called, so every roller rushed and fused at once. Now wired in
##   --no-heavy-stop    a heavy hit that didn't kill (Vent Lance, lobber, slam on a tough bot) had no hit-stop at all;
##                      now a short one (35-50 ms, at most one per 0.18 s)
##   --no-fuse-warn     a Scrap Roller lighting its fuse off-screen (behind Vesk) gets the HUD's throbbing "!" chevron,
##                      like a bot aiming a shot from off-screen
## No new materials per frame, no instance uniforms: the glint is one shared quad and material.

const Device := preload("res://scripts/device.gd")

static var _args := OS.get_cmdline_user_args()
static var off: bool = _args.has("--no-foes21")
static var glint: bool = not off and not _args.has("--no-rivet-glint")
static var rhythm: bool = not off and not _args.has("--no-crew-rhythm")
static var turn: bool = not off and not _args.has("--no-turn-weight")
static var pack: bool = not off and not _args.has("--no-roller-pack")
static var heavy_stop: bool = not off and not _args.has("--no-heavy-stop")
static var fuse_warn: bool = not off and not _args.has("--no-fuse-warn")

static var _glint_mesh: QuadMesh
static var _glint_mat: StandardMaterial3D
static var _last_stop_ms := -1000

## Turn `from` toward `to` (radians), eased but never faster than `max_rate` rad/s.
static func turn_toward(from: float, to: float, ease_k: float, max_rate: float, dt: float) -> float:
	var d := angle_difference(from, to)
	var step := d * (1.0 - exp(-ease_k * dt))
	return from + clampf(step, -max_rate * dt, max_rate * dt)

## The rivet glint: a soft amber-white star billboard (one shared mesh and material for every bot).
static func make_glint(parent: Node) -> MeshInstance3D:
	if _glint_mat == null:
		_glint_mesh = QuadMesh.new(); _glint_mesh.size = Vector2(1, 1)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.no_depth_test = true          # seen over the barricade's top rail and through the crew's own hats
		m.albedo_color = Color(1.0, 0.62, 0.25) * 3.2
		m.albedo_color.a = 1.0
		m.albedo_texture = _star_tex()
		m.render_priority = 2
		_glint_mat = m
	var mi := MeshInstance3D.new(); mi.mesh = _glint_mesh; mi.material_override = _glint_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true; mi.visible = false
	parent.add_child(mi)
	return mi

## A four-point star (a soft core with two thin rays), 64x64, made once: reads as "a glint" even on a bright sky.
static func _star_tex() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var dx := (x - 31.5) / 31.5
			var dy := (y - 31.5) / 31.5
			var core := clampf(1.0 - sqrt(dx * dx + dy * dy) * 1.5, 0.0, 1.0)
			var rays := maxf(clampf(1.0 - absf(dx) * 6.0, 0.0, 1.0) * (1.0 - absf(dy)), clampf(1.0 - absf(dy) * 6.0, 0.0, 1.0) * (1.0 - absf(dx)))
			img.set_pixel(x, y, Color(1, 1, 1, clampf(core * core + rays * 0.9, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

## Short hit-stop for a heavy hit that didn't kill (kills already get theirs). Rate-limited so a lobber
## splash over a crowd or a piercing lance through three bots is one beat, not a stutter.
static func heavy_hit(amount: float, mass: float) -> void:
	if not heavy_stop or amount < 1.8: return
	var now := Time.get_ticks_msec()
	if now - _last_stop_ms < 180: return
	_last_stop_ms = now
	FX.stop(clampf(0.03 + (amount - 1.8) * 0.01, 0.035, 0.05) / maxf(1.0, mass * 0.8))
