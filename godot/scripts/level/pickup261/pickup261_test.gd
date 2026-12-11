extends Node
## pickup261 check (`--pickup261-test`, with --no-title --no-cutscenes; compare with `--no-pickup261`). Builds temporary slabs high above the
## level (layer 1, freed after) and throws drops at them with Vesk 30 m away, then judges where each ended up after 5 s:
##   fast   a cell falling at 60 m/s onto a 6 cm slab              -> must lie on the slab
##   inside a cell dropped inside a 1 m crate                      -> must lie on the crate top or beside it, never below its top face
##   edge   a cell thrown off the slab edge at 8 m/s               -> must not fall away: it is set down beside Vesk (and picked up)
##   magnet ten sprockets 6 m from Vesk: the biggest speed change in one physics frame (m/s) and whether all arrive (smooth <= 3.5)
## Prints "[pickup261-test] PASS|FAIL name ..." and a RESULT line, then quits.
var _f := 0
var _slab: StaticBody3D
var _crate: StaticBody3D
var _cells := {}
var _fast: Array = []
var _mag: Array = []
var _prevv := {}
var _maxdv := 0.0
var _base := Vector3.ZERO
var _arrived := 0
var _pl := Vector3.ZERO

var _shots_on := false
func _ready() -> void:
	process_priority = 300
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pickup261-shots="): _shots_on = true; _shots.call_deferred(a.substr(18))

func _box(pos: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = 1
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; cs.shape = sh; b.add_child(cs)
	add_child(b); b.global_position = pos
	return b

func _shots(prefix: String) -> void:
	for i in 120: await get_tree().process_frame
	var pl = Game.player
	pl.global_position = Vector3(6, 0.1, 40); pl.velocity = Vector3.ZERO
	var cam := Camera3D.new(); cam.fov = 60.0
	Game.level.add_child(cam)
	cam.global_position = Vector3(-2.0, 3.2, 33.0)
	cam.look_at(Vector3(-7.0, 0.4, 26.0))
	cam.current = true
	if Game.hud: Game.hud.visible = false
	await _wait(3.0)
	var cb = Game.combat
	for i in 5: cb.drop_cell(Vector3(-9.0 + i * 0.9, 1.0, 27.0))
	for i in 3: cb.drop_ammo(Vector3(-6.0 + i * 0.9, 1.0, 25.0))
	cb.drop_nuts(Vector3(-5.0, 1.0, 28.5), 8)
	var t0 := 0.0
	for e in [[0.7, "a"], [2.4, "b"], [3.6, "c"], [5.0, "d"]]:
		await _wait(float(e[0]) - t0); t0 = float(e[0])
		Game.level.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, e[1]])
		print("[pickup261-test] shot %s" % e[1])
	get_tree().quit()

func _wait(s: float) -> void:
	var e := 0.0
	while e < s:
		await get_tree().process_frame
		e += get_process_delta_time()

func _physics_process(dt: float) -> void:
	var cb = Game.combat
	if cb == null or Game.player == null: return
	if _shots_on: return
	_f += 1
	if _f == 30:
		_pl = Game.player.global_position
		_base = _pl + Vector3(30, 80, 0)
		_slab = _box(_base, Vector3(14, 0.06, 14))
		Game.player.global_position = _base + Vector3(0, 0.3, 0); Game.player.velocity = Vector3.ZERO
		_pl = Game.player.global_position
		_crate = _box(_base + Vector3(0, 0.5, -6), Vector3(1, 1, 1))
		for j in 5: _fast.append(_spawn(cb, _base + Vector3(-0.5 * j, 40, 4.0 + 0.3 * j), Vector3(0, -70 - 15 * j, 0)))
		_box(_base + Vector3(-4, 0.9, -6), Vector3(2, 0.1, 2))   # a low slab, 0.85 m clear under it
		_cells.under = _spawn(cb, _base + Vector3(-4, 0.2, -6), Vector3(0, 0, 0))
		_cells.inside = _spawn(cb, _base + Vector3(0, 0.5, -6), Vector3(0, 0, 0))
		_cells.edge = _spawn(cb, _base + Vector3(-5.9, 0.4, 0), Vector3(-9, 1, 0))
		for i in 10:
			cb.drop_nuts(_pl + Vector3(0.0, 1.0, 0.0) + Vector3(5.0, 0, 0.5 * (i - 5)), 1)
			_mag.append(cb.pickups[cb.pickups.size() - 1])
			_mag[i].vel = Vector3.ZERO
	if _f > 30:
		for p in _mag:
			if not is_instance_valid(p.node): continue
			var v: Vector3 = p.vel
			var k := _mag.find(p)
			if _prevv.has(k) and float(p.t) > 0.5: _maxdv = maxf(_maxdv, (v - (_prevv[k] as Vector3)).length())
			_prevv[k] = v
	if _f == 30 + 60 * 9: _judge(cb)

func _spawn(cb: Node, at: Vector3, v: Vector3) -> Dictionary:
	cb.drop_cell(at)
	var p: Dictionary = cb.pickups[cb.pickups.size() - 1]
	p.vel = v
	return p

func _judge(cb: Node) -> void:
	var fails := 0
	var through := 0
	for f in _fast:
		var fy: float = (f.node as Node3D).global_position.y - _base.y if is_instance_valid(f.node) else -999.0
		if fy < -0.05: through += 1
	fails += _say("fast", through == 0, float(through))
	var i: Dictionary = _cells.inside
	var top := _base.y + 1.0
	var iy: float = (i.node as Node3D).global_position.y if is_instance_valid(i.node) else -999.0
	var ix: float = (i.node as Node3D).global_position.x - _base.x if is_instance_valid(i.node) else 0.0
	fails += _say("inside", is_instance_valid(i.node) and (iy > top - 0.02 or absf(ix) > 0.6 and iy > _base.y - 0.05), iy - _base.y)
	var u: Dictionary = _cells.under
	var uy: float = (u.node as Node3D).global_position.y - _base.y if is_instance_valid(u.node) else -999.0
	fails += _say("under", uy > -0.05 and uy < 0.5, uy)   # stays under the slab (slab underside at 0.85)
	var e: Dictionary = _cells.edge
	var alive: bool = is_instance_valid(e.node) and cb.pickups.has(e)
	var ey: float = (e.node as Node3D).global_position.y if alive else -999.0
	var got: bool = not is_instance_valid(e.node) or not cb.pickups.has(e)   # picked up beside Vesk
	fails += _say("edge", got or alive and (e.node as Node3D).global_position.distance_to(Game.player.global_position) < 6.0, ey - _base.y)
	var left := 0
	for p in _mag: if is_instance_valid(p.node) and cb.pickups.has(p): left += 1
	fails += _say("magnet", left == 0 and _maxdv <= 3.5, _maxdv)
	print("[pickup261-test] RESULT ", "PASS" if fails == 0 else "FAIL %d" % fails, " maxdv %.2f left %d" % [_maxdv, left])
	get_tree().quit(0 if fails == 0 else 1)

func _say(nm: String, ok: bool, v: float) -> int:
	print("[pickup261-test] %s %s (%.2f)" % ["PASS" if ok else "FAIL", nm, v])
	return 0 if ok else 1
