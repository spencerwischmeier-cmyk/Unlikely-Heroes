extends Node
## g781 census (test tool, `--g781-census=<file>`): what burns, smokes, blinks or lies about in the level AT seconds into the
## run: one line per emitter, light and panic-looking mesh that is drawn, with its place, so that a finished save can be read
## for leftovers. Make the save with roam495's `--roam495-probe --roam495-make`, then run it with --auto-continue.
const AT := 45.0
const WORDS := ["fire", "flame", "smoke", "ember", "tape", "siren", "alarm", "beacon", "wreck", "rubble", "luggage", "panic", "barric", "scorch", "crack", "spark", "tipped", "hazard", "evac", "flare", "burn"]
var out := ""
var _t := 0.0
var _rows := PackedStringArray()

func _process(dt: float) -> void:
	_t += dt
	if _t < AT: return
	set_process(false)
	_walk(get_parent())
	FileAccess.open(out, FileAccess.WRITE).store_string("\n".join(_rows)); print("[g781] %d rows at %.0f s, done: %s" % [_rows.size(), _t, Game.is_complete("boss")]); get_tree().quit()

func _walk(n: Node) -> void:
	if n is Node3D and not (n as Node3D).visible: return
	var kind := ""; var more := ""
	if n is GPUParticles3D or n is CPUParticles3D:
		if n.emitting: kind = "emitter"; more = "x%d ratio %.2f" % [n.amount, n.amount_ratio if n is GPUParticles3D else 1.0]
	elif n is FogVolume and n.material is ShaderMaterial and n.material.get_shader_parameter("density") != null:
		kind = "fog"; more = "%s density %.2f" % [n.size, n.material.get_shader_parameter("density")]
	elif n is Light3D and not n is DirectionalLight3D:
		if n.light_energy > 0.02: kind = "light"; more = "%s e%.2f r%.1f" % [n.light_color.to_html(false), n.light_energy, n.get_param(Light3D.PARAM_RANGE)]
	elif n is GeometryInstance3D:
		var p := String(n.get_path()).to_lower()
		var res := ""
		if n is MeshInstance3D and n.mesh: res = n.mesh.resource_path + " " + n.mesh.resource_name
		elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh: res = "%d of %s" % [n.multimesh.visible_instance_count, n.multimesh.mesh.resource_path]
		if WORDS.any(func(w: String) -> bool: return p.contains(w) or res.to_lower().contains(w)): kind = "mesh"; more = res + " tr%.2f" % n.transparency
	if kind != "":
		var g: Vector3 = (n as Node3D).global_position
		_rows.append("%s\t%.0f %.0f %.0f\t%s\t%s" % [kind, g.x, g.y, g.z, get_parent().get_path_to(n), more])
	for c in n.get_children(): _walk(c)
