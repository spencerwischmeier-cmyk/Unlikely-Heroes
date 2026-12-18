extends Node
## wrench455 swing probe (`--wrench455-probe=<tsv>`, `--w455-only=<case prefix,...>`; run with --enemy-test=zone
## --story-from=plaza --et-god --fixed-fps 60). Test tool: nothing here ships in a level.
## whiff486: every sound a swing fires is logged by entry point (Snd.play, Snd.at, AE.play3) as "[w486] case <id> all=...",
## impact and prop-knock sounds with their call stack ("[w486] stack ..."); "[w486] metal prop" lists the metal-sounding
## reactive props near the spot; `--w486-at=x,y,z` swings there instead of where Vesk stands (needs --no-cutscenes now).
## Vesk stands on the zone spot facing +z, every other bot is parked, one frozen target is placed (or none, or a wall), the
## combo step is set and Vesk swings once with his real lunge and lock-on. Per swing:
##   pick      what the lock-on turned him to (target / none / other)
##   dmg_ms    when the damage landed (Game.bot_hit on the target), ms after the press; - = no hit
##   touch_ms  first frame the wrench tip (melee330.tip) is within the target's body radius + 0.2 m: the wrench visibly reaches it
##   near_ms / near_cm   the frame and gap (tip to body surface) of the closest pass
##   gap_cm    tip to body surface on the damage frame (what the hit-stop freezes on screen)
##   lag_ms    dmg_ms - near_ms (negative = damage before the wrench gets there); touch/near count strike frames only
##   fb        feedback in the swing: sounds (melee_hit, impact_*, swing), hit-stop ms, shake, sparks at the wall
##   arc_bad_ms   time the HUD wrench arc said "ready" (melee_cd <= 0) while a press could not swing, and the reverse
const M := preload("res://scripts/level/melee330/melee330.gd")
static var LOG := false
static var I: Node = null
var out := ""
var only: Array = []
var f: FileAccess
var cases: Array = []
var ci := -1
var t := 0.0
var st := 0
var spot := Vector3.INF
var tgt: Node3D = null
var wall: Node3D = null
var sw_t := -1.0
var row := {}
var heard: Array = []
var stop0 := 0.0
var _parked := {}
var shots := ""          # `--w455-shots=<dir>` (xvfb): a frozen still on the damage frame (or the wall knock, or 0.3 s)
var _shot_req := ""
var _shot_done := false

const KINDS := ["roller", "plated", "chief"]
const PLACES := {
	ahead_close = [0.0, 1.5], ahead_mid = [0.0, 2.2], ahead_far = [0.0, 2.9],
	left = [60.0, 2.0], right = [-60.0, 2.0], wall = [0.0, 2.6],
}

func _ready() -> void:
	I = self; LOG = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 1000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wrench455-probe="): out = a.get_slice("=", 1)
		elif a.begins_with("--w455-only="): only = Array(a.get_slice("=", 1).split(","))
		elif a.begins_with("--w455-shots="): shots = a.get_slice("=", 1)
	for c in [1, 2, 3]:
		for k in KINDS:
			for pl in PLACES: cases.append({ id = "%s_%s_c%d" % [k, pl, c], kind = k, place = pl, combo = c })
		cases.append({ id = "whiff_open_c%d" % c, kind = "", place = "open", combo = c })
		cases.append({ id = "whiff_wall_c%d" % c, kind = "", place = "knock", combo = c })
	cases.append({ id = "slam_open", kind = "", place = "slam", combo = 0 })
	cases.append({ id = "slam_roller", kind = "roller", place = "slam", combo = 0 })
	cases.append({ id = "cancel_c1", kind = "roller", place = "cancel", combo = 1 })
	if not only.is_empty():
		cases = cases.filter(func(c): return only.any(func(o): return String(c.id).begins_with(o)))
	f = FileAccess.open(out, FileAccess.WRITE)
	_w("case\tpick\tdmg_ms\ttouch_ms\tnear_ms\tnear_cm\tgap_cm\tlag_ms\tsnd\tstop_ms\tshake\tknock\tarc_ready_blocked_ms\tarc_cool_free_ms\tcd_max")

func _w(s: String) -> void:
	print("[wrench455] ", s)
	f.store_line(s); f.flush()

static func hear(n: String) -> void:
	if I and I.sw_t >= 0.0: I.heard.append(n)
	hear3("play", n)

