extends RefCounted
## cam188 (`--no-cam188` = off): the black board at the plaza entry. Beta pass 40 (first plaza fight frame): next to the tipped tram car on the viaduct
## (scripts/level/areas/w_routes.gd:251, `C.prop("tram_car", (-1, 1.3, 83), ...)`, built by layout/chaos.gd as the multimesh `Chaos_tram_car`, mesh
## models/chaos/tram_car.glb) the car's dark undercarriage (bogies, pantograph base: one flat colour (0.15, 0.17, 0.20), metallic 0.4) lies on its
## side facing the viaduct, and with nothing to reflect (metallic) it renders as a flat black slab. Only the material is changed: a slate with no
## metallic (the same material on the upright car at (9, 0, 102) benefits too). The "LINE DOWN. JUMP THE GAP OR RIDE THE CABLE" sign beside it is a
## real sign (a dark board with white lettering) and is left alone.
static func apply(L: Node) -> int:
	var n := 0
	for mi in L.find_children("Chaos_tram_car", "MultiMeshInstance3D", true, false):
		var mm := (mi as MultiMeshInstance3D).multimesh
		if mm == null or not (mm.mesh is ArrayMesh): continue
		var am := mm.mesh as ArrayMesh
		for s in am.get_surface_count():
			var m := am.surface_get_material(s) as StandardMaterial3D
			if m == null or m.has_meta(&"cam188"): continue
			var c := m.albedo_color
			if absf(c.r - 0.1513) > 0.01 or absf(c.g - 0.1689) > 0.01 or absf(c.b - 0.1993) > 0.01: continue
			var d := m.duplicate() as StandardMaterial3D
			d.albedo_color = Color(0.30, 0.35, 0.42)
			d.metallic = 0.05
			d.roughness = 0.65
			d.set_meta(&"cam188", true)
			am.surface_set_material(s, d)
			n += 1
	return n
