extends Node
## calm172 (2026-12-09, "make what exists look good"; PC first, phones unchanged in cost): two calm-down passes, nothing is added.
##   LITTER   plaza and terrace walk (the route from the viaduct gate across the plaza to Pier A, and from the plaza west through the
##            terrace): the loose floor litter within 6 m of the route (luggage, cones, rubble chunks, knock-over cans / buckets /
##            bottles, pots / pumpkins) is thinned by about half, once the scatter and the reactive-prop passes have placed everything.
##            Pieces that overlap each other or sit nearest the walking line go first; at most half of the luggage goes, so a dropped
##            suitcase or two still tells the panic story; big set pieces (luggage carts, sandbags, sawhorses, sky cars) stay. A
##            toppled fruit stall (planks, awning strips, melons all over the cobbles) standing right in the walking line (3.5 m)
##            is removed whole. Chaos instances are shrunk away (their `xfs` meta too, so liberation's tidy-up cannot bring them
##            back); reactive props are freed and dropped from their system's lists. Scatter is random per run, so it is the
##            same rule each time, not a fixed list.
##   SPACING  Pier A (and every other place): crowd people never stand inside each other. Every frame the people near Vesk that are
##            not in the evacuation queue are eased apart to at least MIN_GAP (1.15 m), queue members stay where they are and the
##            others give way to them, only onto walkable cells. This replaces the 0.75 m push that let five workers pile up
##            round the queue and the hero on Pier A.
## `--no-calm172` leaves both out (flags `--no-calm172-litter`, `--no-calm172-spacing` one by one), `--calm172-log` prints counts.
const P501 := preload("res://scripts/level/perf501/perf501.gd")
const Spread := preload("res://scripts/level/layout/spread.gd")
const S495 := preload("res://scripts/level/stuck495/stuck495.gd")   # stuck495

const NEAR := 6.0            # m from the route
const KEEP_STORY := 0.5      # at most this share of the luggage goes
const WRECK_LINE := 3.5      # a toppled stall this close to the walking line goes
const O620 := preload("res://scripts/level/o620/o620.gd")   # o620: positions side by side
const F360 := preload("res://scripts/level/farlife360/farlife360.gd")
const L827 := preload("res://scripts/level/l827/l827.gd")
const L763 := preload("res://scripts/level/l763/l763.gd")
const MIN_GAP := 1.15
const HERO_GAP := 0.95
const SPACING_R := 30.0      # people within this of Vesk are checked
## route legs in ORIGINAL coordinates (x, y, z), converted with Spread.at(); plaza east, then plaza west and the terrace
const ROUTE := [
	[Vector3(0, 0.1, 54), Vector3(0, 0.1, 40), Vector3(8, 0.1, 30), Vector3(18, 0.1, 22), Vector3(39, 0.1, 22)],
	[Vector3(8, 0.1, 30), Vector3(-16, 0.1, 30), Vector3(-36, 0.1, 37), Vector3(-46, 0.1, 44), Vector3(-55, 4.9, 3)],
]
const LUGGAGE := ["suitcase_teal", "suitcase_coral", "suitcase_mustard", "duffel"]
const LOOSE := ["suitcase_teal", "suitcase_coral", "suitcase_mustard", "duffel", "rubble", "cone"]
const BIG := ["luggage_cart", "sandbags", "sawhorse", "skycar"]

var _L: Node3D
var _log := OS.get_cmdline_user_args().has("--calm172-log")
var _litter_on := not OS.get_cmdline_user_args().has("--no-calm172-litter")
var _spacing_on := not OS.get_cmdline_user_args().has("--no-calm172-spacing")
var _route: Array = []       # legs of Vector3 (final coordinates)
var _done := false
var _f := 0
var _crowd: Node = null
var _seed := 0

func _ready() -> void:
	_L = get_parent()
	for leg in ROUTE:
		var out: Array = []
		for p in leg: out.append(Spread.at(p))
		_route.append(out)
	set_physics_process(_litter_on)
	set_process(_spacing_on)

