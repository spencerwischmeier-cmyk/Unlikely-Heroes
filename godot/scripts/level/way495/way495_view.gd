extends Node
## way495 dev probe (`--way495-view[=out.tsv]`, xvfb + gl_compatibility + --draw309-pc, with --no-title --no-cutscenes
## --no-bots): does scenery hide what leads the player? It follows the walked route (ping273's graph) from each story goal to
## the next way-in / goal and looks from 0, 25, 50 and 75 % of it with a third-person lens turned to that goal. The
## drawn level is the judge, not collision: the marks are painted flat magenta and drawn once behind everything that
## is in front of them and once over everything, so `seen` = visible pixels / all pixels.
##   the goal beacon (shaft and gem, at the size wayfinding.gd gives it from there)
## (The painted chevrons and bunting are gone since float177, so the beacons do that work alone.)
## `--way495-routes` (headless) prints the walked route of every leg instead. `--way495-only=<zone,zone>`: those legs only.
## `--way495-try=<goal;goal>:<from;from>` (x,y,z each): beacons stood at those goals, seen from those spots.
## `--way495-shots=<dir>` also saves a picture of every spot with seen < 0.35 as the player's lens has it (marks as drawn).
const SIZE := Vector2i(480, 270)
const FOV := 70.0
var out := ""
var shots := ""
var only := ""
var rows: PackedStringArray = []
var sv: SubViewport
var cam: Camera3D
var wf: Node
var _gt := 0.0
var mk: StandardMaterial3D
var mk_top: StandardMaterial3D

func _physics_process(dt: float) -> void: _gt += dt

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--way495-view="): out = a.substr(14)
		if a.begins_with("--way495-only="): only = a.substr(14)
		if a.begins_with("--way495-shots="): shots = a.substr(15); DirAccess.make_dir_recursive_absolute(shots)
	_run.call_deferred()

func _row(s: String) -> void:
	rows.append(s); print("[way495] ", s)

func _mark(top: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1, 0, 1); m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = top; m.disable_fog = true
	if top: m.render_priority = 127; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _run() -> void:
	get_viewport().disable_3d = true
	while _gt < 14.0: await get_tree().physics_frame
	wf = Game.main.get_node_or_null("Wayfinding")
	mk = _mark(false); mk_top = _mark(true)
	sv = SubViewport.new(); sv.size = SIZE; sv.world_3d = Game.level.get_world_3d()
	sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	sv.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	add_child(sv)
	cam = Camera3D.new(); cam.fov = FOV; cam.far = 600.0
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color.BLACK
	cam.environment = e
	sv.add_child(cam); cam.current = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for ri in Game.level.rails.size(): Game.level.set_rail_locked(ri, false)
	var g: Node = load("res://scripts/level/ping273/ping273.gd").inst
	g.bake_now()
	if OS.get_cmdline_user_args().has("--way495-routes"):
		for leg in _legs():
			var line := ""
			var pts := _route(g, leg[1], leg[2])
			for i in range(0, pts.size(), 3): line += " %.0f,%.1f,%.0f" % [pts[i].x, pts[i].y, pts[i].z]
			_row("ROUTE\t%s\t%s\t%s" % [leg[0], str(leg[2]), line])
		get_tree().quit(); return
	await _beacons(g)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string("\n".join(rows) + "\n"); f.close()
	get_tree().quit()

## [zone id, from, to] for every leg: goal to way-in to goal, switches one after another
func _legs() -> Array:
	var legs := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--way495-try="):
			var s := a.substr(13).split(":")
			for g in s[0].split(";"): for p in s[1].split(";"): legs.append(["try", _v(p), _v(g)])
			return legs
	var from: Vector3 = Game.level.start_pos
	for z in Game.level.zones:
		var pts: Array = (wf.VIA.get(z.id, []) as Array).duplicate()
		if z.id == "gardens" and OS.get_cmdline_user_args().has("--no-way495"): pts.pop_front()
		if z.get("kind", "") == "activate" and not z.get("switches", []).is_empty():
			for s in z.switches: pts.append(s.pos)
		else: pts.append(wf._zone_goal(z))
		for p in pts:
			legs.append([z.id, from, p]); from = p
	return legs

func _v(s: String) -> Vector3:
	var f := s.split(","); return Vector3(float(f[0]), float(f[1]), float(f[2]))

func _route(g: Node, a: Vector3, b: Vector3) -> Array:
	var d = g._dots(a, b, 400, 0.01, 1.0, true)
	var pts: Array = [a]
	if d is Array and not (d as Array).is_empty(): pts.append_array(d)
	else:
		var n := maxi(2, int(a.distance_to(b) / 2.0))
		for i in range(1, n): pts.append(a.lerp(b, float(i) / n))
	return pts

