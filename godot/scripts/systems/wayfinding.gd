extends Node
## Wayfinding: shows where to go next with in-world cues instead of a busy HUD.
##   - Objective beacons: a soft gold light shaft with a spinning gem and a pulsing ground ring stands on the
##     current goal. It grows out of the ground with a chime the moment a goal becomes current, and goes out
##     when you get there. "activate" goals get one beacon per switch still to throw (the turbines, the dish
##     cranks); a thrown switch's beacon goes out. Long legs that run through a route (the cargo lift, the
##     promenade hooks) light the route's way-in first (VIA below), then the goal. Hidden in fights and cutscenes.
##   - Dodger glance: when Vesk stands still for a few seconds out of a fight, Dodger turns to the goal, drifts a
##     little way toward it and bobs at it ("this way!"). (Never touches his eye colour.)
##   - The HUD's objective marker (hud.gd) only shows once Vesk has stood idle for a while or wandered without
##     getting closer; the beacons do the everyday work. Dodger Ping (dodger_ping.gd) still lays its trail when
##     lost; both read the same goal from target() (so the ping trail also points at the next switch).
## Route cues painted in the level (chevrons, bunting) are built by scripts/level/areas/zz_wayfind.gd.
## Flags: `--no-wayfinding` (all of it off, HUD marker back to always-on), `--wayfind-audit` (headless: prints a
## per-leg readability report of the story path, then quits), `--wayfind-hud` (HUD marker always on, beacons kept).

const Device := preload("res://scripts/device.gd")
const F975 := preload("res://scripts/level/f975/f975.gd")
const GOLD := Color(1.0, 0.78, 0.28)
const MAX_BEACONS := 3
const IDLE_GLANCE := 3.5       # s standing still before Dodger looks the way
const IDLE_HUD := 7.0          # s standing still before the HUD marker shows
const STALL_HUD := 25.0        # s without getting closer before the HUD marker shows
const NEAR := 9.0              # a goal this close counts as reached for the beacon (story decides the rest)
## the way-in to a long leg, keyed by zone id: the beacon stands here first, until Vesk is near it or has
## got closer to the goal than it is. Final world coordinates (after the Spread pass).
const VIA := {
	"junk_crash": [Vector3(-10.75, 1.2, 122.4), Vector3(-11.0, 2.4, 119.8)], # open237: the scrap block's corner, then the pile's corner over it (elsewhere the pile is a sheer 2.4 m); --no-open237
	"plaza": [Vector3(0.0, 0.1, 76.0)],                                     # intro85: out of the junkyard, the viaduct's broken edge (jump or ride the cable); --no-intro85
	"terrace": [Vector3(90.5, 6.0, -38.0), Vector3(-23.5, 0.0, 32.6)],     # Pier C cargo lift, then the lantern bridge
	"gardens": [Vector3(-80.5, 2.4, 22.5), Vector3(-85.0, 4.8, 3.0), Vector3(-77.0, 4.0, -20.0)],      # way495: up on tier 2 (tier 3 is behind the shop-houses from the terrace; --no-way495); tier 3 (double jumps), tier 4 (over the glide gap)
	"mast_climb": [Vector3(-51.0, 8.8, -38.0), Vector3(-25.0, 6.6, -40.3)], # the promenade end (hooks), the cable car station
	"mast_pylon": [Vector3(33.0, 12.8, -43.7)],                             # the east catwalk's end, where the cable starts
	"mast": [Vector3(56.2, 13.0, -66.4), Vector3(51.0, 23.0, -63.5)],       # the pylon lift, then its top by the hooks
	"yard_gate": [Vector3(20.0, 20.5, -50.6)],                              # obj203: the dish deck's rail down to the yard (the beacon stood at the far end, 20 m below); --no-obj203
}

static var _args := OS.get_cmdline_user_args()
var off := _args.has("--no-wayfinding")
var hud_always := _args.has("--wayfind-hud")
static var _shaft_shader: Shader
var beacons: Array = []        # { root, shaft, gem, ring, mat, gem_mat, a, grow, pos, on }
var goal_key := ""
var via_i := 0
var idle_t := 0.0
var stall_t := 0.0
var best_d := INF
var hud_latch := false
var latch_d := INF
var t := 0.0
var glance := 0.0

