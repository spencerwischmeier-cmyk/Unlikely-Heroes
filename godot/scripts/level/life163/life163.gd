extends Node
const F1167 := preload("res://scripts/level/f1167/f1167.gd")      # f1167: a piece that is gone counts as null
## life163 (2026-12-09, priority 2 "the world comes to life", PC tier): the still spots on the main route. Only EXISTING things move,
## all of it small, slow and visual (no collider is ever moved, nothing is added, no lights, no instance uniforms):
##   gantry trolleys        the cargo gantries (Halt, routes, Crane Yard) have a trolley with a hook hanging under the top beam: it now
##                          trundles along the beam, easing in and out and pausing at each end
##   hanging containers     the container hung off Pier B swings a little on its cables, more in a gust (the pickup on its roof is fine)
##   generators             every generator hums: a fine shiver and a slow breathing of the casing
##   antennas               the masts lean and spring back in the shared wind (Snd148.g, same gusts that lift the awnings)
##   bounce pads            the glowing disc breathes up and down and the pad's own light pulses (it still squashes when stepped on)
##   porch chairs           the chairs on Vesk's porch rock a degree or two on their own, slowly
##   gulls                  a gull sits in each gull nest: breathes, looks about, preens, stretches its wings; it flaps off when Vesk comes
##                          within ~4 m and settles back some 20-35 s later (cached shared meshes, 4 small parts each)
## Entries more than ~60 m from Vesk sleep (checked 4x a second). Phones are left exactly as they were.
## `--no-life163` leaves it out, `--life163-log` prints counts, `--life163-audit=<prefix>` / `--life163-inv=x,z,r` are dev tools (life163_shots.gd).
const Device := preload("res://scripts/device.gd")
const Snd148 := preload("res://scripts/level/snd148/snd148.gd")
const WAKE := 60.0
const FOLD := 1.25      # wing angle when folded against the body
var L
var still_only := false   # dev: build the same entries for stills but never move them (the --no-life163 'before' shots)
var items: Array = []    # { n, kind, base: Transform3D, ph, a, s, extra }
var awake: Array = []
var t := 0.0
var _scan := 0.0
var spots: Array = []    # [name, target, camera] for the stills
var gull_spot: Array = []
var gulls: Array = []    # { n, head, wl, wr, nest: Vector3, st, tt, vel, ph, yaw }
static var _mesh := {}
static var _mat := {}

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-life163") and not Device.phone()

func _ready() -> void:
	_late.call_deferred()     # after the build (and the Spread pass that moves whole areas) has finished

func _late() -> void:
	_collect()
	_spots()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--life163-shots="):
			var sh: Node = load("res://scripts/level/life163/life163_stills.gd").new(); sh.name = "Life163Stills"
			sh.D = self; sh.prefix = a.substr(16); L.add_child(sh)
	if OS.get_cmdline_user_args().has("--life163-log"):
		var c := {}
		for it in items: c[it.kind] = c.get(it.kind, 0) + 1
		print("[life163] ", c, " gulls ", gulls.size())

func _spots() -> void:
	var seen := {}
	for it in items:
		if seen.has(it.kind): continue
		seen[it.kind] = true
		var p: Vector3 = (it.n as Node3D).global_position
		var off := Vector3(5.5, 2.0, 6.5)
		match it.kind:
			"trolley": p += Vector3(0, -1.0, 0); off = Vector3(5.0, -2.0, 8.0)
			"swing": off = Vector3(9, 2, 11)
			"lean": p += Vector3(0, 3.5, 0); off = Vector3(4, -1.5, 6)
			"hum": p += Vector3(0, 0.8, 0); off = Vector3(2.5, 1.0, 3.5)
			"rock": p += Vector3(0, 0.5, 0); off = Vector3(2.0, 1.0, 3.0)
			"pad": off = Vector3(2.5, 1.5, 3.5)
		spots.append([it.kind, p, p + off])
	if not gulls.is_empty() or not gull_spot.is_empty():
		var q: Vector3 = (gulls[0].nest if not gulls.is_empty() else gull_spot[0]) + Vector3(0, 0.2, 0)
		spots.append(["gull", q, q + Vector3(1.4, 0.7, 1.8)])

