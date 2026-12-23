extends RefCounted
## cam495, part 6 (`--no-cam495` = off, `--cam495-no-units` this part only; PC / web): loose props that hide Vesk completely.
## Most "he's behind something" frames of the tight-spot tour were drawn props with no collider, which neither the boom nor
## cam92 / cam146 can know: a parked skycar on the plaza, the market's parasols, crate walls, the junkyard's and the gangway's dressing.
##   covers()  cam187's director hides a unit across a big part of the picture; now also one that blocks both lines from the lens to
##             his head and his chest for DWELL s, however small it is in the picture (a parasol right over him is 2-3 of its 15 rays)
##             (also the small multimeshes, one unit per piece: the sign-in kiosk by the mast hid him altogether)
##   units()   cam220 listed such props around the later fights only; this lists them everywhere else he can walk (one scan,
##             spread over frames, kept in 16 m cells; only the cells round him are handed over). Pieces with lettering are left alone.
const O636 := preload("res://scripts/level/o636/o636.gd")
const C495 := preload("res://scripts/level/cam495/cam495.gd")
const C220 := preload("res://scripts/level/cam220/cam220.gd")
const STALLS := preload("res://scripts/level/cam495/cam495_stalls.gd")
const H241 := preload("res://scripts/level/hitch241/hitch241.gd")
const O953 := preload("res://scripts/level/o953/o953.gd")      # o953: its looks through the level are spread over frames
const DWELL := 0.12
const CELL := 16.0
const MIN_D := 0.8
const MAX_D := 6.5
static var ON: bool = C495.ON and not OS.get_cmdline_user_args().has("--cam495-no-units")
static var _cells := {}
static var _level := 0
static var _t0 := 0
static var _state := 0           # 0 waiting, 1 scanning, 2 done
static var count := 0
static var _since := {}          # unit key -> msec it began to cover him
static var _last := {}           # unit key -> msec it last did

static func covers(c187: Node, u: Dictionary, key: int, bx: AABB, lens: Vector3, held: bool) -> bool:
	if not ON or Game.player == null: return false
	var p: Vector3 = Game.player.global_position
	for y in [1.55, 1.0]:
		var to := p + Vector3(0, y, 0) - lens
		var d := to.length() - 0.35
		if d < 0.3: return false
		to = to.normalized()
		if bx.intersects_segment(lens, lens + to * d) == null or not (O636.ray(c187, u, bx, lens, to, d) if O636.ON else c187._ray_unit(u, lens, to, d)): return false
	if held: return true
	var now := Time.get_ticks_msec()
	if now - int(_last.get(key, -10000)) > 100: _since[key] = now
	_last[key] = now
	if _last.size() > 64: _last.clear(); _since.clear(); return false
	return now - int(_since.get(key, now)) >= int(DWELL * 1000.0)

static func units(L: Node) -> Array:
	var out := around(L).filter(whole)
	out.append_array(stalls())
	return out

## the listed props in the cells round Vesk
static func around(L: Node) -> Array:
	var out: Array = []
	if not ON or L == null or Game.player == null: return out
	if L.get_instance_id() != _level:
		_level = L.get_instance_id(); _state = 0; _cells = {}; count = 0; _t0 = Time.get_ticks_msec()
		_since.clear(); _last.clear(); STALLS.reset()
	if _state == 0 and Time.get_ticks_msec() - _t0 > 4000: _state = 1; _scan(L, _level)
	if _state != 2: return out
	var c := ((Game.player as Node3D).global_position / CELL).floor()
	for x in range(-2, 3): for z in range(-2, 3): out.append_array(_cells.get(Vector2i(int(c.x) + x, int(c.z) + z), []))
	return out

## all its pieces are still there
static func whole(u: Dictionary) -> bool:
	for m in u.ms: if not is_instance_valid(m) or not (m as Node).is_inside_tree(): return false
	for e in u.get("mm", []): if not is_instance_valid(e.n) or not (e.n as Node).is_inside_tree(): return false
	return true

static func stalls() -> Array:
	var out: Array = []
	if not ON or _state != 2 or Game.player == null: return out
	for u in STALLS.units:
		if is_instance_valid(u.mm[0].n) and (u.c as Vector3).distance_to((Game.player as Node3D).global_position) < 40.0: out.append(u)
	return out