func _ready() -> void:
	if _args.has("--wayfind-audit"):
		_audit.call_deferred(); return
	if off: return
	_build_beacons.call_deferred()
	for a in _args:
		if a.begins_with("--wayfind-shot="): _shot.call_deferred(a.substr(15))

func is_on() -> bool:
	return not off

# ---------------------------------------------------------------- goals
## The current goal points (ground level). Empty in fights, before the story starts and after it ends.
func goals() -> Array:
	var st = Game.story
	if st == null or not is_instance_valid(st) or not "zones" in st or st.finished: return []
	# a side job is running: the story can wait (no beacon, HUD marker or Dodger glance pulling away from it)
	var jobs: Node = Game.main.get_node_or_null("SideJobs") if Game.main else null
	var jr = jobs.get("run") if jobs else null
	if jr is Dictionary and not jr.is_empty(): return []
	var i: int = st.index
	if i < 0 or i >= st.zones.size(): return []
	var z: Dictionary = st.zones[i]
	var kind: String = z.get("kind", "")
	if st.active:
		var up: Vector3 = F975.back(z.id, true, via_i)      # f975: off the dish deck, or away from the pylon's fight: the way back up
		if up != Vector3.INF: return [up]
		if kind != "activate": return []
		var out := []
		var list: Array = z.get("switches", [])
		for sw in st.switches:
			if not is_instance_valid(sw) or sw.dead: continue
			var k := int(sw.get_meta("index", -1))
			var g: Vector3 = sw.global_position
			if k >= 0 and k < list.size(): g = _switch_via(g, list[k].get("via", []))
			var dup := false
			for o in out: if (o as Vector3).distance_to(g) < 1.0: dup = true
			if not dup: out.append(g)
		return out
	var back: Vector3 = F975.back(z.id, false, via_i)      # f975: fallen off the mast: the way back up
	return [_via_or_goal(z) if back == Vector3.INF else back]

func _zone_goal(z: Dictionary) -> Vector3:
	var c: Vector2 = z.rect.get_center()
	return Vector3(c.x, float(z.get("y", 0.0)), c.y)

func _via_or_goal(z: Dictionary) -> Vector3:
	var g := _zone_goal(z)
	var vias: Array = VIA.get(z.id, [])
	if z.id == "plaza" and _args.has("--no-intro85"): return g
	if z.id == "yard_gate" and _args.has("--no-obj203"): return g
	if z.id == "junk_crash" and _args.has("--no-open237"): return g
	if off or vias.is_empty() or Game.player == null: return g
	if z.id == "gardens" and via_i < 1 and _args.has("--no-way495"): via_i = 1
	var p: Vector3 = Game.player.global_position
	# rope606: off the scrap pile and back on the ground = the way up starts again at the block; over the pile's sheer face
	# the beacon left him in front of a wall (a 2.4 m step, 1.2 m with the block)
	if z.id == "junk_crash" and via_i > 0 and p.y < 0.6 and Game.player.get("grounded") == true and not _args.has("--no-rope606"): via_i = 0
	if z.id == "junk_crash" and via_i == 0 and p.y < 0.6 and p.z < 118.2 and p.x < -9.6 and not off and not _args.has("--no-rope606") and not _args.has("--no-open237"): return Vector3(-9.0, 0.1, 118.9)      # behind the pile: round its corner first
	while via_i < vias.size():
		var v: Vector3 = vias[via_i]
		var jc: bool = z.id == "junk_crash" and not _args.has("--no-open237")   # open237: the scrap block's corner counts once he stands there
		if z.id == "mast" and via_i == 0 and not (p.y > v.y + 3.0 and Game.player.get("grounded") == true) and not _args.has("--no-arrive248"): return v   # arrive248: the pylon lift (a shuttle) counts once he is going up on it, not when near it 10 m under the goal
		if (p.distance_to(v) < (1.6 if jc else 4.0) and not (jc and (p.y < v.y - 0.3 or Game.player.get("grounded") != true))) or p.distance_to(g) < v.distance_to(g) - 4.0: via_i += 1
		else: return v
	return g