# ------------------------------------------------------------------ litter
func _physics_process(_dt: float) -> void:
	_f += 1
	if _done or _f % 20 != 0: return
	if _f < 3000 and not _ready_to_thin(): return
	set_physics_process(false)
	await _thin()
	_done = true      # (after o952's slices: plaza178 and props211 go on from what the thinning left)

## the scatter and the reactive-prop passes (they place a few clusters per physics frame) have finished
func _ready_to_thin() -> bool:
	var s := _L.get_node_or_null("ChaosScatter")
	if s != null and s.is_physics_processing(): return false
	for n in ["React44", "React71", "React73"]:
		var r := _L.get_node_or_null(n)
		if r != null and r.get("stats") is Dictionary and not bool((r.stats as Dictionary).get("ready", true)): return false
	return true

## distance (xz) from p to the route and the route height there; INF when no leg is within NEAR
func _route_dist(p: Vector3) -> Vector2:
	var best := Vector2(INF, 0)
	for leg in _route:
		for i in (leg as Array).size() - 1:
			var a: Vector3 = leg[i]; var b: Vector3 = leg[i + 1]
			var ab := Vector2(b.x - a.x, b.z - a.z)
			var l2 := ab.length_squared()
			var u := clampf(Vector2(p.x - a.x, p.z - a.z).dot(ab) / l2, 0.0, 1.0) if l2 > 0.0001 else 0.0
			var q := Vector2(a.x, a.z) + ab * u
			var d := Vector2(p.x, p.z).distance_to(q)
			var y := lerpf(a.y, b.y, u)
			if d < best.x and absf(p.y - y) < 1.6: best = Vector2(d, y)
	return best

const O952 := preload("res://scripts/level/o952/o952.gd")
func _thin() -> void:
	var turn := O952.new()
	var loose: Array = []     # { kind, pos, d, ref... }
	var big: Array = []       # positions of set pieces (for the overlap count)
	var wrecks: Array = []
	for k in (preload("res://scripts/level/boot299/boot299.gd").kept(_L, "chaos").duplicate() if preload("res://scripts/level/o952/o952.gd").ON and preload("res://scripts/level/boot299/boot299.gd").ON else _L.find_children("Chaos_*", "MultiMeshInstance3D", true, false)):      # (the list boot299 keeps)
		if not is_instance_valid(k): continue
		var mmi := k as MultiMeshInstance3D
		if mmi == null: continue
		var kind := String(mmi.name).trim_prefix("Chaos_")
		var mm := mmi.multimesh
		if mm == null or not (kind in LOOSE or kind in BIG or kind == "stall_wreck"): continue
		var xfs: Array = mmi.get_meta("xfs", [])
		for i in mini(xfs.size(), mm.instance_count):
			if not await turn.on(self): return
			if not is_instance_valid(mmi): break
			var o: Vector3 = mmi.global_transform * (xfs[i] as Transform3D).origin
			if (xfs[i] as Transform3D).basis.get_scale().x < 0.01: continue   # already gone
			var rd := _route_dist(o)
			if rd.x > NEAR + 1.0: continue
			if kind == "stall_wreck":
				if rd.x <= WRECK_LINE: wrecks.append({ mmi = mmi, i = i, pos = o })
				else: big.append(o)
			elif kind in BIG: big.append(o)
			elif rd.x <= NEAR: loose.append({ kind = kind, pos = o, d = rd.x, mmi = mmi, i = i })
	for n in ["React44", "React71"]:
		var r := _L.get_node_or_null(n)
		if r == null: continue
		for it in r.items:
			if String(it.get("kind", "")) != "knock" or not is_instance_valid(it.node): continue
			var o: Vector3 = (it.node as Node3D).global_position
			var rd := _route_dist(o)
			if rd.x <= NEAR: loose.append({ kind = "knock", pos = o, d = rd.x, sys = r, item = it })
	var r73 := _L.get_node_or_null("React73")
	if r73 != null:
		for it in r73.items:
			if String(it.get("kind", "")) != "pot" or not is_instance_valid(it.node): continue
			var o: Vector3 = (it.node as Node3D).global_position
			var rd := _route_dist(o)
			if rd.x <= NEAR: loose.append({ kind = "pot", pos = o, d = rd.x, sys = r73, item = it })
	# the toppled stalls in the walking line go whole
	for w in wrecks:
		_gone(w)
		if not await turn.on(self): return

	# overlap: other litter within 1 m, or a set piece within 1.8 m
	for a in loose:
		if not await turn.on(self): return
		var ov := 0
		for b in loose:
			if a != b and (a.pos as Vector3).distance_to(b.pos) < 1.0: ov += 1
		for p in big:
			if (a.pos as Vector3).distance_to(p) < 1.8: ov += 1
		a.score = ov * 2.0 + (1.0 - a.d / NEAR)
	loose.sort_custom(func(x, y): return x.score > y.score)
	var lug_total := 0
	for a in loose: if a.kind in LUGGAGE: lug_total += 1
	var lug_cap := int(floor(lug_total * KEEP_STORY))
	var want := int(ceil(loose.size() * 0.5))
	var removed := 0; var lug_removed := 0
	for a in loose:
		if removed >= want: break
		if a.kind in LUGGAGE:
			if lug_removed >= lug_cap: continue
			lug_removed += 1
		_gone(a); removed += 1
		if not await turn.on(self): return
	if _log: print("[calm172] litter near the route: ", loose.size(), " loose pieces, removed ", removed, " (luggage ", lug_removed, "/", lug_total, "), stalls removed ", wrecks.size())