static func _scan(L: Node, id: int) -> void:
	var fights: Array = C220._rects(L)       # cam220 has these
	var walk: Array = []
	var isl = L.get("islands")
	if isl is Dictionary:
		for k in isl: if isl[k] is Rect2: walk.append((isl[k] as Rect2).grow(3.0))
	var groups := {}
	var flats: Array = []            # thin sheets: a face laid on a piece (a fallen sign's front), hidden with the piece it lies on
	for n in await O953.list(L, "MeshInstance3D"):
		if H241.busy():
			await H241.wait()
			if not is_instance_valid(L) or _level != id: return       # the level was left while this waited
		if not is_instance_valid(n): continue
		var m := n as MeshInstance3D
		if m.mesh == null or m.skin != null or m.layers == 0 or m.has_meta(&"cam187") or m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var bx: AABB = m.global_transform * m.get_aabb()
		var big := maxf(bx.size.x, maxf(bx.size.y, bx.size.z))
		if big < MIN_D or big > MAX_D: continue
		if bx.size.y < 0.1 and bx.get_center().y > 0.3:
			if C220._in(walk, bx.get_center()) and not C220._in(fights, bx.get_center()) and not C220._skip(L, m) and not _keep(m): flats.append([m, bx])
			continue
		if bx.size.y < 0.25: continue
		var c := bx.get_center()
		if not C220._in(walk, c) or C220._in(fights, c) or C220._skip(L, m) or _keep(m): continue
		var par := m.get_parent()
		var one: bool = par != L and par.get_child_count() <= 12
		var key: int = par.get_instance_id() if one else m.get_instance_id()
		if not groups.has(key): groups[key] = { ms = [], c495 = true, box = bx, name = "c495:" + String(par.name if one else m.name) }
		groups[key].ms.append(m)
		groups[key].box = (groups[key].box as AABB).merge(bx)
	for e in flats:
		if preload("res://scripts/level/first506/first506.gd").ON and H241.busy():      # first506: every sheet against every group was 0.12 s in one frame
			await H241.wait()
			if not is_instance_valid(L) or _level != id: return
		for k in groups:
			if not (groups[k].box as AABB).grow(0.1).encloses(e[1]): continue
			groups[k].ms.append(e[0])
			break
	# pieces drawn as a small multimesh (the mast's sign-in kiosk): one unit per instance, as cam220 has them in the fight areas
	if not is_instance_valid(L) or not L.is_inside_tree() or _level != id: return       # (the level was left during the look before)
	for n in await O953.list(L, "MultiMeshInstance3D"):
		if H241.busy():
			await H241.wait()
			if not is_instance_valid(L) or _level != id: return
		if not is_instance_valid(n): continue
		var mmi := n as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm == null or mm.mesh == null or mm.instance_count > 64 or mmi.layers == 0 or C220._skip(L, mmi) or _keep(mmi, false): continue
		if mm.instance_count > 1 and mm.get_instance_transform(0) == mm.get_instance_transform(1): continue       # (headless can't read them: all at the origin)
		var ma: AABB = mm.mesh.get_aabb()
		for i in mm.instance_count:
			var xf: Transform3D = mm.get_instance_transform(i)
			var g: Transform3D = mmi.global_transform * xf
			var bx: AABB = g * ma
			var big := maxf(bx.size.x, maxf(bx.size.y, bx.size.z))
			if big < MIN_D or big > MAX_D or bx.size.y < 0.5 or not C220._in(walk, bx.get_center()) or C220._in(fights, bx.get_center()): continue
			groups["%d:%d" % [mmi.get_instance_id(), i]] = { ms = [], c495 = true, mm = [{ n = mmi, i = i, xf = xf, g = g }], lb = [], box = bx, c = bx.get_center(), name = "c495mm:" + String(mmi.name), key = hash("%d:%d" % [mmi.get_instance_id(), i]) }
	for k in groups:
		var u: Dictionary = groups[k]
		var b: AABB = u.box
		if maxf(b.size.x, b.size.z) > MAX_D: continue
		if maxf(b.size.x, b.size.z) <= 0.5 and b.size.y >= 2.0: u.thin = true
		var cc := (b.get_center() / CELL).floor()
		var ck := Vector2i(int(cc.x), int(cc.z))
		if not _cells.has(ck): _cells[ck] = []
		(_cells[ck] as Array).append(u)
		count += 1
	if not is_instance_valid(L) or not L.is_inside_tree() or _level != id: return       # (the level was left during the look before)
	await STALLS.scan(L)
	if not is_instance_valid(L) or _level != id: return
	_state = 2
	if O953.TWICE: O953.TWICE = false; O953.twice(L, new(), id)
	if OS.get_cmdline_user_args().has("--cam187-log"): print("[cam495] %d loose props listed in %d cells" % [count, _cells.size()])

## a sign's board (its Label3D lettering would be left hanging in the air), a door
static func _keep(m: Node, letters := true) -> bool:
	if m.is_in_group("sign"): return true
	var p := m.get_parent()
	if p == null: return false
	var nm := (String(m.name) + "/" + String(p.name)).to_lower()
	for w in ["sign", "door", "gate", "vault", "window"]: if nm.contains(w): return true       # (a door gone from its frame is a hole in the wall)
	if not letters: return false           # (a multimesh's parent holds a whole area's dressing: its lettering is not this piece's)
	for c in m.get_children(): if c is Label3D: return true
	if p.get_child_count() <= 40:
		for c in p.get_children(): if c is Label3D: return true
	return false