## whiff486: every sound fired in a swing, by entry point (play = Snd.play, at = Snd.at, ae = AE.play3), with the script
## path that fired each impact_* sound (printed as "[w486] stack ...")
var all_heard: Array = []
static func hear3(src: String, n: String) -> void:
	if I == null or I.sw_t < 0.0: return
	I.all_heard.append("%s:%s@%.0f" % [src, n, (I.t - I.sw_t) * 1000.0])
	if n.begins_with("impact") or n.begins_with("s50_can") or n.begins_with("s50_bucket") or n.begins_with("s50_crate"):
		var st := get_stack()
		var where := PackedStringArray()
		for fr in st.slice(1, 9): where.append("%s:%d %s" % [String(fr.source).get_file(), fr.line, fr.function])
		var pl = Game.player
		print("[w486] stack %s %s t=%.0f vesk=%s hs=%.1f combo=%d <- %s" % [src, n, (I.t - I.sw_t) * 1000.0, pl.global_position.snapped(Vector3.ONE * 0.01) if pl else Vector3.ZERO, Vector2(pl.velocity.x, pl.velocity.z).length() if pl else 0.0, int(pl.combo) if pl else -1, " <- ".join(where)])

## whiff486: the metal-sounding reactive props near the swing spot (props211's finisher reach is 3.2 m all round)
func _metal_props() -> void:
	var rows: Array = []
	var pings: Array = []
	for R in get_tree().root.find_children("React*", "", true, false):
		var nm := String(R.name)
		if not (R.get("items") is Array): continue
		for it in R.items:
			if it.kind == "swing" and String(it.get("fx", "")) in ["ping", "vend"]:
				var hp: Vector3 = it.home
				pings.append([Vector2(hp.x - spot.x, hp.z - spot.z).length(), "%s %s %s" % [nm, it.sub, hp.snapped(Vector3.ONE * 0.1)]])
	pings.sort_custom(func(x, y): return x[0] < y[0])
	for r in pings.slice(0, 8): print("[w486] ping prop %.1f m: %s" % [r[0], r[1]])
	for R in get_tree().root.find_children("React*", "", true, false):
		var nm := String(R.name)
		if not (R.get("items") is Array): continue
		for it in R.items:
			var metal: bool = (it.kind == "swing" and String(it.get("fx", "")) in ["ping", "vend"]) or (it.kind == "knock" and String(it.get("sub", "")) in ["gear", "scrap", "pipe", "bucket", "bucket_o", "can_red", "can_blue", "can_vend"])
			if not metal: continue
			var h: Vector3 = it.home
			rows.append([Vector2(h.x - spot.x, h.z - spot.z).length(), "%s %s %s %s" % [nm, it.kind, it.get("sub", ""), h.snapped(Vector3.ONE * 0.1)]])
	rows.sort_custom(func(x, y): return x[0] < y[0])
	for r in rows.slice(0, 12): print("[w486] metal prop %.1f m: %s" % [r[0], r[1]])

func _park() -> void:
	for b in get_tree().get_nodes_in_group("bots"):
		if b != tgt and is_instance_valid(b) and b.process_mode != Node.PROCESS_MODE_DISABLED:
			b.process_mode = Node.PROCESS_MODE_DISABLED; b.visible = false; b.global_position += Vector3(0, 300, 0)
			if b.is_in_group("targets"): b.remove_from_group("targets")

func _physics_process(dt: float) -> void:
	if get_tree().paused: return
	var p = Game.player
	if p == null or Game.main == null: return
	t += dt
	_park()
	if spot == Vector3.INF:
		if t < 4.0: return
		spot = p.global_position; t = 0.0
		for a in OS.get_cmdline_user_args():   # whiff486: `--w486-at=x,y,z` swings somewhere else (next to a given prop)
			if a.begins_with("--w486-at="):
				var v := a.get_slice("=", 1).split_floats(","); spot = Vector3(v[0], v[1], v[2])
		_metal_props()
		_next(); return
	var c: Dictionary = cases[ci]
	match st:
		0:   # settle
			p.global_position = spot; p.velocity = Vector3.ZERO; p.face_yaw = 0.0
			if Game.cam and Game.cam.get("yaw") != null: Game.cam.yaw = 0.0
			p.melee_cd = 0.0; p.melee_buf = 0.0; p.melee_t = 0.0
			if tgt and is_instance_valid(tgt): tgt.global_position = _tpos(c)
			if t > 0.8:
				if c.place == "slam":
					p.velocity.y = 15.0; st = 5; t = 0.0
				else:
					_press(p, c); st = 1
		5:   # slam: jump, then press near the top
			if p.velocity.y < 1.0: _press(p, c); st = 1
		1:
			_sample(p, c, dt)
			if c.place == "cancel" and t - sw_t > 0.26 and t - sw_t < 0.28: p._swing_cancel()
			if t - sw_t > 2.2: _finish(p, c)

