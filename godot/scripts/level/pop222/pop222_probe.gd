extends Node
## pop222 probe (`--pop222-probe[=<secs>]`): what pops in or out in front of the camera on its way through the level.
## Every 3rd frame, for every GeometryInstance3D with a draw distance (visibility_range_end) it checks whether the
## camera crossed that distance while the piece was in view and at least MIN_PX tall on a 1080p screen. A piece
## with a dither fade (FADE_SELF and a margin) counts as "faded", one without as a "pop". Every 0.5 s it also
## checks the plain `visible` flag of every piece in view (people / props a script hides by distance) and counts
## the flips within POP_NEAR..range (a flip nearer than that is a story change, not distance).
## Prints "[pop222] top" lists by source (owning script : node) at the end, and "[pop222] spot" per area.

const MIN_PX := 6.0
var secs := 600.0
var t := 0.0
var frame := 0
var ranged: Array = []        # [GeometryInstance3D, was_in: bool, src: String, r: float]
var vis: Dictionary = {}      # id -> [node, was_visible, src, r]
var pops := {}                # src -> count
var faded := {}
var flips := {}
var spot_pops := {}           # area -> count
var spot := ""
var n_events := 0
var done := false
var refresh := 0.0
var log_each := OS.get_cmdline_user_args().has("--pop222-each")
var P493_PROBE := not OS.get_cmdline_user_args().has("--pop222-legacy")   # pop493: honest start state + node path on --pop222-each (--pop222-legacy: the old count)
# --pop222-route[=<m/s>]: a camera of its own flies the story route (zone to zone, 3.2 m up, looking ahead) at
# running speed, so every run sees the same thing; --pop222-zones=<a>,<b> limits it to that stretch
var route := false
var speed := 9.0
var path: PackedVector3Array = []
var names: PackedStringArray = []
var leg := 0
var leg_t := 0.0
var rcam: Camera3D
# --pop222-strip=<prefix>,<zone>,<from 0..1>,<frames>,<every>: start the route at that zone's leg, save a
# frame every <every> frames (<prefix>NN.png), quit after the last (use --fixed-fps 30 so frames are even)
# --pop222-yaw=<deg>: (vfix498) the route camera looks that far off the way it flies (180 = back), for what a look ahead
# never sees; --pop222-sky counts the pieces in SkyWorld too (atmos495/496 build theirs there)
var yaw := 0.0
var sky := OS.get_cmdline_user_args().has("--pop222-sky")
# --pop222-walk: (vfix498) Vesk is carried along under the route camera, so the people and props scripts make and free by
# his distance come and go as in play; pieces made or freed in view (25 m off or more) are counted as born / gone
var walk := OS.get_cmdline_user_args().has("--pop222-walk")
var born: Array = []          # ids of pieces added since the last look
var born_n := {}
var gone_n := {}
var strip := []
var strip_f := 0
var last_cp := Vector3.INF
var jumped_r := false
var ready_go := false
var jumped_v := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pop222-probe="): secs = float(a.substr(15))
		if a == "--pop222-route": route = true
		if a.begins_with("--pop222-route="): route = true; speed = float(a.substr(15))
		if a.begins_with("--pop222-yaw="): yaw = deg_to_rad(float(a.substr(13)))
		if a.begins_with("--pop222-strip="): strip = a.substr(15).split(","); route = true

func _build_route() -> void:
	var zs: Array = Game.level.zones if Game.level and "zones" in Game.level else []
	var lim := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pop222-zones="): lim = a.substr(15).split(",")
	var on := lim.is_empty()
	for z in zs:
		if not lim.is_empty() and String(z.id) == lim[0]: on = true
		if on:
			var r: Rect2 = z.rect
			path.append(Vector3(r.get_center().x, float(z.get("y", 0.0)) + 3.2, r.get_center().y)); names.append(String(z.id))
		if not lim.is_empty() and lim.size() > 1 and String(z.id) == lim[1]: on = false
	rcam = Camera3D.new(); rcam.fov = 70.0; rcam.far = 4000.0
	var gc := get_viewport().get_camera_3d()
	if gc: rcam.fov = gc.fov; rcam.far = gc.far
	add_child(rcam); rcam.current = true
	print("[pop222] route: %d zones, %s" % [path.size(), " > ".join(names)])
	if strip.size() >= 5:
		leg = maxi(0, names.find(strip[1])); leg_t = float(strip[2])

