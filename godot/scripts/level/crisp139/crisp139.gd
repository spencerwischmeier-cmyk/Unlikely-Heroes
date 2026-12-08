extends Node
## crisp139: sharper, cleaner image on the PC tier (nothing is added to the scene). `--no-crisp139` turns it all off.
## The main fix is in the texture imports (godot/tools/crisp139_imports.py): the 3D textures were lossless with no mipmaps,
## so every textured surface shimmered at range. This node adds the material-level part, Forward+ / PC only:
##   - alpha-cut materials (leaf and vine cards, fences, grates imported as "mask") use alpha-to-coverage, so their edges are
##     antialiased by the MSAA instead of stair-stepping (needs MSAA, which pc126 turns on next to TAA)
## Swept a few hundred pieces per frame, like look99. `--crisp139-stats` prints counts.
const Device := preload("res://scripts/device.gd")
const PER_FRAME := 250

var _stack: Array = []
var _seen := {}
var _a2c := 0

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-crisp139") and not Device.phone() \
		and RenderingServer.get_current_rendering_method() == "forward_plus"

static func install(L: Node3D) -> void:
	if not on(): return
	var n := new(); n.name = "Crisp139"
	L.add_child(n)

func _ready() -> void:
	_stack.append(get_parent().get_instance_id())

func _process(_dt: float) -> void:
	var budget := PER_FRAME
	while budget > 0 and not _stack.is_empty():
		var n := instance_from_id(_stack.pop_back()) as Node
		budget -= 1
		if n == null: continue
		for c in n.get_children(): _stack.append(c.get_instance_id())
		if n is GeometryInstance3D: _fix(n)
	if _stack.is_empty():
		if OS.get_cmdline_user_args().has("--crisp139-stats"):
			print("[crisp139] alpha-to-coverage on %d materials" % _a2c)
		set_process(false)

func _fix(g: GeometryInstance3D) -> void:
	if g is GPUParticles3D or g is CPUParticles3D or g is Label3D: return
	if g.material_override != null: _up(g.material_override)
	if g is MeshInstance3D and g.mesh != null:
		for i in g.mesh.get_surface_count():
			var m := (g as MeshInstance3D).get_surface_override_material(i)
			if m == null: m = g.mesh.surface_get_material(i)
			if m != null: _up(m)

func _up(m: Material) -> void:
	var id := m.get_instance_id()
	if _seen.has(id): return
	_seen[id] = true
	if not (m is StandardMaterial3D): return
	var s: StandardMaterial3D = m
	if s.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and s.alpha_antialiasing_mode == BaseMaterial3D.ALPHA_ANTIALIASING_OFF:
		s.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
		_a2c += 1
