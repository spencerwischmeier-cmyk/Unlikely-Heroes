extends RefCounted
## cam220 (H27, `--no-cam220` = off; PC / web like cam187, the phone build is not touched): the fight camera in the later fights
## (Market Terrace, Roof Gardens, the mast gallery and dish deck, Relay Pylon, Crane Yard gate, Container Row, the Crane Bot arena).
## cam187 / cam188 fixed the docks and the plaza; its sweep and live probe, run in these areas (cam220_probe.gd, `--cam220-sweep`,
## `--cam220-low`), showed:
##  - the relay dish filling the whole picture at the mast (25 of 160 live samples blocked, 3 with the lens inside it), the arena's
##    scrap-bale cover (MultiMesh instances plus their flat collision tops), the Row's forklift and hauled crates (life70, no body,
##    the lens drove into them), yard-gate crate / barrel stacks and boards, thin lamp posts and poles in the terrace and the yard;
##    none of them were cam187 units (it only knew awnings, the plaza posts and cam146's bodies).
##  - the lens sitting 0.1-0.7 m above the floor while the view pitched up at hornets in the yard fights (12 of 118 samples at the
##    gate, 37 of 401 in the Row): those fights widen the boom to 5-6.7 m, and cam187's pivot lift stops at 1 m.
## So:
##  - UNITS   cam187's director gets these as extra units (built once, cached; the same instant layer hides through lens_hide, the
##            same COVER / inside / canopy rules and the same 10-unit budget): every drawn prop of 0.6-8 m (poles of any height) inside the later areas'
##            rects (grown 6 m) that is not a character, not batched and not already a cam187 / cam146 unit (one unit per prop
##            parent, thin ones such as posts use cam188's 3-ray rule), and the small MultiMesh instances there (the bales: an
##            instance is hidden by zeroing its transform, as cam188 does the plaza posts). At most MAX_UNITS.
##  - LIFT    camera_rig's cam187 pivot lift may rise to LIFT_MAX (was 1 m) (same follow rate), and while the view is
##            pitched up the boom is held short enough that the lens stays LENS_MIN above Vesk's feet. Below ~0.2 rad of pitch,
##            and at the normal 4.3 m boom, nothing changes (that is where the old numbers already kept the lens up).
## Cost: the unit list is built once (a single find_children over the level 3 s in); every 2 s the ones within 40 m of Vesk are
## handed to cam187, whose per-frame tests only look at units near the lens (perf193). The lift is two lines of arithmetic.
const S498 := preload("res://scripts/level/spike498/spike498.gd")

const Device := preload("res://scripts/device.gd")
const AREAS := ["terrace", "gardens", "gallery", "dish_deck", "mast_pylon", "yard_gate", "yard_row", "arena"]
const MAX_UNITS := 2500
const MIN_D := 0.6
const MAX_D := 8.0
const LIFT_MAX := 1.6
const LIFT_RATE := 5.0      # the same follow rate as before (camera feel); the boom cap below covers the lag
const LENS_MIN := 0.9
const BOOM_MIN := 2.6
const NEAR_R := 40.0

static var ON: bool = not OS.get_cmdline_user_args().has("--no-cam220") and not OS.get_cmdline_user_args().has("--no-cam187") and not Device.phone()
static var _units: Array = []
static var _built := false
static var _done := false   # hitch241: the build is spread over frames; no units until it is finished
const H241 := preload("res://scripts/level/hitch241/hitch241.gd")
static var _t0 := -1.0
const S397 := preload("res://scripts/level/save397/save397.gd")
static var _level_id := 0
static var stats := {props = 0, mm = 0, thin = 0}

## extra units for cam187's director (cam187._refresh, every 2 s); empty until the level has settled
static func units(L: Node) -> Array:
	if not ON or L == null: return []
	if S397.ON and L.get_instance_id() != _level_id: _level_id = L.get_instance_id(); _built = false; _done = false; _units.clear(); _t0 = -1.0; stats = {props = 0, mm = 0, thin = 0}   # save397: a new level (Quit to Title) builds its own list
	if _built: return _near() if _done else []
	var now := Time.get_ticks_msec() / 1000.0
	if _t0 < 0.0: _t0 = now
	if now - _t0 < 3.0: return []
	_built = true
	_build(L)
	if not _done: return []
	return _near()

## only the units within NEAR_R of Vesk go to cam187 (its list is rebuilt every 2 s, so a sprint never outruns it); the built
## list stays cached. Movers (the forklift) roam a few metres from where they were found.
static var _out: Array = []
static func _near() -> Array:
	_out.clear()
	var pl: Node3D = Game.player
	if pl == null: return _out
	var p := pl.global_position
	for u in _units:
		var c: Vector3 = u.c
		if absf(c.x - p.x) < NEAR_R and absf(c.z - p.z) < NEAR_R and absf(c.y - p.y) < NEAR_R and _live(u): _out.append(u)
	return _out

## every piece still in the scene (some props are taken out and put back, freed ones are skipped)
static func _live(u: Dictionary) -> bool:
	for m in u.ms:
		if not is_instance_valid(m) or not (m as Node).is_inside_tree(): return false
	for e in u.get("mm", []):
		if not is_instance_valid(e.n) or not (e.n as Node).is_inside_tree(): return false
	return true

static func _rects(L: Node) -> Array:
	var out: Array = []
	var isl = L.get("islands")
	if isl is Dictionary:
		for k in AREAS:
			if (isl as Dictionary).has(k) and isl[k] is Rect2: out.append((isl[k] as Rect2).grow(6.0))
	return out

static func _in(rects: Array, p: Vector3) -> bool:
	for r in rects: if (r as Rect2).has_point(Vector2(p.x, p.z)): return true
	return false

