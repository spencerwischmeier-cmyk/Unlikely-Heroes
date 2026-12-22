extends Node
## g659 dev check (`--g659-test`, headless with --no-title --no-cutscenes --no-bots --fixed-fps 60):
##   each door told to g659: hidden by cam146 as in play, every part of it must be off the lens's layers, and back as it was after;
##   the same rolled up (the frame must stay); a part another pass holds hidden must stay so; colliders on throughout.
##   Then a survey: every body cam146 / cam92 hides by one mesh alone, with loose pieces left standing inside its box.
const G := preload("res://scripts/level/g659/g659.gd")
const LH := preload("res://scripts/level/cam146/lens_hide.gd")
var bad := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_main.call_deferred()

func _ok(what: String, y: bool) -> void:
	print("[g659] ", "PASS " if y else "FAIL ", what)
	if not y: bad += 1

func _main() -> void:
	for i in 1800: await get_tree().physics_frame
	var c = Game.level.find_child("Cam146", true, false)
	if c == null: print("[g659] no cam146"); get_tree().quit(); return
	c.set_process(false)
	if G.ON: _doors(c); _company(c); _gate(c)
	_survey(c)
	print("[g659] ", "ALL PASS" if bad == 0 else "%d FAILED" % bad)
	get_tree().quit()

func _doors(c) -> void:
	_ok("three doors", G._doors.size() == 3)
	for id in G._doors:
		var d: Dictionary = G._doors[id]
		var slab := instance_from_id(id) as MeshInstance3D; var n := instance_from_id(d.node) as Node3D
		var body := slab.get_child(0) as StaticBody3D
		var mine: Array = G._drawn(n)
		var fr: Array = G._nodes(d.frame)
		var at := str(n.global_position.snapped(Vector3.ONE * 0.1))
		_ok("%s: %d pieces on the door, %d of %d in the frame still there" % [at, mine.size(), fr.size(), d.frame.size()], fr.size() == d.frame.size() and fr.size() >= 5 and mine.size() > 8)
		_ok(at + ": every frame piece still draws its own mesh", fr.all(func(m): return m.is_inside_tree() and m.is_visible_in_tree() and (not m is MeshInstance3D or m.mesh != null)))
		var was := {}
		for m in mine + fr: was[m.get_instance_id()] = m.layers
		_ok(at + ": all drawn to begin with", not was.values().has(0))
		c._touch(body.get_rid(), true, body)
		_ok(at + ": cam146 took the slab", slab.layers == 0)
		_ok(at + ": and all of the door and frame", (mine + fr).all(func(m): return m.layers == 0))
		_ok(at + ": the body still stops Vesk", body.collision_layer & 1 == 1 and not (body.get_child(0) as CollisionShape3D).disabled)
		LH.hide(fr[0])
		c._seen.clear(); c._release(9.0, Vector3(0, 900, 0))
		_ok(at + ": what another pass holds stays hidden", fr[0].layers == 0)
		LH.show(fr[0])
		_ok(at + ": all back as it was", (mine + fr).all(func(m): return m.layers == was[m.get_instance_id()]))
		var y := n.position.y; n.position.y += 4.8
		LH.hide(slab)
		_ok(at + ": rolled up, the door goes and the frame stays", mine.all(func(m): return m.layers == 0) and fr.all(func(m): return m.layers != 0))
		n.position.y = y      # (rolling down again while hidden: still gives back what it took)
		LH.show(slab)
		_ok(at + ": and comes back", (mine + fr).all(func(m): return m.layers == was[m.get_instance_id()]))

## the red gates' posts and the vault door: through cam146 and through cam92
func _company(c) -> void:
	_ok("11 props with trim, and 4 wall pieces with g663: %d" % G._with.size(), G._with.size() == (15 if preload("res://scripts/level/g663/g663.gd").ON else 11))
	var c92 = Game.cam.get("_c92")
	for id in G._with:
		var m := instance_from_id(id) as MeshInstance3D
		_ok("the mesh is still there", m != null and m.mesh != null and m.is_inside_tree())
		if m == null: continue
		var ps: Array = G._company(m)
		var at := "%s %s" % [m.get_parent().name, m.global_position.snapped(Vector3.ONE * 0.1)]
		var b: Node = null
		for r in c.blocks: if c.blocks[r].ms.has(m): b = c.blocks[r].n
		_ok("%s: %d pieces go with it (%s)" % [at, ps.size(), ", ".join(ps.slice(0, 3).map(func(p): return String(p.name)))], ps.size() > 0)
		if b == null: print("[g659] ", at, " is no cam146 block"); continue
		var was: Array = ps.map(func(p): return p.layers)
		c._touch(b.get_rid(), true, b)
		_ok(at + ": cam146 hides all of it", m.layers == 0 and ps.all(func(p): return p.layers == 0))
		c._seen.clear(); c._release(9.0, Vector3(0, 900, 0))
		_ok(at + ": and gives it back", m.layers != 0 and ps.map(func(p): return p.layers) == was)
		c92._props.erase(b.get_rid()); c92._budget = 9
		if c92._classify(b.get_rid(), b): _ok(at + ": cam92 has it whole", c92.is_prop(b.get_rid(), b) and ps.all(func(p): return c92._ent[b.get_rid()].ms.has(p)))

