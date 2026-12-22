extends Node3D
## The world beyond the playable area, level-reusable (config: skyline_cfg.gd). Global; per-area scripts are not
## touched. Builds:
##   - far silhouette rings: a few open cylinder bands that follow the camera (no parallax, so they read as
##     infinitely far) drawing a hazy skyline of towers and floating islands in shaders/skyline_far.gdshader.
##     Three layers on PC/web, two on the phone tier; layer colour is mixed toward the live env fog colour every
##     frame so it follows each area's mood (aerial perspective, nothing washed out or mismatched).
##   - fog/sky tuning from the config, applied to the Main environment.
## Flags: --no-sky49 (everything), --no-sky49-far (just the rings).

const Cfg := preload("res://scripts/level/sky/skyline_cfg.gd")
const Device := preload("res://scripts/device.gd")
const SHADER := preload("res://shaders/skyline_far.gdshader")
const F542 := preload("res://scripts/level/far542/far542.gd")      # islands with an island's shape (PC)

var cfg: Dictionary
var env: Environment
var sun: DirectionalLight3D
var _mats: Array = []
var _t := 0.0

func build(level_id: String) -> void:
	cfg = Cfg.get_cfg(level_id)
	var m = Game.main
	env = m.get("env") if m else null
	sun = m.get("sun") if m else null
	_tune()
	if OS.get_cmdline_user_args().has("--no-sky49-far"): return
	var keep: Array = cfg["phone_layers"] if Device.phone() else range(cfg["layers"].size())
	var segs := 48 if Device.phone() else 96
	var i := 0
	for ly in cfg["layers"]:
		if keep.has(i): _add_layer(ly, segs)
		i += 1
	process_priority = 900
	_sync()

## config -> the Main environment: sky shader params (lite on the phone tier) and Environment overrides
func _tune() -> void:
	if env == null: return
	if env.sky and env.sky.sky_material is ShaderMaterial:
		var sm := env.sky.sky_material as ShaderMaterial
		sm.set_shader_parameter("lite", 1.0 if Device.phone() else 0.0)
		for k in cfg["sky"]: sm.set_shader_parameter(k, cfg["sky"][k])
	for k in cfg["env"]: env.set(k, cfg["env"][k])

func _add_layer(ly: Dictionary, segs: int) -> void:
	var r: float = ly["r"]
	var bot := -0.07; var top: float = ly["top"]
	var st := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
	for k in segs + 1:
		var a := float(k) / segs * TAU
		var x := sin(a) * r; var z := -cos(a) * r
		st.append(Vector3(x, bot * r, z)); uv.append(Vector2(float(k) / segs, 0.0))
		st.append(Vector3(x, top * r, z)); uv.append(Vector2(float(k) / segs, 1.0))
	for k in segs:
		var b := k * 2
		idx.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = st; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.custom_aabb = AABB(Vector3(-r, bot * r, -r), Vector3(r * 2, (top - bot) * r, r * 2))
	var mat := ShaderMaterial.new(); mat.shader = F542.shader(SHADER)
	mat.set_shader_parameter("sil", ly["tone"])
	mat.set_shader_parameter("haze_mix", ly["haze"])
	mat.set_shader_parameter("seed", ly["seed"])
	mat.set_shader_parameter("cols", ly["cols"])
	mat.set_shader_parameter("isl_cols", ly["isl"])
	mat.set_shader_parameter("city_h", ly["city_h"])
	mat.set_shader_parameter("top_ev", top)
	mat.set_shader_parameter("bot_ev", bot)
	mat.set_shader_parameter("lights", ly["lights"])
	mat.set_shader_parameter("ships", ly["ships"])
	mat.set_shader_parameter("lite", 1.0 if Device.phone() else 0.0)
	mat.render_priority = -10
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 4000.0
	mi.name = "FarLayer%d" % int(r)
	add_child(mi)
	_mats.append(mat)

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam: global_position = Vector3(cam.global_position.x, cam.global_position.y, cam.global_position.z)
	_t += dt
	if _t > 0.15: _t = 0.0; _sync()

## live colours: the fog colour (area moods change it) and the sun's side of the ring
func _sync() -> void:
	if env == null: return
	var fc := env.fog_light_color
	var az := 0.0
	if sun:
		var d := -sun.global_transform.basis.z
		az = fposmod(atan2(-d.x, d.z) / TAU + 0.5, 1.0)   # ring u of the sun (u = 0 at -z, clockwise)
	for m in _mats:
		m.set_shader_parameter("haze", fc)
		m.set_shader_parameter("sun_az", az)