func _press(p, c: Dictionary) -> void:
	p.combo = maxi(0, int(c.combo) - 1); p.combo_window = 1.0 if int(c.combo) > 1 else 0.0
	p.melee_buf = 0.35
	sw_t = t; heard.clear(); all_heard.clear(); stop0 = FX.stop_total
	row = { touch = -1.0, near = INF, near_t = -1.0, dmg = -1.0, gap = INF, shake = 0.0, knock0 = _knocks(), blocked = 0.0, free = 0.0, prev_tip = Vector3.INF, cd_max = 0.0, fr = [], slammed = false }

func _knocks() -> int:
	return int(preload("res://scripts/level/impactfx336/impactfx336.gd").stats.get("wrench", 0))

func _sample(p, c: Dictionary, dt: float) -> void:
	var since := t - sw_t
	row.cd_max = maxf(row.cd_max, float(p.melee_cd_max))
	if _knocks() > int(row.knock0): _want_shot("wall knock %.0f ms" % (since * 1000.0))
	if since > 0.3 and (tgt == null or row.dmg < 0.0): _want_shot("no hit (0.3 s)")
	if p.slam != 0: row.slammed = true
	row.shake = maxf(row.shake, FX.shake_request)
	# HUD arc truth: the arc shows "ready" when melee_cd <= 0; a press really swings when melee_cd <= 0 and not slamming
	if since > 0.05:
		var shows_ready: bool = p.melee_cd <= 0.0
		var can: bool = p.melee_cd <= 0.0 and p.slam == 0 and not Game.input_locked
		if shows_ready and not can: row.blocked += dt
		if not shows_ready and can: row.free += dt
	if tgt == null or not is_instance_valid(tgt) or tgt.dead: return
	var tp: Vector3 = M.tip(p)
	var cc: Vector3 = tgt.center()
	var r: float = M.rad(tgt)
	var gap: float = tp.distance_to(cc) - r
	if row.prev_tip is Vector3 and (row.prev_tip as Vector3).is_finite():
		gap = M._seg_dist(cc, row.prev_tip, tp) - r
	var spd := 0.0
	if since > 0.04 and row.prev_tip is Vector3 and (row.prev_tip as Vector3).is_finite(): spd = tp.distance_to(row.prev_tip) / dt   # (the clip start snaps the hand)
	row.prev_tip = tp
	if since < 0.5: row.fr.append([since, gap, spd])

## the strike: frames where the tip moves at >= 60% of its peak speed in the swing (the wind-up and the recovery drift
## past things slowly); touch = the first strike frame within body radius + 0.2 m, near = the closest strike frame
func _strike() -> void:
	var pk := 0.0
	for e in row.fr: pk = maxf(pk, float(e[2]))
	for e in row.fr:
		if float(e[2]) < pk * 0.6: continue
		if float(e[1]) < row.near: row.near = float(e[1]); row.near_t = float(e[0])
		if row.touch < 0.0 and float(e[1]) <= 0.2: row.touch = float(e[0])

func on_hit(b: Node) -> void:
	if b == tgt and row.get("dmg", 0.0) < 0.0 and sw_t >= 0.0:
		var p = Game.player
		row.dmg = t - sw_t
		var cc: Vector3 = tgt.center()
		row.gap = M.tip(p).distance_to(cc) - M.rad(tgt)
		_want_shot("hit %.0f ms, wrench %.0f cm from the bot" % [row.dmg * 1000.0, row.gap * 100.0])

func _want_shot(cap: String) -> void:
	if shots == "" or _shot_done or _shot_req != "": return
	_shot_req = cap
	get_tree().paused = true
	_shoot.call_deferred()

