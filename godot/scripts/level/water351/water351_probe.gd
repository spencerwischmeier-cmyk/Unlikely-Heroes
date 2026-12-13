extends Node
## `--water351-probe[=out]` (headless, --no-title --no-bots --no-cutscenes --no-capture): waits for the level to finish building,
## lists every water piece with its floor / wall / roof audit, then quits. Run with and without --no-water351 for before/after.
const W := preload("res://scripts/level/water351/water351.gd")
var out := ""
var lines: PackedStringArray = []

func _ready() -> void: _run.call_deferred()

func _p(s: String) -> void:
	print(s); lines.append(s)

func _run() -> void:
	var F := preload("res://scripts/level/flake265/flake265.gd")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		if not await F.frame(self, true): return
	var L: Node3D = Game.level
	var space := L.get_world_3d().direct_space_state
	var sp: Array = W.collect(L)
	var by := {}; var bad := {}; var probs := {}
	_p("[water351-probe] %d pieces (water351 %s)" % [sp.size(), "on" if W.ON else "off"])
	for s in sp:
		if W.ON and W.inst != null and W.inst._hidden(s):
			by[s.src + ":gone"] = int(by.get(s.src + ":gone", 0)) + 1
			continue
		var r := W.audit(space, s)
		by[s.src] = int(by.get(s.src, 0)) + 1
		var c: Vector3 = s.c
		_p("[water351-probe] %s %s at (%.1f, %.2f, %.1f) %.1fx%.1f m | floor gap %.0f..%.0f mm, spread %.2f, ny %.3f, miss %d, wall %s, roof %s%s" % [
			s.src, s.kind, c.x, c.y, c.z, s.hx * 2, s.hz * 2, r.gap_min * 1000, r.gap_max * 1000, r.spread, r.ny_min, r.miss,
			r.wall if r.wall != "" else "-", r.roof if r.roof != "" else "-", " (all)" if r.roof_all else ""])
		for pr: String in r.probs:
			_p("[water351-probe]    PROBLEM " + pr)
			var k := pr.split(" (")[0].split(" ")[0] + " " + pr.split(" ")[1]
			probs[k] = int(probs.get(k, 0)) + 1
		if not r.probs.is_empty(): bad[s.src] = int(bad.get(s.src, 0)) + 1
	if W.inst != null: _p("[water351-probe] FIX " + str(W.inst.stats))
	_p("[water351-probe] SUMMARY pieces %s | with problems %s | problems %s" % [by, bad, probs])
	# what moves: the water materials (TIME in the shader = animated)
	var seen := {}
	for mi in L.find_children("*", "GeometryInstance3D", true, false):
		var nm := String(mi.name).to_lower()
		var m: Material = (mi as GeometryInstance3D).material_override
		if m == null and mi is MeshInstance3D and (mi as MeshInstance3D).mesh != null and (mi as MeshInstance3D).mesh.get_surface_count() > 0:
			m = (mi as MeshInstance3D).get_active_material(0)
		if m == null: continue
		var water := nm.contains("water") or nm.contains("pool") or (m.resource_name.to_lower().contains("water"))
		if not water: continue
		var key := "%s|%s" % [m.get_class(), m.resource_name]
		if seen.has(key): continue
		seen[key] = true
		var moves := m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.code.contains("TIME")
		_p("[water351-probe] MAT %s on %s: %s" % [key, mi.get_path(), "moves (TIME)" if moves else "still"])
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(lines) + "\n")
	get_tree().quit(0)
