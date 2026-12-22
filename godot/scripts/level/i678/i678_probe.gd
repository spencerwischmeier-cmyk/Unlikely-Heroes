extends Node
## i678 (dev): `--i678-probe` steps the effects a11y495's census can't see (materials swapped whole, letters' colours,
## a shader's own clock, window lights in a multimesh) by hand at 60 steps a second, with flashing full and REDUCED, and
## prints the most flashes any one of them makes in a second (the guideline is 3). Exits 1 if a reduced one goes over.
const DT := 1.0 / 60.0
const LIMIT := 3
var bad := 0

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	for i in 240: await get_tree().process_frame
	var L := get_parent()
	var was := Game.reduce_flash
	for calm in [false, true]:
		Game.reduce_flash = calm
		_junctions(calm)
		_neon(L, calm)
		_tail(calm)
		_districts(L, calm)
	Game.reduce_flash = was
	print("[i678] ", "ALL PASS" if bad == 0 else "FAIL: %d" % bad)
	get_tree().quit(1 if bad else 0)

func _say(what: String, calm: bool, seen: int, most: int) -> void:
	var ok := seen > 0 and (not calm or most <= LIMIT)
	if not ok: bad += 1
	print("[i678] %-22s %-7s %4d watched, at most %d flashes in a second  %s" % [what, "REDUCED" if calm else "full", seen, most, "ok" if ok else ("NOTHING FOUND" if seen == 0 else "OVER")])

## the most rises from dark to lit in any 60 steps
static func _worst(lit: Array) -> int:
	var most := 0
	for i in range(0, maxi(1, lit.size() - 60)):
		var n := 0
		for k in range(i + 1, mini(i + 60, lit.size())): if lit[k] > lit[k - 1] + 0.1: n += 1
		most = maxi(most, n)
	return most

const Pylon := preload("res://scripts/level/hazards/pylon_kinds.gd")

func _junctions(calm: bool) -> void:
	var seen := 0; var most := 0
	for h in get_tree().get_nodes_in_group("hazard"):
		if not (h is Pylon.CableJunction): continue
		seen += 1
		var old: Array = [h.state, h.t]
		h.state = "over"; h.t = 1.5
		var lit: Array = []
		for i in 80:
			h.tick(DT, false)
			lit.append((h.coils[0].material_override as StandardMaterial3D).emission_energy_multiplier / 10.0)
		h.state = old[0]; h.t = old[1]
		most = maxi(most, _worst(lit))
	_say("junction coils", calm, seen, most)

func _neon(L: Node, calm: bool) -> void:
	var seen := 0; var most := 0
	for n in L.find_children("*", "", true, false):
		if n.get_script() == null or not String(n.get_script().resource_path).ends_with("mast/mast_look.gd"): continue
		var rows := {}
		for nl in n.neon: rows[nl[0].get_instance_id()] = []
		for i in 1800:
			n._process(DT)
			for nl in n.neon: rows[nl[0].get_instance_id()].append((nl[0] as Label3D).modulate.get_luminance() / maxf(0.01, (nl[1] as Color).get_luminance()))
		for k in rows: seen += 1; most = maxi(most, _worst(rows[k]))
	_say("mast neon letters", calm, seen, most)

func _tail(calm: bool) -> void:
	var m := preload("res://scripts/level/spark516/spark516.gd").tail(null) as ShaderMaterial
	var still := m != null and float(m.get_shader_parameter("still")) > 0.5
	_say("shot tail ripple", calm, 1 if m else 0, 0 if still else 9)

func _districts(L: Node, calm: bool) -> void:
	var a: Node = null
	for n in L.get_children(): if n.get_script() and String(n.get_script().resource_path).ends_with("atmos501.gd"): a = n
	if a == null or a._w.is_empty(): _say("far city power cut", calm, 0, 0); return
	a._state = "out"; a._t_panic = a._t; a._settle = true
	var rows: Array = []
	for w in a._w: w.out = 0.0; rows.append([])
	var orbs: Array = []
	for d in a._d: orbs.append([])
	for i in 1500:
		a._process(DT)
		for k in a._w.size(): rows[k].append(1.0 - a._out[int(a._w[k].i)])
		for k in a._d.size(): if a._d[k].mat: orbs[k].append(a._d[k].mat.emission_energy_multiplier / maxf(0.01, a._d[k].base))
	var most := 0
	for r in rows: if r.max() - r.min() > 0.1: most = maxi(most, _worst(r))
	for r in orbs: if not r.is_empty(): most = maxi(most, _worst(r))
	_say("far city power cut", calm, rows.size() + orbs.size(), most)