## a switch that sits across a route (a rail out to another pier, the spire catwalk): its beacon stands on the
## route's way-in first (the switch's `via` points, final coordinates, set by level/areas/x_sky_polish.gd) until
## Vesk is at it, past it (closer to the switch than it is) or already climbing above it toward a higher switch
func _switch_via(g: Vector3, vias: Array) -> Vector3:
	if off or vias.is_empty() or Game.player == null: return g
	var p: Vector3 = Game.player.global_position
	for v: Vector3 in vias:
		if p.distance_to(v) < 4.0 or p.distance_to(g) < v.distance_to(g) - 4.0: continue
		if g.y > v.y + 2.0 and p.y > v.y + 0.8: continue
		return v
	return g

## The point the HUD marker and Dodger Ping aim at (2 m above the goal), or null.
func target() -> Variant:
	var gs := goals()
	if gs.is_empty(): return null
	var p: Vector3 = Game.player.global_position if Game.player else Vector3.ZERO
	var best: Vector3 = gs[0]
	for g in gs: if (g as Vector3).distance_to(p) < best.distance_to(p): best = g
	best = preload("res://scripts/level/way495/way495.gd").pick(gs, p, best)   # way495: no hopping between two switches about as near
	return best + Vector3(0, 2.0, 0)

## hud.gd asks this before drawing its objective marker.
func hud_marker_wanted() -> bool:
	return off or hud_always or hud_latch

# ---------------------------------------------------------------- beacons
func _shader() -> Shader:
	if _shaft_shader: return _shaft_shader
	_shaft_shader = Shader.new()
	_shaft_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.78, 0.28, 1.0);