static func _skip(L: Node, n: Node) -> bool:
	var p: Node = n
	for i in 10:
		if p == null or p == L: return false
		if p is Skeleton3D or p is CharacterBody3D or p is Label3D: return true
		for g in [&"targets", &"bots", &"boss", &"npc", &"crowd", &"player", &"pickups"]: if p.is_in_group(g): return true
		var lw := String(p.name).to_lower()
		if lw.begins_with("staticbatches") or lw.begins_with("worldbeyond") or lw.begins_with("skyworld") or lw.contains("vesk") or lw.contains("dodger"): return true
		p = p.get_parent()
	return false

static func _build(L: Node) -> void:
	var rects := _rects(L)
	if rects.is_empty(): _done = true; return
	# small MultiMesh instances (the arena's scrap bales): one unit each
	var mms: Array = []
	if S498.ON:      # spike498: the searches a slice a frame
		var w := S498.Walk.new(L, "MultiMeshInstance3D")
		while not w.step():
			await H241.wait()
			if S397.gone(L, _level_id): return
		mms = w.out
	else: mms = L.find_children("*", "MultiMeshInstance3D", true, false)
	for n in mms:
		if H241.busy():
			await H241.wait()
			if S397.ON and S397.gone(L, _level_id): return   # save397: the level was freed (Quit to Title) while this waited
		if not is_instance_valid(n): continue
		var mmi := n as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm == null or mm.mesh == null or mm.instance_count > 64 or mmi.layers == 0 or _skip(L, mmi): continue
		var ma: AABB = mm.mesh.get_aabb()
		for i in mm.instance_count:
			if _units.size() >= MAX_UNITS: break
			var xf: Transform3D = mm.get_instance_transform(i)
			var g: Transform3D = mmi.global_transform * xf
			var bx: AABB = g * ma
			var big := maxf(bx.size.x, maxf(bx.size.y, bx.size.z))
			if big < 1.0 or bx.size.y < 0.5 or big > MAX_D or not _in(rects, bx.get_center()): continue     # (no grass tufts, flowers, decals)
			_units.append({ ms = [], mm = [{ n = mmi, i = i, xf = xf, g = g }], lb = [], box = bx, c = bx.get_center(), name = "c220mm:" + String(mmi.name), key = hash("%d:%d" % [mmi.get_instance_id(), i]) })
			stats.mm += 1
	preload("res://scripts/level/cam293/cam293.gd").stack_mm(_units, MAX_D * 0.5)     # cam293: touching bales of one multimesh are one unit (a stack)
	var groups := {}
	var mis: Array = []
	if S498.ON:
		var w := S498.Walk.new(L, "MeshInstance3D")
		while not w.step():
			await H241.wait()
			if S397.gone(L, _level_id): return
		mis = w.out
	else: mis = L.find_children("*", "MeshInstance3D", true, false)
	for n in mis:
		if _units.size() + groups.size() >= MAX_UNITS: break
		if H241.busy():
			await H241.wait()
			if S397.ON and S397.gone(L, _level_id): return   # save397: the level was freed (Quit to Title) while this waited
		if not is_instance_valid(n): continue
		var m := n as MeshInstance3D
		if m.mesh == null or m.skin != null or m.layers == 0 or m.has_meta(&"cam187"): continue     # (hidden ones too: event props show later)
		var bx: AABB = m.global_transform * m.get_aabb()
		var big := maxf(bx.size.x, maxf(bx.size.y, bx.size.z))
		var pole := maxf(bx.size.x, bx.size.z) <= 0.5 and bx.size.y <= 40.0          # a lamp post or a tall pole: thin, any height
		if big < MIN_D or (big > MAX_D and not pole) or not _in(rects, Vector3(bx.get_center().x, 0, bx.get_center().z)): continue
		if _skip(L, m): continue
		var par := m.get_parent()
		var key: int = par.get_instance_id() if (par != L and par.get_child_count() <= 40 and not String(par.name).begins_with("Spread_")) else m.get_instance_id()
		if not groups.has(key): groups[key] = { ms = [], box = bx, name = "c220:" + String(par.name if key == par.get_instance_id() else m.name) }
		groups[key].ms.append(m)
		groups[key].box = (groups[key].box as AABB).merge(bx)
	for k in groups:
		var u: Dictionary = groups[k]
		var b: AABB = u.box
		if maxf(b.size.x, b.size.z) > MAX_D * 1.3: continue            # a group that spans a building is no prop
		if maxf(b.size.x, b.size.z) <= 0.5 and b.size.y >= 2.0: u.thin = true; stats.thin += 1
		u.c = b.get_center()
		_units.append(u)
		stats.props += 1
	_done = true
	if OS.get_cmdline_user_args().has("--cam187-log"):
		print("[cam220] %d extra units (%d props, %d thin, %d multimesh instances)" % [_units.size(), stats.props, stats.thin, stats.mm])

## camera_rig: where the cam187 pivot lift heads for this pitch and boom, and how fast
static func lift_to(pitch: float, boom: float) -> float:
	return clampf(sin(maxf(pitch, 0.0)) * boom - 0.62, 0.0, LIFT_MAX)

## camera_rig: the boom while the view is pitched up, short enough that the lens stays LENS_MIN over his feet
static func boom_cap(pitch: float, boom: float, lift: float) -> float:
	var s := sin(maxf(pitch, 0.0))
	if s < 0.2: return boom
	return maxf(minf(boom, (1.55 + lift - preload("res://scripts/level/cam444/cam444.gd").lens_min(LENS_MIN)) / s), minf(boom, BOOM_MIN))   # cam444: lower in a pitched-up fight
