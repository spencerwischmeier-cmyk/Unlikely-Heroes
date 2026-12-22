extends SceneTree
## flash503 check (headless, seconds): a hit puts the paint in the glow, it goes away again, and the roller's fuse, a
## killing blow and reduced flashing keep their own glows.
##   godot --headless --path godot -s res://scripts/level/flash503/flash503_check.gd
const F := preload("res://scripts/level/flash503/flash503.gd")
class Dummy extends CharacterBody3D:
	var since_dash := 9.0
	var hull := 5
	var src := ""
	func claim_aim(_b, _t) -> bool: return true
	func enemy_shot(_a, _b) -> void: pass
	func hurt_player(_a, _b) -> void: pass
	func float_text(_a, _b, _c, _d) -> void: pass
var bad := 0
var pl: Dummy

func _initialize() -> void: _run.call_deferred()

func _ok(what: String, ok: bool) -> void:
	if not ok: bad += 1
	print("[flash503] ", "PASS " if ok else "FAIL ", what)

func _bot(s: String, plated := false) -> Node3D:
	var b: Node3D = load("res://scripts/%s.gd" % s).new()
	if plated: b.plated = true
	if "combat" in b: b.combat = pl
	if "player" in b: b.player = pl
	current_scene.add_child(b); b.global_position = Vector3(0, 0.1, 0)
	return b

func _lit(b: Node) -> int:
	return b.flash_mats.filter(func(m): return m.emission_texture != null).size()

func _run() -> void:
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var fl := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; fl.add_child(cs); fl.position.y = -0.5; w.add_child(fl)
	pl = Dummy.new(); w.add_child(pl); pl.position = Vector3(0, 0, 30)
	for s in ["enemy_roller", "enemy_hornet", "enemy_crew_roller", "crew_barricade"]:
		var b := _bot(s)
		for i in 5: await physics_frame
		b.hp = 50.0
		b.damage(1.0, b.center(), Vector3(1, 0, 0))
		_ok(s + ": paint in the glow after a hit", _lit(b) > 0)
		for i in 2: await physics_frame
		var top := 0.0
		for m in b.flash_mats: top = maxf(top, m.emission_energy_multiplier)
		_ok(s + ": it flashes (%.2f)" % top, top > 0.5 and top <= F.BOT_PEAK)
		for i in 20: await physics_frame
		_ok(s + ": back to normal after", _lit(b) == 0 and not b.has_meta(&"f503") and b.flash_mats.all(func(m): return m.emission == Color.WHITE and m.emission_energy_multiplier == 0.0))
		if s != "crew_barricade":
			b.combat = null; b.damage(1.0, b.center(), Vector3(1, 0, 0))
			b.hp = 0.5; b.damage(1.0, b.center(), Vector3(1, 0, 0))
			_ok(s + ": a killing blow keeps its own warm glow", _lit(b) == 0 and b.flash_mats[0].emission.r > b.flash_mats[0].emission.b + 0.5)
		if is_instance_valid(b): b.free()
	var r := _bot("enemy_roller")
	for i in 5: await physics_frame
	r.hp = 50.0; r.damage(1.0, r.center(), Vector3(1, 0, 0))
	r.state = "fuse"; r.fuse = 0.5; r.stun = 0.0
	for i in 12: await physics_frame
	_ok("roller fuse stays pure red (state %s)" % r.state, r.state == "fuse" and _lit(r) == 0 and r.flash_mats[0].emission == Color(1, 0.2, 0.1))
	r.free()
	r = _bot("enemy_roller", true)
	for i in 5: await physics_frame
	r._glance(0.5, r.center(), Vector3(1, 0, 0))
	_ok("plates ping: paint in the glow", _lit(r) > 0)
	for i in 20: await physics_frame
	_ok("plates ping: back to normal", _lit(r) == 0 and r.flash_mats[0].emission == Color.WHITE)
	r.free()
	print("[flash503] ", "ALL PASS" if bad == 0 else "%d FAIL" % bad)
	quit(1 if bad else 0)
