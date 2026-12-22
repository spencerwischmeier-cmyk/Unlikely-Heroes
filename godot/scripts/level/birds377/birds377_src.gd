extends RefCounted
## birds377: where level 1's birds live (read only; the logger and the fix both use it).
##   perched  life48/life70/life102 items (k "bird"), life163's nest gulls, the plaza pigeons, the turbine gulls (SkyPolish),
##            and birds377's own new birds
##   circling the plaza tower flock (PlazaLife.birds), the cableway/docks gull wheels (Life70Sky.gulls), the terrace gulls
##            (TerraceLife.gulls), the garden birds (GardenLife.birds)
## The far shader flocks (docks/sky.gd, route_life, air150) are out: they are specks in the sky, never near Vesk.
## Each entry: { sys, kind ("perch"|"circle"), n: Node3D, wl, wr (wing pivots or meshes, may be null), d (its source dict) }

const NAMES := ["Life48", "Life70", "Life102", "Life163", "PlazaLife", "SkyPolish", "Life70Sky", "TerraceLife", "GardenLife", "Birds377"]

static func node(L: Node, nm: String) -> Node:
	if L == null: return null
	var n := L.get_node_or_null(nm)
	if n == null: n = L.find_child(nm, true, false)
	return n

static func collect(L: Node, found = null) -> Array:      # found (spike498): name -> its node, already looked up
	var out: Array = []
	for nm in NAMES:
		var s: Node = node(L, nm) if found == null else (found.get(nm) if is_instance_valid(found.get(nm)) else null)
		if s == null: continue
		match nm:
			"Life48", "Life70", "Life102":
				for it in s.items:
					if it.k == "bird": out.append({ sys = nm, kind = "perch", n = it.n, wl = it.wl, wr = it.wr, d = it })
			"Life163":
				for g in s.gulls: out.append({ sys = nm, kind = "perch", n = g.n, wl = g.wl, wr = g.wr, d = g })
			"PlazaLife":
				for pg in s.pigeons: out.append({ sys = "Pigeons", kind = "perch", n = pg.node, wl = pg.get("wl"), wr = pg.get("wr"), d = pg })
				for b in s.birds: out.append({ sys = "PlazaFlock", kind = "circle", n = b.node, wl = b.wings[0], wr = b.wings[1], d = b })
			"SkyPolish":
				for b in s._birds: out.append({ sys = nm, kind = "perch", n = b.node, wl = b.wl, wr = b.wr, d = b })
			"Life70Sky":
				for g in s.gulls: out.append({ sys = nm, kind = "circle", n = g.n, wl = g.wl, wr = g.wr, d = g })
			"TerraceLife":
				for g in s.gulls: out.append({ sys = nm, kind = "circle", n = g.node, wl = g.wings[0], wr = g.wings[1], d = g })
			"GardenLife":
				for b in s.birds: out.append({ sys = nm, kind = "circle", n = b.n, wl = b.wings[0], wr = b.wings[1], d = b })
			"Birds377":   # every bird it flies (taken over or its own), under the system it came from
				for b in s.birds: out.append({ sys = b.sys, kind = "perch", n = b.n, wl = b.wl, wr = b.wr, d = b })
	var seen := {}
	var res: Array = []
	for i in range(out.size() - 1, -1, -1):   # birds377's own entry wins over the source's
		var e: Dictionary = out[i]
		if not is_instance_valid(e.n): continue
		var id: int = (e.n as Node).get_instance_id()
		if seen.has(id): continue
		seen[id] = true; res.append(e)
	return res