uniform float fade = 1.0;
uniform float base_fade = 0.14;
uniform float near_soft = 1.0;    // fix185: 1 = fade the shaft out by distance to the camera (--no-fix185 sets 0)   // vis181: the foot fades in over ~5 m (was 1 m: a hard-edged spike from up close)
varying float up;
void vertex() {
	up = clamp(VERTEX.y / 34.0 + 0.5, 0.0, 1.0);   // 0 at the foot, 1 at the top (mesh is 34 m tall)
}
void fragment() {
	float rim = abs(dot(NORMAL, VIEW));            // soft edges: the middle of the shaft glows, the sides fall off
	float bands = 0.85 + 0.15 * sin(up * 90.0 - TIME * 4.0);
	float a = smoothstep(0.0, base_fade, up) * pow(1.0 - up, 0.7) * smoothstep(0.0, 0.4, rim) * bands;
	ALBEDO = mix(col.rgb, vec3(1.0, 0.95, 0.75), smoothstep(0.75, 1.0, rim) * 0.7);
	// fix185: seen from the walkway the shaft read as a solid gold cone: it goes see-through within ~14 m of the camera and
	// is fully there again past ~45 m (far cue unchanged)
	float cam_d = length(VERTEX);
	float soft = mix(1.0, mix(0.1, 1.0, smoothstep(12.0, 45.0, cam_d)), near_soft);
	ALPHA = clamp(a * fade * 1.8 * soft, 0.0, 0.9);
}
"""
	_shaft_shader.code = preload("res://scripts/level/g964/g964.gd").shaft(_shaft_shader.code)      # g964: no hard sides (PC)
	return _shaft_shader

func _build_beacons() -> void:
	var sh := CylinderMesh.new(); sh.top_radius = 0.9; sh.bottom_radius = 1.3; sh.height = 34.0
	sh.radial_segments = preload("res://scripts/level/g964/g964.gd").segs(10); sh.rings = 1; sh.cap_top = false; sh.cap_bottom = false
	var gem := SphereMesh.new(); gem.radius = 0.6; gem.height = 1.7; gem.radial_segments = 4; gem.rings = 2
	var ring := TorusMesh.new(); ring.inner_radius = 1.45; ring.outer_radius = 1.7; ring.rings = 24; ring.ring_segments = 4
	for i in MAX_BEACONS:
		var root := Node3D.new(); root.name = "WayBeacon%d" % i; root.visible = false
		preload("res://scripts/level/marker369/marker369.gd").per_frame(root)   # marker369: bob/spin/pulse are set per drawn frame
		Game.main.add_child(root)
		var mat := ShaderMaterial.new(); mat.shader = _shader(); mat.set_shader_parameter("col", Color(1.0, 0.68, 0.12)); mat.set_shader_parameter("base_fade", 0.03 if _args.has("--no-vis181") else 0.14); mat.set_shader_parameter("near_soft", 0.0 if _args.has("--no-fix185") else 1.0)
		var s := MeshInstance3D.new(); s.mesh = sh; s.material_override = mat; s.position.y = 17.0
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(s)
		var gm := StandardMaterial3D.new(); gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.albedo_color = Color(1.0, 0.82, 0.3)
		var g := MeshInstance3D.new(); g.mesh = gem; g.material_override = gm; g.position.y = 4.0
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(g)
		var r := MeshInstance3D.new(); r.mesh = ring; r.material_override = gm; r.position.y = 0.12
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(r)
		beacons.append({ root = root, shaft = s, gem = g, ring = r, mat = mat, gem_mat = gm, a = 0.0, grow = 0.0, pos = Vector3.INF, on = false })

func _process(dt: float) -> void:
	if off or beacons.is_empty() or Game.player == null: return
	t += dt
	var p: Vector3 = Game.player.global_position
	var gs := [] if Game.input_locked else goals()
	# a new set of goals: the beacons grow out of the ground again
	var key := ""
	for g in gs: key += "%d,%d;" % [roundi(g.x), roundi(g.z)]
	var st = Game.story
	var zkey: String = "%d" % st.index if st else ""
	if zkey != goal_key.get_slice("|", 0):
		via_i = 0
	if key != goal_key.get_slice("|", 1) and key != "":
		_light_up(gs, p)
	goal_key = zkey + "|" + key
	for i in beacons.size():
		var b: Dictionary = beacons[i]
		var want := i < gs.size()
		if want:
			var g: Vector3 = gs[i]
			if b.pos.distance_to(g) > 0.5:
				b.pos = g; b.grow = 0.0
				b.root.global_position = preload("res://scripts/level/way495/way495.gd").stand(preload("res://scripts/level/marker369/marker369.gd").beacon_spot(g, _on_switch(g)))   # marker369: not inside a prop
		var d: float = p.distance_to(b.pos) if want else 0.0
		var target_a := 0.0
		if want: target_a = clampf((d - NEAR * 0.5) / NEAR, 0.0, 1.0) if not F975.close(b.pos) else clampf((d - 1.5) / 1.5, 0.0, 1.0)      # f975: a step up is only a few metres off
		b.a = move_toward(b.a, target_a, dt * 1.5)
		b.grow = minf(1.0, b.grow + dt * 0.9)
		var vis: bool = b.a > 0.01
		b.root.visible = vis
		if not vis: continue
		var e := _back_out(b.grow)
		# the shaft thins out up close so it never washes over the screen
		var near_k := clampf((d - 6.0) / 20.0, 0.15 if not _args.has("--no-vis181") else 0.25, 1.0)
		b.mat.set_shader_parameter("fade", b.a * near_k)
		var wide := clampf(d / 45.0, 1.0, 2.6)   # far goals get a fatter shaft so it still reads as a landmark
		b.shaft.scale = Vector3(wide, maxf(0.02, e), wide)
		b.shaft.position.y = 17.0 * maxf(0.02, e)
		b.gem.position.y = 3.2 + 0.25 * sin(t * 2.2 + i) + 1.0 * e
		b.gem.rotation.y = t * 1.6
		b.gem.scale = Vector3.ONE * (0.6 + 0.4 * e) * (1.0 + clampf(d / 60.0, 0.0, 1.5))
		var pulse := fposmod(t * 0.7 + i * 0.3, 1.0)
		b.ring.scale = Vector3.ONE * (0.7 + pulse * 0.6)
		b.root.scale = Vector3.ONE * minf(1.0, b.a * 1.5 + 0.05)
	_idle(dt, p, gs)
	_rows(dt)

## light the painted chevron rows (areas/zz_wayfind.gd) that lead to the current goal
## a goal that is a switch to throw (its beacon stands on the switch)
func _on_switch(g: Vector3) -> bool:
	var st = Game.story
	if st == null or not "switches" in st: return false
	for sw in st.switches: if is_instance_valid(sw) and (sw as Node3D).global_position.distance_to(g) < 1.5: return true
	return false

func _rows(dt: float) -> void:
	var rows: Array = Game.level.get_meta("wayfind_rows", []) if Game.level else []
	if rows.is_empty(): return
	var st = Game.story
	var zid: String = st.current_id() if st and st.has_method("current_id") else ""
	var travelling: bool = st != null and not st.active
	for r in rows:
		var want := 1.0 if travelling and (r.zones as Array).has(zid) else 0.0
		if absf(r.lit - want) < 0.001: continue
		r.lit = move_toward(r.lit, want, dt * 1.2)
		r.mat.set_shader_parameter("lit", r.lit)

func _back_out(u: float) -> float:
	var c := 1.7
	var x := u - 1.0
	return 1.0 + (c + 1.0) * x * x * x + c * x * x

func _light_up(gs: Array, p: Vector3) -> void:
	var far := false
	for g in gs: if (g as Vector3).distance_to(p) > NEAR * 2.0: far = true
	if not far: return
	for b in beacons: b.grow = 0.0
	Snd.play("checkpoint", -17, 0.02, 0.5, 1.45)

# ---------------------------------------------------------------- idle: Dodger glance + HUD marker gate
func _idle(dt: float, p: Vector3, gs: Array) -> void:
	var pl := Game.player
	var still: bool = Vector2(pl.velocity.x, pl.velocity.z).length() < 0.6 and pl.get("grounded") == true
	idle_t = idle_t + dt if still and not Game.input_locked else 0.0
	var w = target()
	if w == null:
		stall_t = 0.0; best_d = INF; hud_latch = false; glance = move_toward(glance, 0.0, dt * 3.0); return
	var wp: Vector3 = w
	var d := p.distance_to(wp)
	if preload("res://scripts/level/lost279/lost279.gd").idle(self, dt, p, wp, d): _glance(dt, wp, d); return     # lost279: wrong-way marker, Dodger points when lost on the move, held at finds
	if d < best_d - 4.0 or d < NEAR: best_d = d; stall_t = 0.0
	else: stall_t += dt
	if not hud_latch and (idle_t > IDLE_HUD or stall_t > STALL_HUD):
		hud_latch = true; latch_d = d
	elif hud_latch and (d < latch_d - 15.0 or d < NEAR):
		hud_latch = false; stall_t = 0.0; best_d = d
	_glance(dt, wp, d)

func _glance(dt: float, wp: Vector3, d: float) -> void:
	glance = move_toward(glance, 1.0 if idle_t > IDLE_GLANCE and d > 14.0 and not preload("res://scripts/level/afk301/afk301.gd").glance_rest() else 0.0, dt * (1.2 if idle_t > IDLE_GLANCE else 4.0))
	if glance <= 0.001: return
	var dg: Node = Game.main.get_node_or_null("Dodger")
	if dg == null or dg.get("state") != "follow" or dg.get("zip_t") > 0.0: return
	var drone: Node3D = dg.drone
	if drone == null or not drone.is_inside_tree(): return
	var to := wp - drone.global_position
	var yaw := atan2(to.x, to.z)
	# turn to it, drift a little that way and bob: "over there!" (dodger.gd eases him back once Vesk moves)
	drone.rotation.y = lerp_angle(drone.rotation.y, yaw, glance * (1.0 - exp(-10.0 * dt)))
	var flat := Vector3(to.x, 0, to.z).normalized()
	var bob := maxf(0.0, sin(t * 5.0)) * 0.25
	drone.global_position += (flat * 2.0 + Vector3(0, bob, 0)) * glance * dt
	drone.tilt.x = lerpf(drone.tilt.x, 0.35 * maxf(0.0, sin(t * 5.0)), glance)

# ---------------------------------------------------------------- headless audit
## --wayfind-audit: for each leg of the story path (from where the last goal ends to the next goal, via the
## way-ins), how far it is, how much it climbs, whether the goal can be seen (raycast from eye and from a
## camera height, against collision only: props without colliders do not block), the lowest part of a beacon
## shaft that would be visible, and how much of the straight line has a floor under it.
func _audit() -> void:
	for i in 4:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var L: Node3D = Game.level
	var zs: Array = L.zones
	var space := L.get_world_3d().direct_space_state
	var ex: Array = [Game.player.get_rid()] if Game.player else []
	var from: Vector3 = L.start_pos
	var weak := 0
	print("[wayfind-audit] leg  zone             dist  climb  ground  beacon  floor  verdict")
	for i in zs.size():
		var z: Dictionary = zs[i]
		var pts: Array = []
		if not off: pts.append_array(VIA.get(z.id, []))
		var kind: String = z.get("kind", "")
		if kind == "activate" and not z.get("switches", []).is_empty():
			for s in z.switches: pts.append(s.pos)
		else:
			pts.append(_zone_goal(z))
		for to in pts:
			var m := _measure(space, ex, from, to)
			var verdict := "ok"
			var why := []
			var notes := []
			var beacons := not off
			if m.dist > 6.0:
				if beacons and m.beacon < 0.0: why.append("beacon hidden")
				elif not beacons and not m.ground: why.append("goal hidden")
				if m.dist > 70.0: why.append("long")
				if absf(m.climb) > 7.0: notes.append("big climb" if m.climb > 0 else "big drop")
				if m.floor < 0.6: notes.append("gappy line (a move)")
			if not m.on_floor: why.append("no floor at goal %s" % to)
			if not why.is_empty(): verdict = "WEAK: " + ", ".join(why); weak += 1
			if not notes.is_empty(): verdict += " (" + ", ".join(notes) + ")"
			print("[wayfind-audit] %2d   %-15s %5.0f %6.1f  %-6s  %-6s  %4d%%  %s" % [i, z.id, m.dist, m.climb,
				"yes" if m.ground else "no", ("%dm" % int(m.beacon)) if m.beacon >= 0.0 else "none", int(m.floor * 100.0), verdict])
			from = to
		if kind == "activate" and not z.get("switches", []).is_empty(): from = z.switches[-1].pos
	print("[wayfind-audit] %d weak legs; beacons %s; interactables: %d hooks, %d rails, %d bounce pads, %d movers" % [weak,
		"off" if off else "on", L.hooks.size(), L.rails.size(), L.bouncers.size(), L.movers.size()])
	var cues: Node = L.get_node_or_null("WayfindCues")
	if cues:
		var bad := []
		for c in cues.get("snap"): if c.has_meta("no_floor"): bad.append(c.global_position)
		print("[wayfind-audit] chevrons %d, off the floor: %s" % [cues.get("snap").size(), bad])
	if _args.has("--wayfind-dump"):
		for m in L.movers: print("[wayfind-audit] mover %s %s -> %s" % [m.id, m.body.get_parent().to_global(m.a), m.body.get_parent().to_global(m.b)])
		for h in L.hooks: print("[wayfind-audit] hook %s" % h.global_position)
		for r in L.rails: print("[wayfind-audit] rail %s -> %s" % [r.path.global_transform * r.curve.get_point_position(0), r.path.global_transform * r.curve.get_point_position(r.curve.point_count - 1)])
		for z in zs: print("[wayfind-audit] zone %s rect %s y %s" % [z.id, z.rect, z.get("y", 0.0)])
	get_tree().quit()

func _ray(space: PhysicsDirectSpaceState3D, ex: Array, a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	q.exclude = ex
	var h := space.intersect_ray(q)
	return h.is_empty() or (h.position as Vector3).distance_to(b) < 1.5

func _measure(space: PhysicsDirectSpaceState3D, ex: Array, from: Vector3, to: Vector3) -> Dictionary:
	var eye := from + Vector3(0, 1.7, 0)
	var cam := from + Vector3(0, 4.0, 0)
	var ground := _ray(space, ex, eye, to + Vector3(0, 1.2, 0)) or _ray(space, ex, cam, to + Vector3(0, 1.2, 0))
	var beacon := -1.0
	for h in [2.0, 5.0, 10.0, 16.0, 24.0, 32.0]:
		if _ray(space, ex, eye, to + Vector3(0, h, 0)) or _ray(space, ex, cam, to + Vector3(0, h, 0)): beacon = h; break
	var flat := Vector2(to.x - from.x, to.z - from.z)
	var n := maxi(1, int(flat.length() / 2.0))
	var hits := 0
	for k in n:
		var u := (k + 0.5) / n
		var p := from.lerp(to, u)
		var top := maxf(from.y, to.y) + 3.0
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, minf(from.y, to.y) - 12.0, p.z), 1)
		q.exclude = ex
		if not space.intersect_ray(q).is_empty(): hits += 1
	var fq := PhysicsRayQueryParameters3D.create(to + Vector3(0, 2.0, 0), to - Vector3(0, 2.5, 0), 1)
	fq.exclude = ex
	var on_floor := not space.intersect_ray(fq).is_empty()
	return { on_floor = on_floor, dist = from.distance_to(to), climb = to.y - from.y, ground = ground, beacon = beacon, floor = float(hits) / n }

# ---------------------------------------------------------------- screenshots
## --wayfind-shot=<png> --wayfind-spot=<name> (with --story-from=<zone> --no-cutscenes): stands Vesk at the
## spot facing the look point, waits, saves the frame and quits. Final world coordinates.
## name: [player position, camera position, camera look-at]
const SPOTS := {
	pierc = [Vector3(99.0, 6.1, -43.0), Vector3(104.0, 10.5, -47.0), Vector3(86.0, 6.0, -37.0)],
	plaza_west = [Vector3(8.0, 0.1, 26.0), Vector3(14.0, 7.0, 24.0), Vector3(-20.0, 3.0, 32.0)],
	dish = [Vector3(20.0, 20.1, -43.5), Vector3(22.0, 25.0, -38.0), Vector3(10.0, 4.0, -95.0)],
	promenade = [Vector3(-53.0, 8.9, -20.0), Vector3(-47.0, 15.0, -12.0), Vector3(-50.0, 10.0, -40.0)],
	turbines = [Vector3(62.0, 0.1, 34.0), Vector3(58.0, 24.0, 62.0), Vector3(86.0, 3.0, -12.0)],
	terrace = [Vector3(-62.0, 0.1, 40.0), Vector3(-58.0, 6.0, 46.0), Vector3(-82.0, 3.0, 8.0)],
	debug = [Vector3(99.0, 6.1, -43.0), Vector3(70.0, 14.0, -20.0), Vector3(87.5, 10.0, -38.0)],
	dodger = [Vector3(-62.0, 0.1, 40.0), Vector3(-63.5, 2.6, 37.0), Vector3(-61.5, 2.0, 40.5)],
	deck = [Vector3(20.0, 20.1, -45.0), Vector3(27.5, 27.0, -38.5), Vector3(19.0, 20.0, -49.0)],
	pierb = [Vector3(84.0, 4.1, 0.0), Vector3(78.0, 11.0, 9.0), Vector3(90.0, 4.0, -8.0)],
	breaker = [Vector3(71.5, 0.1, 37.0), Vector3(79.0, 8.5, 33.0), Vector3(73.0, 0.0, 40.0)],
}

func _shot(path: String) -> void:
	var spot := "pierc"
	for a in _args: if a.begins_with("--wayfind-spot="): spot = a.substr(15)
	var s: Array = SPOTS.get(spot, SPOTS.pierc)
	var pos: Vector3 = s[0]
	var cam := Camera3D.new(); cam.fov = 60; Game.main.add_child(cam)
	for i in 30:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 80:
		var pl := Game.player
		if i < 5: pl.global_position = pos; pl.velocity = Vector3.ZERO
		if i == 6: via_i = 0
		if spot != "dodger": idle_t = 0.0
		cam.current = true; cam.global_position = s[1]; cam.look_at(s[2])
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for b in beacons: print("[wayfind] beacon vis=%s a=%.2f at %s" % [b.root.visible, b.a, b.pos])
	print("[wayfind] goals %s idle %.1f glance %.2f hud %s" % [goals(), idle_t, glance, hud_latch])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[wayfind] saved ", path)
	get_tree().quit()