func _add(n: Node, kind: String, a: float, s: float, extra = null) -> void:
	if n == null or not (n is Node3D): return
	items.append({ n = n, kind = kind, base = (n as Node3D).transform, ph = randf() * TAU, a = a, s = s, extra = extra, w = 0.0 })

func _roots(prefix: String) -> Array:
	var out := []
	for n in L.find_children(prefix + "*", "Node3D", true, false):
		var p: Node = n.get_parent()
		if p != null and String(p.name).begins_with(prefix): continue
		if n.get_child_count() == 0: continue
		out.append(n)
	return out

func _collect() -> void:
	for r in _roots("gantry"):
		var tr: Node3D = r.find_child("trolley", true, false) as Node3D
		if tr: _add(tr, "trolley", randf_range(1.6, 2.3), randf_range(0.7, 1.0))
	for r in _roots("hanging_container"):
		_add(r.get_child(0), "swing", 0.011, randf_range(0.55, 0.75), Vector3(0, 3.5, 0))
	for r in _roots("generator"):
		_add(r.get_child(0), "hum", 0.004, randf_range(0.5, 0.7))
	for r in _roots("antenna"):
		_add(r.get_child(0), "lean", 0.012, randf_range(0.8, 1.2))
	for r in _roots("porch_chair"):
		_add(r.get_child(0), "rock", 0.03, randf_range(0.5, 0.7))
	for r in _roots("gull_nest"):
		var near_pickup := false
		for pk in L.pickup_spots:
			if Vector2(pk.pos.x - r.global_position.x, pk.pos.z - r.global_position.z).length() < 2.5 and absf(pk.pos.y - r.global_position.y) < 3.0: near_pickup = true
		if near_pickup: continue      # a collectible hangs over this nest: keep it clear
		if still_only:
			if gull_spot.is_empty(): gull_spot = [r.global_position + Vector3(0, 0.3, 0)]
		else: _gull(r.global_position + Vector3(0, 0.3, 0), r.global_rotation.y)
	for b in L.bouncers:
		var nd: Node3D = b.node
		if nd.get_child_count() >= 3:
			_add(nd.get_child(1), "pad", 0.03, randf_range(1.6, 2.2), nd.get_child(2))

static func _m(k: String, mk: Callable) -> Resource:
	if not _mesh.has(k): _mesh[k] = mk.call()
	return _mesh[k]

static func _gm(c: Color) -> StandardMaterial3D:
	var k := c.to_html()
	if not _mat.has(k):
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.85
		_mat[k] = m
	return _mat[k]