func _fly(dt: float) -> void:
	if path.size() < 2: return
	if not rcam.current: rcam.current = true
	var a := path[leg]; var b := path[leg + 1]
	var len := maxf(1.0, a.distance_to(b))
	leg_t += dt * speed / len
	if leg_t >= 1.0:
		leg_t = 0.0; leg += 1
		if leg >= path.size() - 1: _report(); get_tree().quit(); return
		a = path[leg]; b = path[leg + 1]
	var p := a.lerp(b, leg_t)
	rcam.global_position = p
	if walk and Game.player: Game.player.global_position = p - Vector3(0, 2.2, 0); Game.player.velocity = Vector3.ZERO
	var fwd := (b - a); fwd.y = 0.0
	if fwd.length() > 0.1: rcam.look_at(p + fwd.normalized().rotated(Vector3.UP, yaw) * 10.0 + Vector3(0, -1.2, 0), Vector3.UP)

func _src(n: Node) -> String:
	var p := n
	var nm := String(n.name).get_slice("@", 0)
	var q := n.get_parent()
	while nm == "" and q != null:   # generated nodes (batches, kit pieces): name them after the first named parent
		nm = String(q.name).get_slice("@", 0); q = q.get_parent()
	if n is MeshInstance3D and (n as MeshInstance3D).mesh and (n as MeshInstance3D).mesh.resource_name != "":
		nm += "/" + (n as MeshInstance3D).mesh.resource_name
	while p != null:
		var s: Script = p.get_script()
		if s and not String(s.resource_path).ends_with("level.gd"):
			return "%s:%s" % [String(s.resource_path).get_file().get_basename(), nm if nm != "" else String(p.name)]
		p = p.get_parent()
	return "scene:" + nm

func _gather() -> void:
	ranged.clear()
	var st: Array = [Game.main]
	var seen := {}
	for id in vis.keys(): seen[id] = true
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n == null or (n.name == "SkyWorld" and not sky): continue
		for c in n.get_children(): st.append(c)
		if not (n is GeometryInstance3D) or n is Label3D or n is GPUParticles3D or n is CPUParticles3D: continue
		var g := n as GeometryInstance3D
		var ab := g.get_aabb()
		var r := ab.size.length() * 0.5 * g.global_transform.basis.get_scale().x
		if r < 0.15: continue
		if g.visibility_range_end > 0.0 and g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:   # (pop222's shadow twins: not seen)
			# pop493: start from the piece's real side of its range. Starting every piece "in" made each refresh count
			# the far pieces in view as pops (a crossing at 285 m on a 64 m range); --pop222-legacy keeps the old count
			var was_in := true
			var cam := get_viewport().get_camera_3d()
			if P493_PROBE and cam: was_in = cam.global_position.distance_to(g.global_transform * ab.get_center()) <= g.visibility_range_end
			ranged.append([g, was_in, _src(g), r])
		var id := g.get_instance_id()
		if P493_PROBE and g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue   # pop493: shadow twins are not seen either
		if not seen.has(id): vis[id] = [g, g.is_visible_in_tree(), "", r]

func _px(cam: Camera3D, c: Vector3, r: float) -> float:
	var d := maxf(0.1, cam.global_position.distance_to(c))
	return r / (d * tan(deg_to_rad(cam.fov) * 0.5)) * 540.0

