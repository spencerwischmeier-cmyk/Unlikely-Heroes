extends RefCounted
## hudrest510: HUD layers with nothing to show rest. The ones hud500 leaves alone (they follow the world or animate) were
## redrawn every frame all the time: Dodger's combo meter drew its whole badge, dials and text at zero opacity, and the threat
## arrows, boss bar, banner, waypoint, level-up card, results card, sprocket flyers, hit chain and Ping layer ran only to find
## that there was nothing to draw. Now such a layer is drawn blank once and then left, and redrawn every frame again from the
## frame it has something to show. The weapon strip is redrawn when what it shows changes.
## The two dearest are in parts now, stacked as before: the objective marker (redrawn whole to bob up and down) and the Ping
## meter (redrawn whole for its glow). Their still parts are kept, moved along where needed; the ring, arrow, glow and distance are redrawn.
## Resting layers are still redrawn every 15th frame, so nothing can stay out of date for longer than that.
## `--no-hudrest510`: the old way. `--hudrest510-log`: redraws per layer every 600 frames.
const O610 := preload("res://scripts/level/o610/o610.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-hudrest510")
static var LOG: bool = OS.get_cmdline_user_args().has("--hudrest510-log")
static var _n := {}
static var _f0 := 0

## instead of c.queue_redraw(): `live` = it has something to show, or `key` (what it shows) for one that stands still
static func tick(c: CanvasItem, live: bool, key: Variant = null) -> void:
	if ON and not live and c.has_meta(&"rest510") and c.get_meta(&"rest510") == key_of(key) and (Engine.get_process_frames() + c.get_index()) % 15 != 0: return
	if not live: c.set_meta(&"rest510", key_of(key))
	elif c.has_meta(&"rest510"): c.remove_meta(&"rest510")
	c.queue_redraw()
	if LOG: _count(c)

static func key_of(k: Variant) -> Variant:      # (a null meta counts as no meta)
	return false if k == null else k

## hud.gd's always-redrawn layers
static func hud(h, fast: Array) -> void:
	for c in fast:
		if c == h.threats: tick(c, _threats(h))
		elif c == h.boss: tick(c, h.boss_a > 0.0 or h.boss_dead_t > 0.0)
		elif c == h.banner: tick(c, h.banner_t > 0.0 and h.banner_title != "")
		elif c == h.waypoint: tick(c, h.wp_a > 0.01)
		elif c == h.lvup: tick(c, h.lv_t > 0.0 and h.lv_id != "")
		elif c == h.results: tick(c, h.res_t > 0.0 and not h.res.is_empty())
		elif c == h.wstrip: tick(c, h.strip_t > 0.0, [h.combat.current, h._pad()] if h.combat != null and "current" in h.combat else null)
		else: c.queue_redraw()      # (the crosshair; subtitles without hud500)

static func _threats(h) -> bool:
	var st = Game.story if "story" in Game else null
	if st != null and is_instance_valid(st) and "alive" in st and not (st.alive as Array).is_empty(): return true
	var tree: SceneTree = h.get_tree()
	return tree.get_node_count_in_group(&"bots") > 0 or not preload("res://scripts/level/boss439/boss439.gd").extra(tree).is_empty()

static func _count(c: CanvasItem) -> void:
	var k := String(c.get_path())
	_n[k] = int(_n.get(k, 0)) + 1
	var f := Engine.get_process_frames()
	if f - _f0 < 600: return
	_f0 = f; print("[hudrest510] redraws in 600 frames: ", _n); _n = {}

## a part of a layer: drawn by `fn(part)`, stacked in the order they are made; `behind`: under the layer's own drawing
static func _part(c: CanvasItem, name: String, fn: Callable, behind := false) -> void:
	var n := Node2D.new(); n.name = name; n.show_behind_parent = behind
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # (placed per drawn frame)
	n.draw.connect(fn.bind(n))
	c.add_child(n)

static func hide_parts(c: CanvasItem) -> void:
	for n in c.get_children(): if n is Node2D: n.visible = false

## the objective marker, from its own draw (marker369: its spot is worked out then, after the camera is posed)
static func pin(h, p: Vector2, a: float) -> void:
	var w: Control = h.waypoint
	if not w.has_node(^"Beam"):
		_part(w, "Beam", func(n): h._wp_beam(n, Vector2.ZERO, h.wp_a), true)
		_part(w, "Body", func(n): h._wp_body(n, Vector2.ZERO, h.wp_a))
		_part(w, "Arrow", func(n): h._wp_arrow(n, Vector2.ZERO, h.wp_a))
		_part(w, "Chip", func(n): h._wp_chip(n, Vector2.ZERO, h.wp_a))
		_part(w, "Num", func(n): h._wp_num(n, n.get_meta(&"p", Vector2.ZERO), h.wp_a))
	var beam: Node2D = w.get_node(^"Beam"); var body: Node2D = w.get_node(^"Body"); var arrow: Node2D = w.get_node(^"Arrow")
	var chip: Node2D = w.get_node(^"Chip"); var num: Node2D = w.get_node(^"Num")
	for n in [beam, body, arrow, chip]: n.position = p
	for n in [beam, body, arrow, chip, num]: n.visible = true
	num.set_meta(&"p", p)      # (letters sit on whole pixels of the layer: drawn in place, not moved)
	h._wp_ring(w, p, a)
	tick(beam, false, [a, h.wp_edge])
	tick(body, false, [a])
	tick(arrow, h.wp_edge)
	tick(chip, false, [a, h._wp_txt(), h._wp_chip_at(), h.A497.fs(17)])
	tick(num, true)

## the Ping layer: brackets and pins every frame while there are any; its meter in parts
static func ping(d) -> void:
	if not ON: d.ui.queue_redraw(); return
	tick(d.ui, not d.marks.is_empty() or not d.reveals.is_empty())
	pip(d)

static func pip(d) -> void:
	var u: Control = d.ui
	if not u.has_node(^"PipBase"):
		_part(u, "PipBase", func(n): if d.pip_a > 0.01: d._draw_pip(n, 1))
		_part(u, "PipGlow", func(n): if d.pip_a > 0.01: d._draw_pip(n, 2))
		_part(u, "PipTop", func(n): if d.pip_a > 0.01: d._draw_pip(n, 3))
	var base: Node2D = u.get_node(^"PipBase"); var glow: Node2D = u.get_node(^"PipGlow"); var top: Node2D = u.get_node(^"PipTop")
	var full: bool = d.charge >= d.MAX
	for n in [base, glow, top]: n.visible = d.pip_a > 0.01
	if d.pip_a <= 0.01: return
	var shaking: bool = d.deny_t > 0.0
	var at: Rect2 = d.pip_rect()
	tick(base, shaking, [d.pip_a, full, at])
	tick(glow, full)
	var pad: bool = Game.player != null and Game.player.get("using_pad") == true
	tick(top, shaking, [d.pip_a, full, at, d.ready_pop, d.use_pop, snappedf(d.charge, 0.5), O610.key_name(d, pad), pad])
