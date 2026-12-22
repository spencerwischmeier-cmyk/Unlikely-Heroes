extends Node
## g650 probe (`--g650-probe`, headless, with --g650, --g650=b or --no-g650): are the 9 smoke columns of the built level set up
## as the mode says, does D follow what smoke383 (lean) and liberation (density) write to the fog, and does it hide and go
## with its column? Prints one line a check and "[g650] ALL PASS" or "[g650] FAIL n"; exits 0 or 1.
const G := preload("res://scripts/level/g650/g650.gd")
var L: Node3D
var bad := 0

func _ok(what: String, good: bool, detail := "") -> void:
	if not good: bad += 1
	print("[g650] %s %s %s" % ["ok  " if good else "FAIL", what, detail])

func _wait(s: float) -> void: await get_tree().create_timer(s, false).timeout

func _ready() -> void:
	await _wait(12.0)
	var cols: Array = L.find_children("*", "FogVolume", true, false).filter(func(f): return f.material is ShaderMaterial and String(f.material.shader.resource_path).contains("smoke_column"))
	_ok("mode '%s', columns" % G.MODE, cols.size() == 9, str(cols.size()))
	var plumes: Array = cols.map(func(f): return f.get_node_or_null("Plume650")).filter(func(p): return p != null)
	_ok("plumes", plumes.size() == (9 if G.MODE == "d" else 0), str(plumes.size()))
	_ok("fog drawn", cols.all(func(f): return (f.layers == 0) == (G.MODE == "d")))
	_ok("fade", cols.all(func(f): return f.material.get_shader_parameter("fade_m") == (G.FADE_M if G.MODE == "b" else null)))
	if G.MODE == "d":
		var off := 0.0; var lo := 1e9; var hi := 0.0
		for i in 20:
			await _wait(0.25)
			for p in plumes: off = maxf(off, absf(p._mat.get_shader_parameter("lean") - p.fv.material.get_shader_parameter("lean")))
			lo = minf(lo, plumes[0]._mat.get_shader_parameter("lean")); hi = maxf(hi, plumes[0]._mat.get_shader_parameter("lean"))
		_ok("lean follows the gusts", off < 0.05 and hi - lo > 0.005, "%.3f..%.3f, off by %.3f at most" % [lo, hi, off])
		_ok("shown", plumes.all(func(p): return p._shown == p.fv.is_visible_in_tree()), "%d of 9" % plumes.filter(func(p): return p._shown).size())
		var a: Node3D = plumes[0].fv
		a.material.set_shader_parameter("density", 1.6 * 0.22); await _wait(0.4)
		_ok("thins with a freed area", is_equal_approx(plumes[0]._mat.get_shader_parameter("density"), 0.42 * 0.22))
		a.visible = false; await _wait(0.4); _ok("hides with its column", not plumes[0]._shown)
		a.visible = true; await _wait(0.4); _ok("comes back", plumes[0]._shown)
		a.queue_free(); await _wait(0.4); _ok("goes with its column", not is_instance_valid(plumes[0]))
	print("[g650] ALL PASS" if bad == 0 else "[g650] FAIL %d" % bad)
	get_tree().quit(0 if bad == 0 else 1)