## g663: the arena gate's leaves: shut, both go by either; one slid away, each for itself
func _gate(c) -> void:
	var on: bool = preload("res://scripts/level/g663/g663.gd").ON
	_ok("the gate's two leaves are known" if on else "no pair without g663", G._pairs.size() == (2 if on else 0))
	for id in G._pairs:
		var m := instance_from_id(id) as MeshInstance3D
		var pr: Array = G._pairs[id]
		var a := instance_from_id(pr[0]) as Node3D; var b := instance_from_id(pr[1]) as Node3D
		var mine: Node3D = a if a == m or a.is_ancestor_of(m) else b
		var other: Node3D = b if mine == a else a
		var own: Array = G._drawn(mine); var ps: Array = G._drawn(other)
		var body: Node = mine.find_children("*", "StaticBody3D", true, false)[0]
		_ok("%s: a cam146 block, %d and %d pieces" % [mine.name, own.size(), ps.size()], c.blocks.has(body.get_rid()) and c.blocks[body.get_rid()].ms.has(m) and ps.size() > 0)
		c._touch(body.get_rid(), true, body)
		_ok(mine.name + ": both leaves gone", (own + ps).all(func(p): return p.layers == 0))
		var body2: Node = other.find_children("*", "StaticBody3D", true, false)[0]
		c._touch(body2.get_rid(), true, body2)
		c._seen.clear(); c._seen[body2.get_rid()] = true; c._release(9.0, Vector3(0, 900, 0))
		_ok(mine.name + ": the lens still at the other: both stay gone", (own + ps).all(func(p): return p.layers == 0))
		c._seen.clear(); c._release(9.0, Vector3(0, 900, 0))
		_ok(mine.name + ": both back", (own + ps).all(func(p): return p.layers != 0))
		var was := other.position; other.position.x += 1.0
		LH.hide(m); other.position = was
		_ok(mine.name + ": gate open: only this leaf", own.all(func(p): return p.layers == 0) and ps.all(func(p): return p.layers != 0))
		LH.show(m)
		_ok(mine.name + ": and back", (own + ps).all(func(p): return p.layers != 0))

## bodies hidden by a mesh of their own, and the loose meshes standing wholly in that mesh's box (a little grown) that would stay
func _survey(c) -> void:
	var L = Game.level
	var c92 = Game.cam.get("_c92")
	var loose: Array = []
	for m in L.find_children("*", "MeshInstance3D", true, false):
		if m.mesh != null and m.is_visible_in_tree() and m.layers != 0: loose.append([m, m.global_transform * m.get_aabb()])
	var seen := {}
	for b in L.find_children("*", "StaticBody3D", true, false):
		var ms: Array = []
		var by := ""
		if c.blocks.has(b.get_rid()): ms = c.blocks[b.get_rid()].ms; by = "cam146"
		if c92 != null and c92._classify(b.get_rid(), b):
			var m2: Array = c92._find(b)
			if not m2.is_empty(): ms = ms + m2; by += " cam92"
		if ms.is_empty(): continue
		var box := AABB(); var first := true; var gone := {}
		for m in ms:
			if not is_instance_valid(m): continue
			var bx: AABB = m.global_transform * m.get_aabb()
			box = bx if first else box.merge(bx); first = false; gone[m.get_instance_id()] = true
			for p in G._drawn(instance_from_id(G._doors[m.get_instance_id()].node)) if G._doors.has(m.get_instance_id()) else []: gone[p.get_instance_id()] = true
			for p in G._company(m): gone[p.get_instance_id()] = true
		if box.size.y < 1.3: continue
		var left: Array = []
		var g := box.grow(0.2)
		for e in loose:
			if g.encloses(e[1]) and not gone.has(e[0].get_instance_id()) and e[1].size.length() > 0.4 and not String(e[0].name).ends_with("Shadow"): left.append(e)
		if left.is_empty(): continue
		var k := str(box.position.snapped(Vector3.ONE * 0.2))
		if seen.has(k): continue
		seen[k] = true
		var nm: Array = []
		for e in left.slice(0, 4): nm.append("%s %s" % [L.get_path_to(e[0]), e[1].size.snapped(Vector3.ONE * 0.1)])
		print("[g659] left\t%s\t%s\tat %s\tsize %s\t%d\t%s" % [by, L.get_path_to(b), box.get_center().snapped(Vector3.ONE * 0.1), box.size.snapped(Vector3.ONE * 0.1), left.size(), " | ".join(nm)])
	print("[g659] survey done")
