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
		_ring(L, calm)
		_jets(calm)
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

## the most times it brightens and dims again (by a tenth) within any 60 steps
static func _flashes(lit: Array) -> int:
	var ends: Array = []; var lo: float = lit[0]; var hi := lo; var up := false
	for i in lit.size():
		var v: float = lit[i]
		if up:
			hi = maxf(hi, v)
			if hi - v >= 0.1: up = false; lo = v; ends.append(i)
		else:
			lo = minf(lo, v)
			if v - lo >= 0.1: up = true; hi = v
	var most := 0
	for e in ends: most = maxi(most, ends.filter(func(x): return x >= e and x < e + 60).size())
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

## a768: the far tower ring's power cut and return: its billboards (the shader's sum, skyline_look.gd) and atmos510's searchlights
func _ring(L: Node, calm: bool) -> void:
	var a := L.get_node_or_null("Atmos501"); var r := L.get_node_or_null("Atmos508"); var b := L.get_node_or_null("Atmos510")
	if a == null or r == null or r._tw.is_empty(): _say("far billboards", calm, 0, 0); return
	for t in r._tw: t.v = 0.0; t.sent = 0.0
	for d in a._d: d.wave_t = -1.0
	a._state = "out"; a._t_panic = a._t; a._settle = true
	var boards: Array = []; var beams: Array = []; var roll: Array = []
	for t in r._tw: boards.append([]); roll.append(0.0)
	if b: for q in b._b: beams.append([])
	for i in 3000:
		if i == 1500: for d in a._d: d.wave_t = a._t          # the power comes back
		a._process(DT); r._process(DT)
		if b: b._process(DT)
		var still: bool = r._mat.get_shader_parameter("bb_still") == true
		for k in r._tw.size():
			var g := clampf(float(r._tw[k].v) / maxf(0.01, float(r._tw[k].goal)), 0.0, 1.0)
			if i % 5 == 0: roll[k] = randf()                      # (11 or 12 rolls a second)
			boards[k].append(0.12 if g > 0.999 else lerpf(0.12, 1.0, 1.0 if g <= 0.0 else ((1.0 - g) if still else (1.0 if roll[k] >= g else 0.0))))
		for k in beams.size(): beams[k].append(b._b[k].a)
	for d in a._d: d.wave_t = -1.0
	var most := 0
	for x in boards: most = maxi(most, _flashes(x))
	_say("far billboards", calm, boards.size(), most)
	most = 0
	for x in beams: most = maxi(most, _flashes(x))
	_say("searchlights", calm, beams.size(), most)

## a768: every Dodger's jets, calm and angry
func _jets(calm: bool) -> void:
	for mood in ["neutral", "angry"]:
		var seen := 0; var most := 0
		for d in get_tree().root.find_children("*", "Node3D", true, false):
			if not ("jet_mats" in d) or (d.jet_mats as Array).is_empty() or not (d.jet_mats[0] is ShaderMaterial): continue
			seen += 1
			var was: String = d.face
			d.emote(mood, 99.0)
			var lit: Array = []
			for i in 240:
				d._process(DT)
				lit.append(float((d.jet_mats[0] as ShaderMaterial).get_shader_parameter("power")))
			d.emote(was, 0.0)
			most = maxi(most, _flashes(lit))
		_say("Dodger's jets, " + mood, calm, seen, most)
