extends RefCounted
## g811 (`--no-g811` = as before; PC only): the Market Terrace from the player's height, its five worst spots.
##   lip     g656's worn stair treads: where the nose is chipped the floor tiles' colour ran down over it like wet paint. The
##           whole nose now shows the step's side stone, with one clean edge (normals only, same shape)
##   foot    the brass posts of the stalls and the free-standing posts ended bare on the floor. A turned brass shoe, as mast() has
##   sink    the big rocks under two of the decks came up to 42 cm through the paving as flat grey patches. They hang lower
##   apart   loose things stood inside each other (a cone in a pumpkin, a suitcase in a shrub). The later one steps aside
##   counter the knocked-over stalls' counter was a solid block of wood: now a frame with boards off and a dark inside
## Shape and place only: same materials, no colliders, no random draws (nothing else in the level moves).
const Device := preload("res://scripts/device.gd")
const G878 := preload("res://scripts/level/g878/g878.gd")      # g878: apart() in every area
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g811") and Device.tier() == "pc" and not Device.lite()
static var LOG: bool = OS.get_cmdline_user_args().has("--g811-log")

# ------------------------------------------------------------------ stair noses
const SIDE_Y := 0.5       # ground.gdshader draws the top's tiles where a normal points up by more than 0.6

## a finished tread (nose at -z, first edge at z `nose`): every face of the nose keeps to the shader's side stone
static func lip(st: SurfaceTool, nose: float) -> SurfaceTool:
	if not ON: return st
	st.deindex()
	var a := st.commit_to_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var ends := 0.0
	for p in v: ends = maxf(ends, p.x)
	for t in range(0, v.size(), 3):
		if (v[t].z + v[t + 1].z + v[t + 2].z) / 3.0 > nose + 0.036: continue
		for i in range(t, t + 3):
			if absf(v[i].x) < ends - 0.03 and absf(n[i].x) > 0.12:      # the joints' sides caught the low sun as bright ticks
				n[i] = Vector3(signf(n[i].x) * 0.12, n[i].y, minf(n[i].z, -0.2)).normalized()
			if n[i].y <= SIDE_Y: continue
			var flat := Vector2(n[i].x, minf(n[i].z, -0.05)).normalized() * sqrt(1.0 - SIDE_Y * SIDE_Y)
			n[i] = Vector3(flat.x, SIDE_Y, flat.y)
	a[Mesh.ARRAY_NORMAL] = n
	var out := SurfaceTool.new(); out.create_from_arrays(a)
	return out

# ------------------------------------------------------------------ post feet
static var _foot: Mesh

## a turned shoe round the foot of a post of radius r standing at `pos`
static func foot(TK, pos: Vector3, r: float, high := 1.0) -> void:
	if not ON: return
	if _foot == null:      # for a post of 8 cm
		_foot = load("res://scripts/level/look501/look501.gd")._lathe("g811_foot", [0.165, 0.0, 0.17, 0.006, 0.17, 0.022, 0.158, 0.032, 0.128, 0.04, 0.112, 0.056, 0.106, 0.09, 0.112, 0.098, 0.112, 0.112, 0.104, 0.12, 0.078, 0.122], 20)
	TK.add(_foot, TK.mat("brass"), Transform3D(Basis.from_scale(Vector3(1, high, 1) * r / 0.08), pos), false)

## tkit post(): only the free-standing ones (railings, table legs and signposts are shorter)
static func post(TK, pos: Vector3, h: float, r: float) -> void:
	if h >= 1.9: foot(TK, pos, r)

# ------------------------------------------------------------------ rocks under the decks
## how much lower a hanging rock must sit so that its bumps end 20 cm under its deck (which lies 1 m over the rock's `top`)
static func sink(rock: Mesh, depth: float) -> float:
	return maxf(0.0, (rock.get_aabb().end.y - 0.5) * depth - 0.8) if ON else 0.0

# ------------------------------------------------------------------ loose things
const AREA := AABB(Vector3(-140, -6, -14), Vector3(95, 26, 80))      # the terrace, after the spread
const WIDE := { rubble = 0.85, stall_wreck = 1.7, mk_crate_spill = 0.8, luggage_cart = 1.1, sandbags = 0.8, sawhorse = 0.8, cone = 0.22 }
const ROOM := { shrub = 0.5, drum = 0.45, sheet = 0.45, pumpkin = 0.3 }
static var _piles: Array = []      # [kind, drawn node, its places in the node] of what the panic dropped
static var _still: Array = []      # [place, radius] of those near the terrace, read when first asked for (the spread moves the nodes)
static var _there: Array = []      # [place, radius] of the loose things put down so far
static var _cells := {}            # both lists by 5 m square of floor (o929: going through all of them for each new thing took 1.7 s of the load)

## a new level's loose things begin
static func fresh() -> void:
	_there.clear(); _still.clear(); _cells.clear()
	_piles = _piles.filter(func(p: Array) -> bool: return is_instance_valid(p[1]) and not (p[1] as Node).is_queued_for_deletion())

static func note(kind: String, node: Node3D, places: Array) -> void:
	if ON: _piles.append([kind, node, places]); _still.clear(); _cells.clear()

static func _read() -> void:
	for p in _piles:
		if not is_instance_valid(p[1]) or not (p[1] as Node).is_inside_tree(): continue
		var x: Transform3D = (p[1] as Node3D).global_transform
		for q: Transform3D in p[2]:
			var at := x * q.origin
			if G878.ON or AREA.has_point(at): _still.append([at, WIDE.get(p[0], 0.42)])
	if G878.ON: _still.append_array(G878.TAKEN)
	_cells.clear()
	for t in _still + _there: _file(t)
	if LOG: print("[g811] %d dropped things" % _still.size())

