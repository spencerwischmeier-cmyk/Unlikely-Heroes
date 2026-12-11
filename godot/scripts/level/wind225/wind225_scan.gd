extends Node
## wind225 scan (`--wind225-scan`, with --no-title --no-bots --no-cutscenes --no-capture): lists every shader in the level
## whose vertex() moves with TIME (things that sway), how many meshes / instances use it, whether it already follows
## wind225, an example node path and the area it sits in. Then quits.

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	for i in 120:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var L = Game.level
	var by := {}     # Shader -> { n, inst, ex, areas }
	var sways := {}  # Shader -> bool
	for gi in L.find_children("*", "GeometryInstance3D", true, false):
		var mats: Array = []
		var g := gi as GeometryInstance3D
		if g.material_override: mats.append(g.material_override)
		if g is MeshInstance3D and (g as MeshInstance3D).mesh:
			var mi := g as MeshInstance3D
			for s in mi.mesh.get_surface_count():
				var m: Material = mi.get_surface_override_material(s)
				if m == null: m = mi.mesh.surface_get_material(s)
				if m: mats.append(m)
		if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			for s in mm.mesh.get_surface_count():
				if mm.mesh.surface_get_material(s): mats.append(mm.mesh.surface_get_material(s))
		for m in mats:
			if not (m is ShaderMaterial) or (m as ShaderMaterial).shader == null: continue
			var sh: Shader = (m as ShaderMaterial).shader
			if not sways.has(sh):
				var code := sh.code
				var vi := code.find("void vertex()")
				var body := code.substr(vi, 1600) if vi >= 0 else ""
				var end := body.find("\n}")
				if end > 0: body = body.substr(0, end)
				sways[sh] = body.contains("TIME")
				if sways[sh]: by[sh] = { n = 0, inst = 0, ex = "", areas = {}, w = code.contains("wind225") }
			if not sways[sh]: continue
			var e: Dictionary = by[sh]
			e.n += 1
			e.inst += (g as MultiMeshInstance3D).multimesh.instance_count if g is MultiMeshInstance3D else 1
			if e.ex == "": e.ex = _path(g)
			if e.n <= 40:
				var a: String = Snd.director._locate(g.global_position) if Snd.director else "?"
				e.areas[a] = int(e.areas.get(a, 0)) + 1
	for sh: Shader in by:
		var e: Dictionary = by[sh]
		var id: String = sh.resource_path.get_file() if sh.resource_path != "" else _first(sh.code)
		print("[wind225] SWAY %-44s nodes %4d inst %6d wind225 %s areas %s e.g. %s" % [id, e.n, e.inst, e.w, e.areas, e.ex])
	get_tree().quit()

func _first(code: String) -> String:
	for ln in code.split("\n"):
		var s := ln.strip_edges()
		if s.begins_with("uniform") or s.begins_with("global uniform"): return "inline{" + s.left(36) + "}"
	return "inline{?}"

func _path(n: Node) -> String:
	var s := []
	for i in 4:
		if n == null or n == Game.level: break
		s.append(String(n.name)); n = n.get_parent()
	return "/".join(s)
