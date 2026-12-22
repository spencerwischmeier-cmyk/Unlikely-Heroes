extends Node
## glow170: calmer neon. The emissive trim (cyan deck-edge / rail strips, warm block lips, lamp / bulb / window cores)
## was bright enough that the bloom drew every rail and ledge as a UI outline and blew lamps out to white discs.
## This lowers the EMISSION ENERGY of those materials only (the environment's glow settings, tonemap and grade are
## untouched, so the compat and Forward+ builds read the same). Rules, applied once per material (after the level and
## the late area files have built, so the Spread copies and the static batches are covered):
##   cyan strips  (bluish-cyan emission, energy 3 to 7)  x TRIM   -> a lit trim line
##   warm lips    (amber emission, energy <= 3.5)         x TRIM_WARM
##   lamp cores   (warm / white emission, energy 3.5 to 7.5) x CORE -> still brightest thing around, detail survives
## Left alone: red and green signal lamps, status lights, hazard bands (they sit outside Level), grind-rail tubes
## (they must stay easy to see), anything transparent, anything under a sign node, anything pulsing from code
## (their scripts re-set the energy every frame), the Panic traffic and the SkyWorld backdrop.
## `--no-glow170` = off. `--glow170-census` dev-prints every emissive material. `--glow170-log` prints the before/after table.
const S504 := preload("res://scripts/level/spike504/spike504.gd")   # spike504: the looks at the level are spread over frames (--no-spike504)
const C505 := preload("res://scripts/level/cont505/cont505.gd")
const TRIM := 0.42
const TRIM_WARM := 0.45   # also the paper lanterns: orange at ~1.4 reads orange, at 3.2 it bloomed to white
const CORE := 0.5
const DISH := 0.4          # the dish's own omni light (6.0, 1.6 m in front of its face) washed the whole disc to white
var _done := {}
var _stat := {}
var _passes := 0
var census := false
var _dl_last := -1.0

func _process(_dt: float) -> void:
	# the dish light: mast_fx re-sets it each frame once the dish is powered, so scale whatever it wrote (once)
	var dl: Light3D = get_parent().get("dish_light")
	if dl == null or not is_instance_valid(dl): return
	if absf(dl.light_energy - _dl_last) > 0.0001:
		dl.light_energy *= DISH; _dl_last = dl.light_energy

func _ready() -> void:
	census = OS.get_cmdline_user_args().has("--glow170-census")
	for t in [2.5, 8.0, 20.0]: get_tree().create_timer(t).timeout.connect(_pass)
	if census: get_tree().create_timer(45.0).timeout.connect(_census)

static func rule(s: StandardMaterial3D) -> float:
	if s.transparency != 0 or s.albedo_color.v > 0.12: return 1.0
	var c := s.emission; var e := s.emission_energy_multiplier
	var cyan: bool = c.b > 0.88 and c.g > 0.8 and c.r < 0.5
	var warm: bool = c.r > 0.85 and c.g > 0.5 and c.g < 1.01 and c.b < 0.9 and c.g > c.b + 0.05 and c.r >= c.g
	if cyan and e >= 3.0 and e <= 7.0: return TRIM
	if warm and e >= 2.9 and e <= 3.5: return TRIM_WARM
	if (warm or (c.r > 0.9 and c.g > 0.9 and c.b > 0.6)) and e > 3.5 and e <= 7.5: return CORE
	return 1.0

func _mats_of(n: Node) -> Array:
	var ms: Array = []
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.material_override: ms.append(mi.material_override)
		elif mi.mesh:
			for i in mi.mesh.get_surface_count(): ms.append(mi.get_active_material(i))
	elif n is MultiMeshInstance3D:
		var mm := (n as MultiMeshInstance3D).multimesh
		if mm and mm.mesh:
			for i in mm.mesh.get_surface_count(): ms.append(mm.mesh.surface_get_material(i))
	return ms

