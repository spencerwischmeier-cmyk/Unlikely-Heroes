extends Node
## lights226 probe (`--lights226-probe[=tsv path]`): walks Vesk through every story zone and, at each, samples every
## light (energy) and emissive material (emission multiplier, emission colour) within PROBE_R m for SAMPLE s at 20 Hz.
## Prints per zone: how many are dead-still, how many move, how many move in perfect sync with another one that is
## more than 2 m away (same curve), and how many meshes share each moving emissive material. Then quits.
## Run with --no-title --no-bots --no-cutscenes --no-capture.

const PROBE_R := 60.0
const SAMPLE := 6.0
const HZ := 20.0

var L: Node
var tsv := ""
var rows: Array = []

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lights226-probe="): tsv = a.substr(18)
	_run.call_deferred()

static func emissive_mats(n: Node) -> Array:
	var out: Array = []
	var gi := n as GeometryInstance3D
	if gi == null: return out
	if gi.material_override is StandardMaterial3D: out.append(gi.material_override)
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh:
			for s in mi.mesh.get_surface_count():
				var m = mi.get_surface_override_material(s)
				if m == null: m = mi.mesh.surface_get_material(s)
				if m is StandardMaterial3D: out.append(m)
	elif n is MultiMeshInstance3D:
		var mm := (n as MultiMeshInstance3D).multimesh
		if mm and mm.mesh:
			for s in mm.mesh.get_surface_count():
				var m = mm.mesh.surface_get_material(s)
				if m is StandardMaterial3D: out.append(m)
	return out.filter(func(m): return (m as StandardMaterial3D).emission_enabled and (m as StandardMaterial3D).emission_energy_multiplier > 0.05)

func _run() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 4.0): return
	L = Game.main
	var stops: Array = []
	for z in Game.level.zones: stops.append([String(z.id), Vector3(z.rect.get_center().x, float(z.get("y", 0.0)) + 0.3, z.rect.get_center().y)])
	var tot := { still = 0, moving = 0, sync = 0 }
	var seen := {}
	for s in stops:
		var p: Vector3 = s[1]
		Game.player.global_position = p; Game.player.velocity = Vector3.ZERO
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.0): return
		# collect
		var items: Array = []   # [kind, key, node, getter]
		for l in L.find_children("*", "Light3D", true, false):
			if l is DirectionalLight3D or not (l as Node3D).is_visible_in_tree(): continue
			if (l as Node3D).global_position.distance_to(p) > PROBE_R: continue
			items.append(["light", l, l, (l as Node3D).global_position])
		var mats := {}   # mat -> [nodes]
		for g in L.find_children("*", "GeometryInstance3D", true, false):
			if not (g as Node3D).is_visible_in_tree(): continue
			var gp := (g as Node3D).global_position
			if gp.distance_to(p) > PROBE_R: continue
			for m in emissive_mats(g):
				if not mats.has(m): mats[m] = []
				mats[m].append(g)
		for m in mats: items.append(["mat", m, mats[m][0], (mats[m][0] as Node3D).global_position])
		for lb in L.find_children("*", "Label3D", true, false):
			if not (lb as Node3D).is_visible_in_tree() or (lb as Node3D).global_position.distance_to(p) > PROBE_R: continue
			items.append(["label", lb, lb, (lb as Node3D).global_position])
		var series: Array = []
		for it in items: series.append([])
		var n := int(SAMPLE * HZ)
		for i in n:
			for k in items.size():
				var it = items[k]
				if not is_instance_valid(it[1]): series[k].append(0.0); continue
				if it[0] == "light": series[k].append((it[1] as Light3D).light_energy)
				elif it[0] == "label":
					var lb: Label3D = it[1]
					series[k].append(lb.modulate.v * lb.modulate.a + lb.outline_modulate.v * 0.3)
				else:
					var m: StandardMaterial3D = it[1]
					series[k].append(m.emission_energy_multiplier * (m.emission.r + m.emission.g + m.emission.b))
			if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.0 / HZ): return
		var still := 0; var moving := 0; var sync := 0
		var moving_idx: Array = []
		for k in items.size():
			var a: Array = series[k]
			var lo: float = a.min(); var hi: float = a.max()
			var rel := (hi - lo) / maxf(0.001, hi)
			var it = items[k]
			var nm := _name(it[2])
			var users: int = mats[it[1]].size() if it[0] == "mat" else 1
			var key := "%s|%s" % [it[0], nm]
			if rel < 0.01: still += 1
			else: moving += 1; moving_idx.append(k)
			if not seen.has(it[1]):
				seen[it[1]] = true
				var col := ""
				if it[0] == "light": col = (it[1] as Light3D).light_color.to_html(false)
				elif it[0] == "mat": col = (it[1] as StandardMaterial3D).emission.to_html(false)
				else: col = (it[1] as Label3D).text.left(16).replace("\n", " ")
				rows.append([s[0], it[0], nm, users, "%.2f" % hi, "%.3f" % rel, "%.0f,%.0f,%.0f" % [it[3].x, it[3].y, it[3].z], col, (it[2] as Node).get_script().resource_path.get_file() if (it[2] as Node).get_script() else ""])
		# perfect sync: two moving items > 2 m apart with the same normalised curve
		var synced := {}
		for i in moving_idx.size():
			for j in range(i + 1, moving_idx.size()):
				var a: Array = series[moving_idx[i]]; var b: Array = series[moving_idx[j]]
				if (items[moving_idx[i]][3] as Vector3).distance_to(items[moving_idx[j]][3]) < 2.0: continue
				if _same(a, b):
					synced[moving_idx[i]] = true; synced[moving_idx[j]] = true
					if synced.size() <= 12: print("[l226]   sync %s %s  ~  %s %s" % [items[moving_idx[i]][0], _name(items[moving_idx[i]][2]), items[moving_idx[j]][0], _name(items[moving_idx[j]][2])])
		sync = synced.size()
		var shared := 0
		for k in moving_idx: if items[k][0] == "mat" and mats[items[k][1]].size() > 1: shared += 1
		print("[l226] zone %-14s lights %3d mats %3d | still %3d moving %3d synced %3d | moving mats shared by >1 mesh %d" % [s[0],
			items.filter(func(x): return x[0] == "light").size(), mats.size(), still, moving, sync, shared])
		tot.still += still; tot.moving += moving; tot.sync += sync
	print("[l226] TOTAL still %d moving %d synced %d (per-zone counts, items near several zones count more than once)" % [tot.still, tot.moving, tot.sync])
	if tsv != "":
		var f := FileAccess.open(tsv, FileAccess.WRITE)
		f.store_line("zone\tkind\tname\tusers\tpeak\trel_move\tpos\tcol\tscript")
		for r in rows: f.store_line("\t".join(r.map(func(x): return str(x))))
		f.close()
		print("[l226] wrote %s (%d rows)" % [tsv, rows.size()])
	get_tree().quit()

func _name(n: Node) -> String:
	var parts: Array = []
	var q := n
	for i in 3:
		if q == null or q == L: break
		parts.push_front(String(q.name))
		q = q.get_parent()
	return "/".join(parts)

static func _norm(a: Array) -> Array:
	var lo: float = a.min(); var hi: float = a.max()
	var r := maxf(0.0001, hi - lo)
	return a.map(func(v): return (float(v) - lo) / r)

static func _same(a: Array, b: Array) -> bool:
	var x := _norm(a); var y := _norm(b)
	var d := 0.0
	for i in x.size(): d += absf(float(x[i]) - float(y[i]))
	return d / x.size() < 0.03