func _shoot() -> void:
	var p = Game.player
	var c: Dictionary = cases[ci]
	var cam := Camera3D.new(); cam.fov = 50.0; Game.main.add_child(cam)
	var xf := Transform3D.IDENTITY
	xf.origin = spot + Vector3(-5.0, 1.9, 1.2)
	xf = xf.looking_at(spot + Vector3(0, 1.0, 1.2), Vector3.UP)
	var ball := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.08; sm.height = 0.16; ball.mesh = sm
	var mt := StandardMaterial3D.new(); mt.albedo_color = Color(1, 0, 0); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.no_depth_test = true
	ball.material_override = mt; Game.main.add_child(ball); ball.global_position = M.tip(p)
	var cl := CanvasLayer.new(); cl.layer = 60; add_child(cl)
	var lb := Label.new(); lb.position = Vector2(30, 650); lb.add_theme_font_size_override("font_size", 28)
	lb.add_theme_color_override("font_outline_color", Color.BLACK); lb.add_theme_constant_override("outline_size", 8)
	lb.text = "%s | %s | %s (red = wrench tip)" % ["wrench455 ON" if preload("res://scripts/level/wrench455/wrench455.gd").ON else "wrench455 OFF", c.id, _shot_req]
	cl.add_child(lb)
	var pin := func(): cam.current = true; cam.global_transform = xf
	RenderingServer.frame_pre_draw.connect(pin)
	for i in 3: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [shots, c.id, "on" if preload("res://scripts/level/wrench455/wrench455.gd").ON else "off"], 0.88)
	RenderingServer.frame_pre_draw.disconnect(pin)
	cam.queue_free(); ball.queue_free(); cl.queue_free()
	_shot_done = true
	get_tree().paused = false

func _finish(p, c: Dictionary) -> void:
	_strike()
	_shot_done = false; _shot_req = ""
	var pick := "none"
	var ml = p.melee_last
	if is_instance_valid(ml): pick = "target" if ml == tgt else "other"
	var snd := ",".join(PackedStringArray(heard.filter(func(n): return n.begins_with("melee") or n.begins_with("impact") or n.begins_with("slam") or n.begins_with("wrench"))))
	var lag := "-"
	if row.dmg >= 0.0 and row.near_t >= 0.0: lag = "%.0f" % ((row.dmg - row.near_t) * 1000.0)
	if row.slammed: pick += "+slam"
	_w("%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%.0f\t%.2f\t%d\t%.0f\t%.0f\t%.2f" % [c.id, pick,
		("%.0f" % (row.dmg * 1000.0)) if row.dmg >= 0.0 else "-",
		("%.0f" % (row.touch * 1000.0)) if row.touch >= 0.0 else "-",
		("%.0f" % (row.near_t * 1000.0)) if row.near_t >= 0.0 else "-",
		("%.0f" % (row.near * 100.0)) if row.near < INF else "-",
		("%.0f" % (row.gap * 100.0)) if row.gap < INF else "-",
		lag, snd if snd != "" else "-", (FX.stop_total - stop0) * 1000.0, row.shake, _knocks() - int(row.knock0),
		row.blocked * 1000.0, row.free * 1000.0, row.cd_max])
	print("[w486] case %s all=%s" % [c.id, ",".join(PackedStringArray(all_heard))])
	all_heard.clear()
	sw_t = -1.0
	_next()

func _tpos(c: Dictionary) -> Vector3:
	if not PLACES.has(c.place):
		return spot + Vector3(0, 0, 2.0)
	var a := deg_to_rad(float(PLACES[c.place][0]))
	var d := float(PLACES[c.place][1])
	return spot + Vector3(sin(a) * d, 0, cos(a) * d)

func _next() -> void:
	if tgt and is_instance_valid(tgt): tgt.queue_free()
	tgt = null
	if wall and is_instance_valid(wall): wall.queue_free()
	wall = null
	ci += 1
	if ci >= cases.size():
		_w("done"); f.close(); get_tree().quit(); return
	var c: Dictionary = cases[ci]
	var p = Game.player
	p.global_position = spot; p.velocity = Vector3.ZERO; p.face_yaw = 0.0
	p.combo = 0; p.combo_window = 0.0; p.melee_last = null
	if c.place == "wall" or c.place == "knock":
		wall = StaticBody3D.new(); wall.collision_layer = 1; wall.collision_mask = 0
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(3.2, 2.6, 0.3); cs.shape = bs; wall.add_child(cs)
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bs.size; mi.mesh = bm; wall.add_child(mi)
		Game.main.add_child(wall)
		wall.global_position = spot + Vector3(0, 1.3, 1.5 if c.place == "wall" else 1.1)
	if c.kind != "":
		tgt = Game.main.spawn_bot(c.kind, _tpos(c), Rect2(spot.x - 20, spot.z - 20, 40, 40))
		if tgt:
			tgt.set_physics_process(false); tgt.set_process(false)
			tgt.global_position = _tpos(c)
			if tgt.has_method("set") and tgt.get("hp") != null: tgt.set("hp", 999.0)
			if not Game.bot_hit.is_connected(_on_bot_hit): Game.bot_hit.connect(_on_bot_hit)
	st = 0; t = 0.0

func _on_bot_hit(b: Node, _a: float) -> void:
	on_hit(b)
