extends Node
## env396 air (PC only, `--no-env396-air` = off): atmosphere that reads at play distance, following Vesk like env361_air.
##  - docks: a light low haze, a dozen big soft pale sprites drifting slowly along the shared wind at knee to head height.
##  - terrace: sunlit pollen, small warm motes that float up and wander (env361 left the Terrace out; vfx76's petals stay).
## Only the set of the area Vesk is in emits; unshaded, no shadows, no lights, cached materials.
const AREAS := {
	"docks": Rect2(56, 8, 112, 44),
	"terrace": Rect2(-112, 12, 58, 46),
}
const MARGIN := 10.0

var _sets := {}

func _ready() -> void:
	process_priority = 211
	_sets["docks"] = _haze()
	_sets["terrace"] = _pollen()

static func _soft(alpha_edge := 0.0) -> GradientTexture2D:
	var g := GradientTexture2D.new(); g.width = 64; g.height = 64; g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new(); gr.set_color(0, Color(1, 1, 1, 1)); gr.set_color(1, Color(1, 1, 1, alpha_edge)); g.gradient = gr
	return g

static func _mat(tex: Texture2D, additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex; m.disable_receive_shadows = not preload("res://scripts/level/o618/once618.gd").on()
	return m

func _haze() -> CPUParticles3D:
	var wind := preload("res://scripts/level/wind225/wind225.gd").dir()
	var wv := Vector3(wind.x, 0, wind.y)
	var p := CPUParticles3D.new(); p.name = "Haze_docks"
	var q := QuadMesh.new(); q.size = Vector2(8.0, 3.0); p.mesh = q
	p.material_override = _mat(_soft(), false)
	p.amount = 12; p.lifetime = 13.0; p.preprocess = 8.0; p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(18, 0.5, 18)
	p.direction = wv; p.spread = 25.0; p.initial_velocity_min = 0.35; p.initial_velocity_max = 0.7
	p.gravity = wv * 0.05
	p.scale_amount_min = 0.8; p.scale_amount_max = 1.5
	var c := Color(0.9, 0.94, 0.98)
	var ha := 0.7
	var cr := Gradient.new(); cr.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	cr.colors = PackedColorArray([Color(c, 0.0), Color(c, ha), Color(c, ha), Color(c, 0.0)]); p.color_ramp = cr
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false; add_child(p)
	return p

func _pollen() -> CPUParticles3D:
	var wind := preload("res://scripts/level/wind225/wind225.gd").dir()
	var wv := Vector3(wind.x, 0, wind.y)
	var p := CPUParticles3D.new(); p.name = "Pollen_terrace"
	var q := QuadMesh.new(); q.size = Vector2(0.1, 0.1); p.mesh = q
	p.material_override = _mat(_soft(), true)
	p.amount = 56; p.lifetime = 10.0; p.preprocess = 6.0; p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(13, 3.5, 13)
	p.direction = Vector3(wv.x, 0.6, wv.z); p.spread = 180.0; p.initial_velocity_min = 0.05; p.initial_velocity_max = 0.3
	p.gravity = wv * 0.15 + Vector3(0, 0.04, 0)
	p.scale_amount_min = 0.6; p.scale_amount_max = 1.6
	var c := Color(1.0, 0.9, 0.55)
	var cr := Gradient.new(); cr.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	cr.colors = PackedColorArray([Color(c, 0.0), Color(c, 0.7), Color(c, 0.7), Color(c, 0.0)]); p.color_ramp = cr
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false; add_child(p)
	return p

func _physics_process(_dt: float) -> void:
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return
	var pos: Vector3 = pl.global_position
	var xz := Vector2(pos.x, pos.z)
	for k in _sets:
		var c: CPUParticles3D = _sets[k]
		var near: bool = (AREAS[k] as Rect2).grow(MARGIN).has_point(xz)
		if near:
			c.global_position = pos + (Vector3(0, 0.5, 0) if k == "docks" else Vector3(0, 2.5, 0))
			if not c.emitting:
				preload("res://scripts/level/fx482/fx482.gd").warm_restart(c)   # fx482: preprocess capped, a frame later past the frame budget (it starts it)
				if OS.get_cmdline_user_args().has("--env396-log"): print("[env396] air on: ", k, " at ", c.global_position)
		elif c.emitting:
			c.emitting = false