func _pass() -> void:
	_passes += 1
	var lvl := get_parent()
	if S504.ON:
		var found = await _look(lvl)
		if found == null: return
		if S504.CHECK: S504.same(self, "materials", found, _look_now(lvl))
		for s: StandardMaterial3D in found: _one(s)
		_print_log(); return
	var stack: Array = [lvl]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var nm := String(n.name)
		if nm.begins_with("Panic") or nm == "SkyWorld" or nm.findn("sign") >= 0 or n is Label3D: continue
		for c in n.get_children(): stack.append(c)
		if not (n is MeshInstance3D or n is MultiMeshInstance3D): continue
		for m in _mats_of(n):
			if not (m is StandardMaterial3D): continue
			var s := m as StandardMaterial3D
			if not s.emission_enabled or _done.has(s.get_instance_id()): continue
			_one(s)
	_print_log()

func _one(s: StandardMaterial3D) -> void:
	_done[s.get_instance_id()] = true
	var before := s.emission_energy_multiplier
	# cont505: a material kept from the level before a Continue is already lowered (unless someone set it anew)
	if C505.ON and s.has_meta("glow170") and is_equal_approx(float(s.get_meta("glow170")), before): return
	var f := rule(s)
	if f >= 1.0: return
	s.emission_energy_multiplier = before * f
	s.set_meta("glow170", before * f)
	var k := "x%.2f" % f
	var st: Dictionary = _stat.get(k, { n = 0, a = 0.0, b = 0.0 })
	st.n += 1; st.a += before; st.b += s.emission_energy_multiplier; _stat[k] = st

## spike504: the glowing materials not seen yet, found a few ms a frame (null: this node left the tree). The energies
## are all changed together at the end, so the neon still steps down in one frame.
func _look(lvl: Node) -> Variant:
	var out: Array = []; var seen := {}
	var stack: Array = [lvl]
	var t0 := Time.get_ticks_usec()
	while not stack.is_empty():
		if S504.due(t0):
			if not await S504.F.frame(self): return null
			t0 = Time.get_ticks_usec()
		var n = stack.pop_back()
		if is_instance_valid(n) and n.is_inside_tree(): _visit(n, stack, out, seen)
	return out

func _look_now(lvl: Node) -> Array:      # (--spike504-check: the same in one go)
	var out: Array = []; var seen := {}
	var stack: Array = [lvl]
	while not stack.is_empty(): _visit(stack.pop_back(), stack, out, seen)
	return out

func _visit(n: Node, stack: Array, out: Array, seen: Dictionary) -> void:
	var nm := String(n.name)
	if nm.begins_with("Panic") or nm == "SkyWorld" or nm.findn("sign") >= 0 or n is Label3D: return
	stack.append_array(n.get_children())
	if not (n is MeshInstance3D or n is MultiMeshInstance3D): return
	for m in _mats_of(n):
		if not (m is StandardMaterial3D) or not m.emission_enabled: continue
		var id: int = m.get_instance_id()
		if _done.has(id) or seen.has(id): continue
		seen[id] = true; out.append(m)

func _print_log() -> void:
	if OS.get_cmdline_user_args().has("--glow170-log"):
		for k in _stat: print("[glow170] pass %d %s materials=%d mean energy %.2f -> %.2f" % [_passes, k, _stat[k].n, _stat[k].a / _stat[k].n, _stat[k].b / _stat[k].n])

func _census() -> void:
	var seen := {}
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children(): stack.append(c)
		for m in _mats_of(n):
			if m is StandardMaterial3D and (m as StandardMaterial3D).emission_enabled:
				var s := m as StandardMaterial3D
				var k := s.get_instance_id()
				if not seen.has(k): seen[k] = { m = s, n = 0, p = str(n.get_path()), pos = (n as Node3D).global_position if n is Node3D else Vector3.ZERO }
				seen[k].n += 1
	var rows: Array = seen.values()
	rows.sort_custom(func(a, b): return a.m.emission_energy_multiplier > b.m.emission_energy_multiplier)
	for r in rows:
		var s: StandardMaterial3D = r.m
		print("GLOWCEN e=%.2f col=%s alb=%s tr=%d n=%d at %s  %s" % [s.emission_energy_multiplier, s.emission.to_html(false), s.albedo_color.to_html(false), s.transparency, r.n, r.pos.snapped(Vector3.ONE * 0.1), String(r.p).right(70)])
	get_tree().quit()