func _process(dt: float) -> void:
	if done or not is_inside_tree(): return
	if get_tree().paused: return
	t += dt; frame += 1
	if t >= 12.0 and not ready_go:
		# start once the batcher, pc126 and pop222 have finished with the level (else pieces change under the count)
		var busy := false
		for nm in ["Pc126", "Pop222", "Pop493", "Vfix496"]:
			var nd: Node = get_parent().get_node_or_null(nm)
			if nd and nd.is_processing(): busy = true
		var b = Game.main.get_node_or_null("ZzzBatcher") if Game.main else null
		if b != null and "done" in b and not b.done: busy = true
		if busy and t < 240.0: return
		ready_go = true; refresh = 0.0
		print("[pop222] level settled at %.0f s" % t)
	if not ready_go: return
	if route and rcam == null: _build_route()
	if rcam: _fly(dt)
	if rcam and strip.size() >= 5:
		strip_f += 1
		var every := int(strip[4])
		if strip_f % every == 0:
			var k := strip_f / every
			if OS.get_cmdline_user_args().has("--pop222-near"): _near()
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s%02d.png" % [strip[0], k])
			if k >= int(strip[3]): get_tree().quit()
	if done: return
	var cam := get_viewport().get_camera_3d()
	if cam == null or t < 12.0: return
	var jump := last_cp != Vector3.INF and cam.global_position.distance_to(last_cp) > 4.0   # a teleport / camera cut: everything changes at once, not a pop
	last_cp = cam.global_position
	if jump: jumped_r = true; jumped_v = true
	refresh -= dt
	if refresh <= 0.0: _gather(); refresh = 30.0
	if walk:
		if not get_tree().node_added.is_connected(_added): get_tree().node_added.connect(_added); get_tree().node_removed.connect(_removed)
		_look_born(cam)
	spot = _area()
	if frame % 3 == 0:
		var jr := jumped_r; jumped_r = false
		var cp := cam.global_position
		for e in ranged:
			if not is_instance_valid(e[0]): continue
			var g: GeometryInstance3D = e[0]
			var c := g.global_transform * g.get_aabb().get_center()
			var d := cp.distance_to(c)
			var inside := d <= g.visibility_range_end
			if inside == bool(e[1]): continue
			e[1] = inside
			if jr or not g.is_visible_in_tree() or not cam.is_position_in_frustum(c): continue
			if _px(cam, c, float(e[3])) < MIN_PX: continue
			var fade := (g.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED and g.visibility_range_end_margin > 0.0) or g.has_meta(&"pop222")
			var src: String = e[2]
			if fade: faded[src] = int(faded.get(src, 0)) + 1
			else:
				pops[src] = int(pops.get(src, 0)) + 1; spot_pops[spot] = int(spot_pops.get(spot, 0)) + 1; n_events += 1
				if log_each: print("[pop222] pop %s at %.0f m (%s) %s px %.0f end %.0f r %.1f%s" % [src, d, "in" if inside else "out", spot, _px(cam, c, float(e[3])), g.visibility_range_end, float(e[3]), _why(g) if P493_PROBE else ""])
	if frame % 30 == 0:
		var jv := jumped_v; jumped_v = false
		var cp2 := cam.global_position
		for id in vis.keys():
			var e: Array = vis[id]
			if not is_instance_valid(e[0]): vis.erase(id); continue
			var g: GeometryInstance3D = e[0]
			var v := g.is_visible_in_tree()
			if v == bool(e[1]): continue
			e[1] = v
			var c := g.global_transform * g.get_aabb().get_center()
			var d := cp2.distance_to(c)
			if jv or d < 25.0 or not cam.is_position_in_frustum(c) or _px(cam, c, float(e[3])) < MIN_PX: continue
			if e[2] == "": e[2] = _src(g)
			if _eased(g): faded[e[2]] = int(faded.get(e[2], 0)) + 1; continue      # vfix498 fades these in and out
			flips[e[2]] = int(flips.get(e[2], 0)) + 1
			if log_each: print("[pop222] flip %s at %.0f m (%s) %s" % [e[2], d, "shown" if v else "hidden", spot])
	_watch_eased()
	if t >= secs: _report()

## vfix498: every node it eases, each frame: must start see-through (faded in) and, at the ends of a run, leave see-through
var eased := {}              # instance id -> [node, was visible, last transparency]
var eased_n := {"in faded": 0, "in whole": 0, "out faded": 0, "out whole": 0}
func _watch_eased() -> void:
	if frame % 60 == 1:
		for id in vis.keys():
			var g = vis[id][0]
			if not is_instance_valid(g) or eased.has(id) or not _eased(g): continue
			eased[id] = [g, g.is_visible_in_tree(), g.transparency]
	var cam := get_viewport().get_camera_3d()
	for id in eased.keys():
		var e: Array = eased[id]
		if not is_instance_valid(e[0]): eased.erase(id); continue
		var g: GeometryInstance3D = e[0]
		var v := g.is_visible_in_tree()
		if v != e[1] and not jumped_v and cam:
			var c := g.global_transform * g.get_aabb().get_center()
			if cam.global_position.distance_to(c) >= 25.0 and cam.is_position_in_frustum(c) and _px(cam, c, float(vis[id][3]) if vis.has(id) else 0.5) >= MIN_PX:
				var k: String = ("in " if v else "out ") + ("faded" if (g.transparency if v else float(e[2])) > 0.6 else "whole")
				eased_n[k] += 1
				if log_each and k.ends_with("whole"): print("[pop222] eased %s %s at %.0f m" % [k, _src(g), cam.global_position.distance_to(c)])
		e[1] = v; e[2] = g.transparency

func _area() -> String:
	if rcam and leg < names.size(): return names[leg]
	if Game.story and "index" in Game.story and Game.story.index >= 0 and Game.story.index < Game.story.zones.size():
		if not OS.get_cmdline_user_args().has("--traverse=all"): return String(Game.story.zones[Game.story.index].id)
	var tr: Node = get_tree().root.find_child("Traverse*", true, false)
	if tr and "cur" in tr: return str(tr.cur)
	var p: Vector3 = Game.player.global_position if Game.player else Vector3.ZERO
	return "%d,%d" % [int(round(p.x / 60.0)) * 60, int(round(p.z / 60.0)) * 60]

func _eased(n: Node) -> bool:
	while n != null and n != Game.main:
		if n.has_meta(&"vfix498"): return true
		n = n.get_parent()
	return false

