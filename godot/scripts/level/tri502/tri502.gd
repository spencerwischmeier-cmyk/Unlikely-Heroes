extends Node
## tri502 (2026-12-22): walls, props and platforms cost the graphics card far less on PC, same picture. `--no-tri502` = off.
## Ranked in the PC renderer without the level (each material over the whole view, llvmpipe): the plain triplanar StandardMaterial3Ds were the
## dearest surfaces by far, 45-130 ms over a flat colour against 4-8 ms for the level's own shaders. The engine's triplanar_texture() reads
## each texture from all three sides at every pixel, up to 8 textures x 3, each with anisotropic filtering, though nearly every surface here
## faces one way and two of the three reads are multiplied by 0; and an empty texture slot reads the engine's 4x4 white three times too.
## This rewrites that one function in the engine's own shader text: a side is read only where it has a share of the pixel (more than
## MIN_SHARE), and a slot with a 4x4 texture once. The reads take the same gradients, so the same mip and filtering.
## The materials stay StandardMaterial3D: nothing in the game sees a difference. The engine keeps one shader for each set of switches,
## shared by every material with them, so one rewrite a set covers all, also the ones made later. PC renderer only.
## How the shader is reached: Material.inspect_native_shader_code() hands its id to a node in the group below (the editor's code viewer).
## `--tri502-log`: what was rewritten, and any set of switches that got away 30 s in.
static var ON := not OS.get_cmdline_user_args().has("--no-tri502")
const Device := preload("res://scripts/device.gd")
const LOG := preload("res://scripts/level/warm500/warm500_log.gd")    # key(): the switches that pick the shader
const GROUP := &"_native_shader_source_visualizer"
const MIN_SHARE := "0.002"
const OLD := """	vec4 samp = vec4(0.0);
	samp += texture(p_sampler, p_triplanar_pos.xy) * p_weights.z;
	samp += texture(p_sampler, p_triplanar_pos.xz) * p_weights.y;
	samp += texture(p_sampler, p_triplanar_pos.zy * vec2(-1.0, 1.0)) * p_weights.x;
	return samp;
"""
const NEW := """	if (textureSize(p_sampler, 0).x <= 4) return textureLod(p_sampler, vec2(0.5), 0.0);   // tri502: an empty slot
	vec4 samp = vec4(0.0);
	vec3 dx = dFdx(p_triplanar_pos); vec3 dy = dFdy(p_triplanar_pos);
	if (p_weights.z > SHARE) samp += textureGrad(p_sampler, p_triplanar_pos.xy, dx.xy, dy.xy) * p_weights.z;
	if (p_weights.y > SHARE) samp += textureGrad(p_sampler, p_triplanar_pos.xz, dx.xz, dy.xz) * p_weights.y;
	if (p_weights.x > SHARE) samp += textureGrad(p_sampler, p_triplanar_pos.zy * vec2(-1.0, 1.0), dx.zy * vec2(-1.0, 1.0), dy.zy * vec2(-1.0, 1.0)) * p_weights.x;
	return samp;
"""

static var _held := {}      # switches -> one material with them: it keeps the engine's shader (and the rewrite) alive for the session
static var inst: Node
var _seen := {}             # material ids looked at
var n_set := 0
var n_odd := 0
var _us := 0
var _log := OS.get_cmdline_user_args().has("--tri502-log")

static func wanted() -> bool:
	return ON and Device.tier() == "pc" and DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_method() == "forward_plus"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	inst = self
	add_to_group(GROUP)
	var t := Time.get_ticks_usec()
	_walk(get_parent())            # (the calls are handed over at the end of this frame, before it is drawn)
	_us = Time.get_ticks_usec() - t
	if _log:
		get_tree().create_timer(1.0).timeout.connect(func(): print("[tri502] %d sets of switches rewritten, %d with another text, %.0f ms to find them among %d materials" % [n_set, n_odd, _us / 1000.0, _seen.size()]))
		get_tree().create_timer(30.0).timeout.connect(_check)

func _exit_tree() -> void:
	if inst == self: inst = null

func _walk(n: Node) -> void:
	if n is GeometryInstance3D:
		take(n.material_override); take(n.material_overlay)
		if n is MeshInstance3D and n.mesh:
			for s in n.mesh.get_surface_count(): take(n.get_active_material(s))
		elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
			for s in n.multimesh.mesh.get_surface_count(): take(n.multimesh.mesh.surface_get_material(s))
	for c in n.get_children(): _walk(c)

## have this material's shader rewritten, if it is a triplanar one with switches not seen before (warm500 hands over the looks to come)
func take(m: Material) -> void:
	if not (m is BaseMaterial3D): return
	var id := m.get_instance_id()
	if _seen.has(id): return
	_seen[id] = true
	if not ((m as BaseMaterial3D).uv1_triplanar or (m as BaseMaterial3D).uv2_triplanar): return
	var k := LOG.key(m)
	if _held.has(k): return
	_held[k] = m.duplicate()       # (a copy: the level's own may change its switches later)
	(_held[k] as Material).inspect_native_shader_code()

func _inspect_shader(shader: RID) -> void:
	var code := RenderingServer.shader_get_code(shader)
	if code.contains("// tri502"): return
	if not code.contains(OLD): n_odd += 1; return
	RenderingServer.shader_set_code(shader, code.replace(OLD, NEW.replace("SHARE", MIN_SHARE)))
	n_set += 1

func _check() -> void:
	var before := _held.size()
	_seen.clear(); _walk(get_tree().root)
	print("[tri502] 30 s in: %d sets of switches, %d of them new since the start: %s" % [_held.size(), _held.size() - before, str(_held.keys().slice(before))])