func _part(par: Node3D, mesh: Mesh, c: Color, sc: Vector3, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = _gm(c); mi.scale = sc; mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	par.add_child(mi); return mi

func _gull(pos: Vector3, yaw: float) -> void:
	var sph: Mesh = _m("sph", func(): var s := SphereMesh.new(); s.radius = 0.5; s.height = 1.0; s.radial_segments = 8; s.rings = 4; return s)
	var bx: Mesh = _m("box", func(): var b := BoxMesh.new(); b.size = Vector3.ONE; return b)
	var white := Color(0.93, 0.93, 0.9); var grey := Color(0.55, 0.6, 0.66); var orange := Color(0.95, 0.6, 0.2)
	var n := Node3D.new(); n.position = pos; n.rotation.y = yaw + randf_range(-0.8, 0.8)
	L.add_child(n)
	_part(n, sph, white, Vector3(0.26, 0.24, 0.42), Vector3(0, 0.14, 0))
	_part(n, bx, grey, Vector3(0.1, 0.03, 0.2), Vector3(0, 0.2, 0.26))
	var head := Node3D.new(); head.position = Vector3(0, 0.3, -0.2); n.add_child(head)
	_part(head, sph, white, Vector3(0.15, 0.14, 0.15), Vector3.ZERO)
	_part(head, bx, orange, Vector3(0.03, 0.03, 0.11), Vector3(0, -0.01, -0.12))
	var wings := []
	for sd in [-1, 1]:
		var piv := Node3D.new(); piv.position = Vector3(0.12 * sd, 0.2, 0); n.add_child(piv)
		_part(piv, bx, grey, Vector3(0.4, 0.02, 0.24), Vector3(0.2 * sd, 0, 0))
		piv.rotation.z = FOLD * (1.0 if sd < 0 else -1.0)
		wings.append(piv)
	gulls.append({ n = n, head = head, wl = wings[0], wr = wings[1], nest = pos, st = 0, tt = randf_range(2.0, 8.0), vel = Vector3.ZERO,
		ph = randf() * TAU, yaw = n.rotation.y, act = 0, at = 0.0 })

func _gull_step(g: Dictionary, dt: float, pp: Vector3) -> void:
	var n: Node3D = g.n
	var head: Node3D = g.head
	match g.st:
		0:
			g.tt -= dt
			var br := 1.0 + 0.025 * sin(t * 2.4 + g.ph)
			n.scale = Vector3(1, br, 1)
			if g.tt <= 0.0:
				g.act = randi() % 3; g.at = 0.0; g.tt = randf_range(3.0, 9.0)
			g.at += dt
			var a := 0.0
			match g.act:
				0:   # look about
					head.rotation.y = lerpf(head.rotation.y, 0.7 * sin(g.at * 1.3), 1.0 - exp(-6.0 * dt))
					head.rotation.x = lerpf(head.rotation.x, 0.0, 1.0 - exp(-6.0 * dt))
				1:   # preen: head dips and darts under the wing
					head.rotation.x = lerpf(head.rotation.x, 0.5 + 0.35 * sin(g.at * 9.0), 1.0 - exp(-10.0 * dt))
					head.rotation.y = lerpf(head.rotation.y, 0.6, 1.0 - exp(-6.0 * dt))
				2:   # stretch both wings, twice
					a = maxf(0.0, sin(g.at * 3.0)) if g.at < 2.1 else 0.0
					head.rotation.y = lerpf(head.rotation.y, 0.0, 1.0 - exp(-6.0 * dt))
			(g.wl as Node3D).rotation.z = FOLD * (1.0 - a); (g.wr as Node3D).rotation.z = -FOLD * (1.0 - a)
			if not g.has("b377") and Vector2(pp.x - g.nest.x, pp.z - g.nest.z).length() < 4.0 and absf(pp.y - g.nest.y) < 5.0:   # birds377 flies it
				g.st = 1; g.tt = 0.0; n.scale = Vector3.ONE
				var away: Vector3 = g.nest - pp; away.y = 0
				if away.length() < 0.1: away = Vector3.RIGHT
				away = away.normalized().rotated(Vector3.UP, randf_range(-0.5, 0.5))
				g.vel = away * randf_range(4.5, 6.0) + Vector3(0, randf_range(3.5, 5.0), 0)
				n.rotation.y = atan2(-g.vel.x, -g.vel.z)
				head.rotation = Vector3.ZERO
		1:
			g.tt += dt
			n.position += g.vel * dt
			g.vel.y = maxf(g.vel.y - 2.0 * dt, 1.0)
			var w := 0.7 * sin(t * 20.0 + g.ph)
			(g.wl as Node3D).rotation.z = w; (g.wr as Node3D).rotation.z = -w
			if g.tt > 3.2: g.st = 2; g.tt = randf_range(20.0, 35.0); n.visible = false
		2:
			g.tt -= dt
			if g.tt <= 0.0 and Vector2(pp.x - g.nest.x, pp.z - g.nest.z).length() > 12.0:
				g.st = 3; g.tt = 0.0
				n.position = g.nest + Vector3(randf_range(-5, 5), 7.0, randf_range(-5, 5)); n.visible = true
				n.rotation.y = atan2(-(g.nest.x - n.position.x), -(g.nest.z - n.position.z))
		3:
			n.position = n.position.lerp(g.nest, 1.0 - exp(-1.8 * dt))
			var w2 := 0.6 * sin(t * 18.0 + g.ph)
			(g.wl as Node3D).rotation.z = w2; (g.wr as Node3D).rotation.z = -w2
			if n.position.distance_to(g.nest) < 0.12:
				n.position = g.nest; g.st = 0; n.rotation.y = g.yaw; g.tt = 3.0
				(g.wl as Node3D).rotation.z = FOLD; (g.wr as Node3D).rotation.z = -FOLD

func _refresh() -> void:
	awake.clear()
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null: return
	var pp: Vector3 = game.player.global_position
	for it in items:
		var n: Node3D = F1167.here(it.n)
		if not is_instance_valid(n): continue
		if n.global_position.distance_squared_to(pp) < WAKE * WAKE: awake.append(it)

func _process(dt: float) -> void:
	if items.is_empty() or still_only: return
	t += dt
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.25
		_refresh()
	var gust := Snd148.g
	var game := get_tree().root.get_node_or_null("Game")
	if game != null and game.get("player") != null:
		var pp: Vector3 = game.player.global_position
		for g in gulls:
			var gn: Node3D = g.n
			if g.st == 0 and gn.global_position.distance_squared_to(pp) > WAKE * WAKE: continue
			_gull_step(g, dt, pp)
	for it in awake:
		var n: Node3D = it.n
		var b: Transform3D = it.base
		var w: float = t * float(it.s) + float(it.ph)
		match it.kind:
			"trolley":
				# ease along the beam: a triangle wave smoothed, holding a moment at each end
				var u := clampf(asin(clampf(sin(w * 0.6) * 1.35, -1.0, 1.0)) / (PI * 0.5), -1.0, 1.0)
				var tr := b
				tr.origin.x = b.origin.x + float(it.a) * u
				n.transform = tr
			"swing":
				var piv: Vector3 = it.extra
				var k: float = 1.0 + gust * 1.6
				var rot := Basis(Vector3.BACK, float(it.a) * k * sin(w)) * Basis(Vector3.RIGHT, float(it.a) * 0.6 * k * sin(w * 0.77 + 1.3))
				n.transform = Transform3D(Basis(), piv) * Transform3D(rot, Vector3.ZERO) * Transform3D(Basis(), -piv) * b
			"hum":
				var j := sin(t * 83.0 + float(it.ph)) * float(it.a)
				var tr := b
				tr.origin += Vector3(j, absf(sin(t * 41.0)) * 0.0015, -j * 0.6)
				tr.basis = b.basis * Basis.from_scale(Vector3.ONE * (1.0 + 0.004 * sin(w * 2.0)))
				n.transform = tr
			"lean":
				var k2: float = 0.35 + gust * 1.6
				var tr := b
				tr.basis = b.basis * Basis(Vector3.BACK, float(it.a) * k2 * sin(w)) * Basis(Vector3.RIGHT, float(it.a) * 0.7 * k2 * sin(w * 1.31 + 0.8))
				n.transform = tr
			"rock":
				var tr := b
				tr.basis = b.basis * Basis(Vector3.RIGHT, float(it.a) * sin(w))
				n.transform = tr
			"pad":
				var tr := b
				tr.origin.y = b.origin.y + float(it.a) * (0.5 + 0.5 * sin(w))
				n.transform = tr
				var l: OmniLight3D = it.extra
				if l: l.light_energy = 2.0 + 0.5 * sin(w + 0.6)