func _floor(p: Vector3) -> Variant:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5, 0), p - Vector3(0, 4.0, 0), 1)
	q.exclude = [Game.player.get_rid()]
	var h := Game.level.get_world_3d().direct_space_state.intersect_ray(q) as Dictionary
	return h.position if not h.is_empty() else null

## the player's lens: 4.6 m behind Vesk's shoulders, pulled in at walls, looking the way of `to`
func _pose(p: Vector3, to: Vector3, pitch_to := false) -> void:
	var dir := Vector3(to.x - p.x, 0, to.z - p.z)
	dir = dir.normalized() if dir.length() > 0.1 else Vector3.FORWARD
	var piv := p + Vector3(0, 1.7, 0)
	var back := piv - dir * 4.6 + Vector3(0, 0.9, 0)
	var q := PhysicsRayQueryParameters3D.create(piv, back, 1); q.exclude = [Game.player.get_rid()]
	var h := Game.level.get_world_3d().direct_space_state.intersect_ray(q) as Dictionary
	if not h.is_empty(): back = piv.lerp(back, clampf(piv.distance_to(h.position) / piv.distance_to(back) - 0.08, 0.1, 1.0))
	var look := piv + dir * 10.0 + Vector3(0, clampf((to.y + 3.0 - piv.y) * 10.0 / maxf(p.distance_to(to), 6.0), -8.0, 8.0) if pitch_to else -0.4, 0)
	cam.look_at_from_position(back, look)

func _shoot() -> Image:
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	return sv.get_texture().get_image()

func _count(img: Image) -> int:
	img.convert(Image.FORMAT_RGB8)
	var b := img.get_data()
	var n := 0
	for i in range(0, b.size(), 3):
		if b[i] > 150 and b[i + 2] > 150 and b[i + 1] < 90: n += 1
	return n

## [visible px, all px] of the marks in `nodes`
func _seen(nodes: Array) -> Vector2i:
	for n in nodes: n.material_override = mk
	var a := _count(await _shoot())
	for n in nodes: n.material_override = mk_top
	var b := _count(await _shoot())
	return Vector2i(a, b)

func _beacons(g: Node) -> void:
	var M = load("res://scripts/level/marker369/marker369.gd")
	var root := Node3D.new(); root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Game.main.add_child(root)
	var src: Dictionary = wf.beacons[0]
	var s := MeshInstance3D.new(); s.mesh = src.shaft.mesh; root.add_child(s)
	var gm := MeshInstance3D.new(); gm.mesh = src.gem.mesh; root.add_child(gm)
	wf.set_process(false)
	for b in wf.beacons: b.root.visible = false
	for leg in _legs():
		if only != "" and not (",%s," % only).contains(",%s," % leg[0]): continue
		var to: Vector3 = leg[2]
		var on_sw := false
		for z in Game.level.zones:
			for sw in z.get("switches", []): if (sw.pos as Vector3).distance_to(to) < 0.5: on_sw = true
		var at: Vector3 = M.beacon_spot(to, on_sw)
		var pts := _route(g, leg[1], to)
		var line := ""
		for u in ([0.0, 0.25, 0.5, 0.75] if leg[0] != "try" else [0.0]):
			var p: Vector3 = pts[int(u * (pts.size() - 1))]
			var fl = _floor(p)
			if fl != null: p = fl
			var d := p.distance_to(to)
			if d < 9.0 and leg[0] != "try": line += "\t%d:near" % int(u * 100); continue
			var wide := clampf(d / 45.0, 1.0, 2.6)
			root.global_position = at
			s.position.y = 17.0; s.scale = Vector3(wide, 1, wide)
			gm.position.y = 4.2; gm.scale = Vector3.ONE * (1.0 + clampf(d / 60.0, 0.0, 1.5))
			_pose(p, at)
			var v: Vector2i = await _seen([s, gm])
			var gv: Vector2i = Vector2i.ZERO
			s.visible = false; gv = await _seen([gm]); s.visible = true
			line += "\t%d:%.2f(%d)gem%.2f" % [int(u * 100), float(v.x) / maxi(v.y, 1), v.x, float(gv.x) / maxi(gv.y, 1)]
			if shots != "" and v.x < maxf(150.0, 0.35 * v.y):
				s.material_override = mk
				gm.material_override = mk
				var img := await _shoot()
				img.save_png(shots.path_join("%s_%d_%d_%d.png" % [leg[0], roundi(to.x), roundi(to.z), int(u * 100)]))
		_row("BEACON\t%s\t%s\tpts %d%s" % [leg[0] if leg[0] != "try" else "from %s floor %s" % [leg[1], _floor(to)], str(to.snapped(Vector3.ONE * 0.1)), pts.size(), line])
	root.queue_free()