## g962 (`--no-g962` = off): the scatter pass lights its small fires on a heap of rubble. The thinning (here and plaza178's,
## which uses _gone too) took the heap from under the plaza's, and the fire and its scorch mark were left on bare paving. Is a fire burning on this heap?
static var G962 := not OS.get_cmdline_user_args().has("--no-g962")
func _burning(group: Node, at: Vector3) -> bool:
	for f in group.get_children():   # chaos.gd lays one scorch mark, half a metre under the flames, for each fire, beside the heaps
		var d := f as Decal
		if d and d.is_visible_in_tree() and d.texture_albedo is GradientTexture2D and Vector2(d.global_position.x - at.x, d.global_position.z - at.z).length() < 0.7 and absf(d.global_position.y - at.y) < 1.5: return true
	return false

## remove one piece (a chaos instance or a reactive prop)
func _gone(a: Dictionary) -> void:
	if a.has("mmi"):
		if not is_instance_valid(a.mmi): return
		var mmi: MultiMeshInstance3D = a.mmi
		var xfs: Array = mmi.get_meta("xfs", [])
		if G962 and String(mmi.name).begins_with("Chaos_rubble") and _burning(mmi.get_parent(), mmi.global_transform * (xfs[a.i] as Transform3D).origin): return
		S495.litter_gone(mmi, a.i)     # stuck495: its solid box goes with it
		var o: Vector3 = (xfs[a.i] as Transform3D).origin
		var t := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), o)
		mmi.multimesh.set_instance_transform(a.i, t)
		xfs[a.i] = t
		mmi.set_meta("xfs", xfs)
		return
	var sys: Node = a.sys; var it: Dictionary = a.item
	for arr_name in ["items", "near", "active", "resting"]:
		var arr = sys.get(arr_name)
		if arr is Array: (arr as Array).erase(it)
	if is_instance_valid(it.node): (it.node as Node).queue_free()