func _added(n: Node) -> void:
	if n is MeshInstance3D or n is MultiMeshInstance3D or n is CSGShape3D: born.append(n.get_instance_id())

func _look_born(cam: Camera3D) -> void:
	for id in born:
		var g := instance_from_id(id) as GeometryInstance3D
		if g == null or not g.is_inside_tree() or not g.is_visible_in_tree() or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		_count_born(g, cam, born_n, "born")
	born.clear()

func _removed(n: Node) -> void:
	if not (n is MeshInstance3D or n is MultiMeshInstance3D or n is CSGShape3D): return
	var g := n as GeometryInstance3D
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if done or cam == null or not g.is_visible_in_tree() or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return
	_count_born(g, cam, gone_n, "gone")

func _count_born(g: GeometryInstance3D, cam: Camera3D, into: Dictionary, what: String) -> void:
	var ab := g.get_aabb()
	var c := g.global_transform * ab.get_center()
	var d := cam.global_position.distance_to(c)
	var r := ab.size.length() * 0.5 * g.global_transform.basis.get_scale().x
	if g.visibility_range_end > 0.0 and d > g.visibility_range_end: return
	if d < 25.0 or not cam.is_position_in_frustum(c) or _px(cam, c, r) < MIN_PX: return
	var src := _src(g)
	if _eased(g): faded[src] = int(faded.get(src, 0)) + 1; return
	into[src] = int(into.get(src, 0)) + 1
	if log_each: print("[pop222] %s %s at %.0f m %s px %.0f %s" % [what, src, d, spot, _px(cam, c, r), g.get_path()])

func _exit_tree() -> void:
	_report()

func _top(d: Dictionary, n := 14) -> String:
	var ks := d.keys()
	ks.sort_custom(func(a, b): return int(d[a]) > int(d[b]))
	var out := PackedStringArray()
	for k in ks.slice(0, n): out.append("%s %d" % [k, d[k]])
	return ", ".join(out)

func _report() -> void:
	if done: return
	done = true
	var s := func(d: Dictionary) -> int:
		var x := 0
		for k in d: x += int(d[k])
		return x
	print("[pop222] %.0f s, ranged pieces %d, tracked %d: hard pops %d, dither fades %d, script hides/shows %d" % [t, ranged.size(), vis.size(), s.call(pops), s.call(faded), s.call(flips)])
	print("[pop222] top pops: ", _top(pops))
	if walk: print("[pop222] made in view %d: %s\n[pop222] freed in view %d: %s" % [s.call(born_n), _top(born_n), s.call(gone_n), _top(gone_n)])
	print("[pop222] top flips: ", _top(flips))
	print("[pop222] eased pieces %d: %s" % [eased.size(), eased_n])
	print("[pop222] top fades: ", _top(faded, 6))
	print("[pop222] spot pops: ", _top(spot_pops, 20))

func _near() -> void:
	var st: Array = [Game.main]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children(): st.append(c)
		if not (n is GeometryInstance3D): continue
		var g := n as GeometryInstance3D
		var c := g.global_transform * g.get_aabb().get_center()
		if c.distance_to(rcam.global_position) < 7.0 and rcam.is_position_in_frustum(c):
			print("[pop222-near] %s vis %s layers %d cast %d end %.0f meta %s parent %s" % [g.get_path(), g.is_visible_in_tree(), g.layers, g.cast_shadow, g.visibility_range_end, g.get_meta_list(), g.get_parent().name])

## pop493: where a popping piece lives and what it draws with, so a pop can be traced to its builder
func _why(g: GeometryInstance3D) -> String:
	var m: Material = g.material_override
	if m == null and g is MeshInstance3D and (g as MeshInstance3D).mesh and (g as MeshInstance3D).mesh.get_surface_count() > 0:
		m = (g as MeshInstance3D).get_surface_override_material(0)
		if m == null: m = (g as MeshInstance3D).mesh.surface_get_material(0)
	if m == null and g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
		var mm := (g as MultiMeshInstance3D).multimesh.mesh
		if mm.get_surface_count() > 0: m = mm.surface_get_material(0)
	var mt := "null"
	if m is ShaderMaterial and (m as ShaderMaterial).shader: mt = String((m as ShaderMaterial).shader.resource_path).get_file()
	elif m is StandardMaterial3D:
		var sm := m as StandardMaterial3D
		mt = "std%s%s%s" % [" transp" if sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else "", " emis" if sm.emission_enabled else "", " fade" if sm.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED else ""]
	elif m: mt = m.get_class()
	return " %s [%s fm%d m%.0f b%.0f vp%s sh%d]" % [g.get_path(), mt, g.visibility_range_fade_mode, g.visibility_range_end_margin, g.visibility_range_begin, "" if g.visibility_parent.is_empty() else "1", g.cast_shadow]
