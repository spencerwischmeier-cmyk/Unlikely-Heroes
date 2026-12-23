extends RefCounted
## l882 (`--no-l882` = off): what rests on a prop that tips when it is hit (i656, i761) leaves it first.
##   birds   five birds live on crates or a suitcase and about 17 perches are on barrels, crates and barriers. Vesk and his own shots flush
##           them, but a bot's stray shot from further off tipped the prop under a bird that stayed in the air. Now that bird takes off in
##           the same frame, its neighbours a moment later (birds377's own flight, nothing new).
##   people  nobody sits or puts anything down on such a prop. Three of use371's lookout spots stood inside one: they are retired.
const B377 := preload("res://scripts/level/birds377/birds377.gd")
const U371 := preload("res://scripts/level/use371/use371.gd")
const O1054 := preload("res://scripts/level/o1054/o1054.gd")
const INSIDE := 0.15            # m from the prop: nearer than this a person stands in it
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l882")

## i656: this thing has just begun to move
static func tipped(e: Dictionary, from: Vector3) -> void:
	if not ON or e.has("line") or B377.inst == null or not is_instance_valid(B377.inst): return
	for b: Dictionary in B377.inst.birds:
		if b.st != B377.REST and b.st != B377.WAIT: continue
		if (b.pos as Vector3).distance_squared_to(e.at) > (float(e.rad) + 0.5) * (float(e.rad) + 0.5) or not is_instance_valid(b.n): continue
		if _off(e, b.pos) > 0.2: continue
		B377.inst._takeoff(b, from)
		B377.inst._group(b, from)

## l828, once i656's list and the crowd's grid are ready
static func spots(things: Array) -> int:
	if not ON or not U371.ON or U371.inst == null: return 0
	var was: Array = _old(things) if O1054.CHECK else []
	var t0 := Time.get_ticks_usec()
	var n := 0
	var by: Dictionary = O1054.table(things) if O1054.ON else {}
	for s: Dictionary in U371.inst.spots:
		if s.kind == "bench": continue
		for e: Dictionary in (O1054.near(by, s.pos) if O1054.ON else things):      # o1054: only the props near this spot
			if e.has("line") or not e.w[1] in ["props", "sacks", "light"] or (e.at as Vector3).distance_squared_to(s.pos) > (float(e.rad) + 0.5) * (float(e.rad) + 0.5): continue
			if absf(float(e.low_y) - float(s.pos.y)) < 0.5 and _off(e, s.pos) < INSIDE: s.rest_until = 1e12; n += 1; break
	if O1054.CHECK:
		var got: Array = U371.inst.spots.filter(func(s): return s.kind != "bench" and float(s.get("rest_until", 0.0)) == 1e12).map(func(s): return s.pos)
		print("[o1054] %d spots, %d things, %d retired in %.1f ms, the old search's all in: %s" % [U371.inst.spots.size(), things.size(), n, (Time.get_ticks_usec() - t0) / 1000.0, was.size() == n and was.all(func(p): return got.has(p))])
	return n

## `--o1054-check`: the spots the search over every prop finds
static func _old(things: Array) -> Array:
	var r := []
	for s: Dictionary in U371.inst.spots:
		if s.kind == "bench": continue
		for e: Dictionary in things:
			if e.has("line") or not e.w[1] in ["props", "sacks", "light"] or (e.at as Vector3).distance_squared_to(s.pos) > (float(e.rad) + 0.5) * (float(e.rad) + 0.5): continue
			if absf(float(e.low_y) - float(s.pos.y)) < 0.5 and _off(e, s.pos) < INSIDE: r.append(s.pos); break
	return r

## metres from a thing's box to p, looking down
static func _off(e: Dictionary, p: Vector3) -> float:
	var x := (e.inv as Transform3D).affine_inverse().basis.get_scale(); var l: Vector3 = (e.inv as Transform3D) * p; var b: AABB = e.boxes[0]
	return Vector2(maxf(maxf(b.position.x - l.x, l.x - b.end.x), 0.0) * x.x, maxf(maxf(b.position.z - l.z, l.z - b.end.z), 0.0) * x.z).length()