## those of them that matter within 5 m of p
static func _near(p: Vector3) -> Array:
	if _still.is_empty(): _read()
	var c := _cell(p); var out := []
	for x in 3:
		for z in 3:
			for t in _cells.get(c + Vector2i(x - 1, z - 1), []):
				if absf(t[0].x - p.x) < 5.0 and absf(t[0].z - p.z) < 5.0: out.append(t)
	return out

static func _cell(p: Vector3) -> Vector2i: return Vector2i(floori(p.x / 5.0), floori(p.z / 5.0))

static func _file(t: Array) -> void:
	var c := _cell(t[0])
	if not _cells.has(c): _cells[c] = []
	_cells[c].append(t)

static func _gap(p: Vector3, r: float, near: Array) -> float:
	var g := INF
	for t in near:
		if absf(t[0].y - p.y) < 1.2: g = minf(g, Vector2(t[0].x - p.x, t[0].z - p.z).length() - r - t[1])
	return g

## where a loose thing found its place at p: p itself, or the nearest free spot when something already stands there.
## free.call(place) -> its floor height there, or INF
static func apart(kind: String, p: Vector3, free: Callable) -> Vector3:
	if not ON or not (G878.ON or AREA.has_point(p)): return p
	var r: float = G878.TUFT if G878.ON and kind == "tuft" else ROOM.get(kind, 0.25)
	var best := p; var near := _near(p)
	if _gap(p, r, near) < -0.1:
		var found := false
		for ring in ([0.4, 0.7, 1.0, 1.4, 1.8, 2.2, 2.6, 3.1, 3.6] if G878.ON else [0.4, 0.7, 1.0, 1.4, 1.8]):
			for k in 12:
				var q: Vector3 = p + Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0)) * ring
				if _gap(q, r, near) < 0.05: continue
				var y: float = free.call(q)
				if y == INF or absf(y - p.y) > 0.05: continue
				best = Vector3(q.x, y, q.z); found = true; break
			if found: break
		if LOG: print("[g811] %s %s -> %s" % [kind, p, best if found else "stays"])
	_there.append([best, r]); _file(_there.back())
	return best

# ------------------------------------------------------------------ the wrecked stall's counter
## wreck515's boards(): h = half size, x the long side, y the thin one. A frame, boards with gaps, two broken, a dark inside
static func counter(h: Vector3, st: SurfaceTool, plank: Callable) -> Mesh:
	var T := 0.022; var P := 0.045
	var put := func(half: Vector3, at: Vector3) -> void: plank.call(st, half, at)
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			put.call(Vector3(P, P, h.z - 0.002), Vector3(x * (h.x - P - T), y * (h.y - P - T), 0))      # the four posts
		for z in [-1.0, 1.0]: put.call(Vector3(P * 0.8, h.y - P * 2.0 - T, P * 0.8), Vector3(x * (h.x - P - T), 0, z * (h.z - P)))
	for y in [-1.0, 1.0]:
		for z in [-1.0, 1.0]: put.call(Vector3(h.x - P * 2.0 - T, P * 0.8, P * 0.8), Vector3(0, y * (h.y - P - T), z * (h.z - P)))
	# the boards of the four long sides: [the way the face looks, the half width across its boards, boards]
	var faces := [[Vector3.UP, h.z, 5], [Vector3.DOWN, h.z, 5], [Vector3.BACK, h.y, 4], [Vector3.FORWARD, h.y, 4]]
	for f in 4:
		var out: Vector3 = faces[f][0]; var n: int = faces[f][2]; var w: float = faces[f][1] / n
		var across := Vector3.BACK if f < 2 else Vector3.UP
		var deep: float = (h.y if f < 2 else h.z) - T * 0.5
		for i in n:
			var k := _r(i + f * 7.0, 3.0); var mid: Vector3 = across * (-faces[f][1] + w * (2 * i + 1)) + out * (deep - 0.004 * k)
			var wide := w * (0.93 if f < 2 else 0.95)
			var hv: Callable = func(half: float, wd: float) -> Vector3: return Vector3(half, T * 0.5, wd) if f < 2 else Vector3(half, wd, T * 0.5)
			if i == (f * 2 + 1) % n:      # snapped: two stumps of splinters
				for s in [-1.0, 1.0]:
					for j in 4:
						var long := h.x * (0.42 + 0.3 * _r(j + f * 3.0, s + i)) * (1.0 if s > 0.0 else 0.72)
						put.call(hv.call(long * 0.5, wide * 0.25 - 0.0005), mid + Vector3(s * (h.x - 0.004 - long * 0.5), 0, 0) + across * wide * (j * 0.5 - 0.75))
				continue
			put.call(hv.call(h.x - 0.004 - 0.014 * k, wide), mid)
	for s in [-1.0, 1.0]:      # the closed ends
		for i in 4:
			var v := (h.y - T) / 4.0
			put.call(Vector3(T * 0.5, v * 0.95, h.z - T), Vector3(s * (h.x - T * 1.2), -h.y + T + v * (2 * i + 1), 0))
	return st.commit()

static func _r(a: float, b := 0.0) -> float: return fposmod(sin(a * 127.1 + b * 311.7) * 43758.5453, 1.0)