# ------------------------------------------------------------------ spacing
var _pick: Array = []; var _pf := 0; var _pn := -1; var _pat := Vector3.ZERO      # perf501
func _process(dt: float) -> void:
	if _crowd == null:
		_crowd = _L.get_node_or_null("Panic/Crowd")
		if _crowd == null: return
	var cr := _crowd
	if not bool(cr.get("ready_")) and cr.get("people") == null: return
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl): return
	var pp := pl.global_position
	var near: Array = []
	var from: Array = cr.people
	if P501.ON:       # perf501: only those who could be in reach before the next look round
		if _pf <= 0 or _pn != from.size() or pp.distance_squared_to(_pat) > 25.0:
			_pf = 6; _pn = from.size(); _pat = pp; _pick.clear()
			for p in from: if Vector2(p.pos.x - pp.x, p.pos.z - pp.z).length_squared() < (SPACING_R + 8.0) * (SPACING_R + 8.0): _pick.append(p)
		_pf -= 1
		from = _pick
	for p in from:
		if p.state == "gone" or p.state == "board" or not p.active or not p.node.visible: continue
		var d := Vector2(p.pos.x - pp.x, p.pos.z - pp.z)
		if d.length_squared() < SPACING_R * SPACING_R and absf(p.pos.y - pp.y) < 6.0: near.append(p)
	var n := near.size()
	if P501.CHECK:
		var old: Array = cr.people.filter(func(p): return p.state != "gone" and p.state != "board" and p.active and p.node.visible and Vector2(p.pos.x - pp.x, p.pos.z - pp.z).length_squared() < SPACING_R * SPACING_R and absf(p.pos.y - pp.y) < 6.0)
		var same := old.size() == n
		for i in (n if same else 0): if not is_same(old[i], near[i]): same = false
		P501.count("crowd", same)
	if n < 2: return
	var step := 3.5 * dt
	var at := PackedVector3Array()      # o620: their places as they stand now
	for p in near: at.append(p.pos)
	for i in n:
		var a: Dictionary = near[i]
		var hv := Vector2(a.pos.x - pp.x, a.pos.z - pp.z)    # Vesk is a body too: nobody stands inside him
		if hv.length() < HERO_GAP and absf(a.pos.y - pp.y) < 2.0 and a.state != "queue" and not preload("res://scripts/level/g1150/g1150.gd").seated(cr, a):      # g1150: nor pushes anybody off a bench
			_nudge(cr, a, (hv / maxf(hv.length(), 0.01) if hv.length() > 0.01 else Vector2(1, 0)) * minf(HERO_GAP - hv.length(), step * 2.0))
			at[i] = a.pos
		for j in range(i + 1, n):
			if O620.ON and (absf(at[i].x - at[j].x) > MIN_GAP + 0.01 or absf(at[i].z - at[j].z) > MIN_GAP + 0.01):
				if O620.CHECK: O620.count("too close", Vector2(a.pos.x - near[j].pos.x, a.pos.z - near[j].pos.z).length() >= MIN_GAP)
				continue
			var b: Dictionary = near[j]
			if a.layer != b.layer: continue
			var dv := Vector2(a.pos.x - b.pos.x, a.pos.z - b.pos.z)
			var dd := dv.length()
			if dd >= MIN_GAP or absf(a.pos.y - b.pos.y) > 1.5: continue
			if a.state == "queue" and b.state == "queue": continue
			var dir := dv / dd if dd > 0.01 else Vector2(cos(i * 2.4 + j), sin(i * 2.4 + j))
			var gap: float = L827.gap(cr, a, b, MIN_GAP)      # l827: closer in a narrow place, or nobody gets by
			if dd >= gap: continue
			var move := minf(gap - dd, step * 2.0)
			move = L763.ease(a, b, dd, move, dt)      # l795: two standing people don't slide apart at a run
			var qa: bool = a.state == "queue" or a.get("u371_on", false); var qb: bool = b.state == "queue" or b.get("u371_on", false)   # (use371: someone at a prop stays put)
			if qa: _nudge(cr, b, L763.round_them(b, a, -dir * move))      # l763: a walker goes round them
			elif qb: _nudge(cr, a, L763.round_them(a, b, dir * move))
			else:
				_nudge(cr, a, F360.give2(a, b, dir * move * 0.5))     # farlife360: a walker steps round a stander, not shoves it along
				_nudge(cr, b, F360.give2(b, a, -dir * move * 0.5))
			at[i] = a.pos; at[j] = b.pos

## move a person by v (xz) when the cell there is walkable; else try each side of it
func _nudge(cr: Node, p: Dictionary, v: Vector2) -> void:
	var ly: Dictionary = cr.layers[p.layer]
	for cand in [v, v.rotated(1.1), v.rotated(-1.1)]:
		var np: Vector3 = p.pos + Vector3(cand.x, 0, cand.y)
		if cr._walk_at(ly, cr._cell(ly, np)) != 0:
			p.pos = np
			p.node.position = np
			return
