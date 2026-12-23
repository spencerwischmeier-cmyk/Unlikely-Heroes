extends RefCounted
## hitsurf381 (`--no-hitsurf381` = off): shots hitting the world look and sound like what they hit (level 1, on top of
## impactfx336). Hooks: weapon_feel.impact() (wrap for the logger, surf, play, mark) and combat's weapon-coloured world-hit
## sparks (spark_n). See /mnt/project-files/manager/hitsurf381/report.md.
const S204 := preload("res://scripts/level/step204/step204.gd")
const I336 := preload("res://scripts/level/impactfx336/impactfx336.gd")
const I830 := preload("res://scripts/level/i830/i830.gd")
const I831 := preload("res://scripts/level/i831/i831.gd")
const I1084 := preload("res://scripts/level/i1084/i1084.gd")
const X496 := preload("res://scripts/level/fx496/fx496.gd")
const I656 := preload("res://scripts/level/i656/i656_rec.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-hitsurf381")
static var stats := { glass = 0, plain = 0, soft_sparks = 0, mark_glow = 0, mark_sign = 0, mark_curve = 0, mark_curve_half = 0, mark_moved = 0 }

const GLOW := 1
const GLASS := 2
const SIGN := 4

# ---------------------------------------------------------------- hit-point index (flags + a class for unknown looks)
const CELL := 4.0
static var _grid := {}
static var ready := false
static var _level: Object = null

static func index_slices(n: Node) -> void:
	_grid.clear(); ready = false; _level = Game.level
	var found: Variant = await preload("res://scripts/level/load501/load501.gd").walk(Game.level, _look, n)
	if found == null: return
	var all: Array = found
	if preload("res://scripts/level/load498/load498.gd").ON and not await preload("res://scripts/level/o838/o838.gd").frame(n): return
	var k := 0
	var ts := Time.get_ticks_usec()
	for gi in all:
		k += 1
		if not is_instance_valid(gi): continue
		var mi := gi as MeshInstance3D
		var bb: AABB = mi.global_transform * mi.get_aabb()
		if bb.size.length() < 0.05 or bb.size.length() > 300.0: continue
		var fl := flags_of(mi, bb)
		var cl := class_of(mi)
		var a := Vector2i(floori(bb.position.x / CELL), floori(bb.position.z / CELL))
		var b := Vector2i(floori(bb.end.x / CELL), floori(bb.end.z / CELL))
		if (b.x - a.x + 1) * (b.y - a.y + 1) > 400: continue
		# colliders sit a few cm off their meshes: grow 15 cm, but only 4 cm round small things (a lamp globe or a bottle must
		# not take the hits on the floor or wall next to it)
		var e := [bb.grow(0.15 if bb.size.length() >= 1.5 else 0.04), bb.size.x * bb.size.y * bb.size.z, fl, cl, bb.position.y]
		for x in range(a.x, b.x + 1):
			for z in range(a.y, b.y + 1):
				var key := Vector2i(x, z)
				if not _grid.has(key): _grid[key] = []
				(_grid[key] as Array).append(e)
		if preload("res://scripts/level/load498/load498.gd").due(ts, k % 800 == 0):
			if not await preload("res://scripts/level/o838/o838.gd").frame(n): return
			ts = Time.get_ticks_usec()
	ready = true
	print("[hitsurf381] index %d meshes, %d cells" % [all.size(), _grid.size()])

static func _look(n: Node) -> int:
	if n.is_in_group("targets"): return 0
	return 2 if n is MeshInstance3D and (n as MeshInstance3D).mesh and (n as MeshInstance3D).visible \
			and (n as MeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY else 1   # (pop222 shadow stand-ins are unseen)

## the smallest indexed box around p whose side is near p: [flags, class] ([0, ""] = none)
static func _at(p: Vector3, n := Vector3.ZERO) -> Array:
	if not ready or _level != Game.level: return [0, ""]
	var best := [0, ""]; var bv := INF
	for e in _grid.get(Vector2i(floori(p.x / CELL), floori(p.z / CELL)), []):
		if float(e[1]) >= bv or not beside(e, p, n): continue
		bv = e[1]; best = [e[2], e[3]]
	return best

## is p in this entry's box, near one of its sides
static func beside(e: Array, p: Vector3, n: Vector3) -> bool:
	var bb: AABB = e[0]
	if not bb.has_point(p) or n.y > 0.7 and p.y < float(e[4]) + 0.06: return false     # the floor under a thing is not the thing
	return minf(minf(minf(p.x - bb.position.x, bb.end.x - p.x), minf(p.y - bb.position.y, bb.end.y - p.y)), minf(p.z - bb.position.z, bb.end.z - p.z)) <= 0.35

static func flags_at(p: Vector3, n := Vector3.ZERO) -> int:
	return int(_at(p, n)[0])

static func class_at(p: Vector3, n := Vector3.ZERO) -> String:
	return String(_at(p, n)[1])

static func flags_of(mi: MeshInstance3D, bb: AABB) -> int:
	var m: Material = S204._mat(mi)
	var f := 0
	var g := glow_of(m)
	if g > 0.3: f |= GLOW
	if _glassy(mi, m, bb, g): f |= GLASS
	var p: Node = mi
	for i in 3:
		if p == null or p == Game.level: break
		var nm := String(p.name).to_lower()
		if nm.contains("sign") or nm.contains("poster") or nm.contains("billboard"): f |= SIGN; break
		p = p.get_parent()
	return f

## [albedo colour, metallic, roughness] of a material (shader materials: their colour / metallic / roughness uniforms); [] = unknown
static func look_of(m: Material) -> Array:
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		return [preload("res://scripts/level/g750/g750.gd").tint(b), b.metallic, b.roughness]
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		var sm := m as ShaderMaterial
		var col = null; var met := 0.0; var rough := 0.8
		for u in sm.shader.get_shader_uniform_list():
			var nm: String = String(u.name).to_lower()
			var v = sm.get_shader_parameter(u.name)
			if v is Color and col == null and (nm.contains("albedo") or nm.contains("color") or nm.contains("colour") or nm.contains("tint") or nm.contains("base") or nm.contains("paint")): col = v
			elif (v is float or v is int) and nm.contains("metal"): met = float(v)
			elif (v is float or v is int) and nm.contains("rough"): rough = float(v)
		if col != null: return [col, met, rough]
	return []

static func glow_of(m: Material) -> float:
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		if b.emission_enabled:
			var e := b.emission * b.emission_energy_multiplier
			return maxf(e.r, maxf(e.g, e.b))
		return 0.0
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		var sm := m as ShaderMaterial
		if not sm.shader.code.contains("EMISSION"): return 0.0
		var g := 0.0
		for k in ["emission_energy", "glow", "emission_strength", "energy", "emit"]:
			var v = sm.get_shader_parameter(k)
			if v is float or v is int: g = maxf(g, float(v))
		return g
	return 0.0

## glass: named so (the mesh or two parents up), a small glowing globe (a lamp's glass), or a clear glossy solid that
## stands up (flat clear pieces are puddles and oil: water351 / the floor answer them)
static func _glassy(mi: MeshInstance3D, m: Material, bb: AABB, g: float) -> bool:
	if bb.size.y < 0.06: return false
	var nm := (String(mi.name) + " " + String(mi.mesh.resource_name)).to_lower()
	var p := mi.get_parent()
	for i in 2:
		if p == null or p == Game.level: break
		nm += " " + String(p.name).to_lower()
		p = p.get_parent()
	if nm.contains("glass") or nm.contains("window") or nm.contains("bottle"): return true
	if g > 0.3 and (mi.mesh is SphereMesh or mi.mesh is CapsuleMesh) and bb.size.length() < 1.0: return true
	var lk := look_of(m)
	if g > 0.05 and not lk.is_empty() and float(lk[2]) < 0.3 and float(lk[1]) < 0.5 and bb.size.length() < 0.6: return true   # a lit glossy bottle / jar
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and b.albedo_color.a < 0.85 and b.albedo_texture == null \
				and b.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and b.roughness < 0.3: return true
	return false

## a class for looks impactfx336 does not know (plain / painted boxes); "" = no opinion
## react44's props by their kind (React_<kind> roots)
const REACT := { can_red = "metal", can_blue = "metal", bucket = "metal", bucket_o = "metal", crate_g = "wood", crate = "wood",
	cone = "rubber", scrap = "scrap", pipe = "metal", gear = "metal", bottle = "glass", shrub = "foliage", tuft = "foliage",
	lamp = "metal", bell = "metal", banner = "cloth", sheet = "metal", drum = "metal", vending = "metal" }

static func class_of(mi: MeshInstance3D) -> String:
	if I336.of_mesh(mi) != "": return ""
	var p: Node = mi
	for i in 3:
		if p == null or p == Game.level: break
		var nm := String(p.name)
		if nm.begins_with("React_"): return REACT.get(nm.substr(6), "")
		p = p.get_parent()
	var m: Material = S204._mat(mi)
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		# the junk retrofit kitbash shader as an inline copy (sway / wind patches): its own wood flag, like impactfx336's rule
		var wv = (m as ShaderMaterial).get_shader_parameter("wood")
		if (wv is float or wv is int) and (m as ShaderMaterial).get_shader_parameter("rust") != null: return "wood" if float(wv) > 0.5 else "metal"
	var lk := look_of(m)
	if lk.is_empty(): return ""
	var met: float = lk[1]; var rough: float = lk[2]
	if met >= 0.5 or glow_of(m) > 0.3: return "" if met < 0.5 else "metal"
	var c: Color = lk[0]
	var h := c.h; var sa := c.s; var v := c.v
	# a brown, unpainted-looking piece: wood (planks, crates, posts)
	if h >= 0.04 and h <= 0.12 and sa >= 0.3 and sa <= 0.8 and v >= 0.2 and v <= 0.62 and met < 0.3: return "wood"
	# Mats.paint (painted steel: a little metallic under the clear coat)
	if met >= 0.15 and S204._key(m) == "tex:paint": return "metal"
	# small, strongly coloured round things (fruit, pumpkins, balls on stalls): soft and organic
	if mi.mesh is SphereMesh and sa > 0.6 and met < 0.15 and (mi.global_transform * mi.get_aabb()).size.length() < 1.0: return "foliage"
	# a glossy coat (rough < 0.5) that isn't wood: painted metal
	if rough < 0.5: return "metal"
	# plaster, stucco, light stone, terracotta brick: stone
	if rough >= 0.7 and ((sa < 0.18 and v > 0.7) or (h <= 0.07 and sa >= 0.4 and sa <= 0.75 and v >= 0.55 and v <= 0.85)): return "stone"
	# round green clumps: foliage
	if h >= 0.22 and h <= 0.45 and sa > 0.3 and not (mi.mesh is BoxMesh): return "foliage"
	return ""

# ---------------------------------------------------------------- answers
## the surface weapon_feel uses: `now` is impactfx336's (or the old rule's) answer
static func surf(col: Object, p: Vector3, now: String, n := Vector3.ZERO) -> String:
	last_surf = now; _ls_pos = p; _ls_f = Engine.get_physics_frames()
	if not ON: return now
	var fl830 := I830.floor_at(col, p, n)      # i830: a floor answers as it steps, not as the nearest joined steel
	if fl830 != "": last_surf = fl830; return fl830
	var d831 := I831.at(col, p, n)                    # i831: a wall or prop answers as the piece drawn there
	if d831 != "": last_surf = d831; return d831
	var a := _at(p, n)
	if int(a[0]) & GLASS: stats.glass += 1; last_surf = "glass"; return "glass"
	var own := I656.made_of(p, n)      # i798: crates, barrels, carts, goods: as they are drawn
	if own != "": last_surf = own; return own
	if I336.at(p) == "" and I336.surface(col) == "":
		var c: String = a[1]
		if c == "": c = _own_class(col)     # the hit point missed the small boxes (a prop's collider sits cm off its mesh)
		if c != "":
			stats.plain += 1; last_surf = c
			return c
	return now

static var _own := {}
## the class of the collider's own meshes (impactfx336.own_meshes), cached per collider
static func _own_class(col: Object) -> String:
	if not (col is Node): return ""
	var id := col.get_instance_id()
	if _own.has(id): return _own[id]
	var c := ""
	for gi in I336.own_meshes(col as Node):
		if is_instance_valid(gi) and gi is MeshInstance3D:
			c = class_of(gi)
			if c != "": break
	if _own.size() > 1024: _own.clear()
	_own[id] = c
	return c

static var _ls_pos := Vector3.ZERO
static var _ls_f := -1
const SOFT := ["foliage", "cloth", "grass", "glass"]

## combat's weapon-coloured spark spray after a world hit: one spark (the bolt's own flash stays) on soft things
static func spark_n(n: int, pos: Vector3) -> int:
	if not ON or _ls_f != Engine.get_physics_frames() or pos.distance_to(_ls_pos) > 0.01: return n     # (a bot, not the world)
	if not (last_surf in SOFT): return X496.spray(n, last_surf)   # fx496: just a touch, the surface throws its own
	stats.soft_sparks += 1
	return 1

## the answers hitsurf381 plays itself; false = impactfx336 / weapon_feel play theirs
static func play(pos: Vector3, n: Vector3, s: String, kind: String) -> bool:
	if X496.play(pos, n, s, kind): return true   # fx496: bits, dust and a mark per surface (PC)
	if not ON: return false
	var pel := kind == "pellet"
	match s:
		"glass":
			FX.hit_sparks(pos, -n, Color(0.85, 0.95, 1.0), 2 if pel else 4)
			Snd.at("mk_lantern_clink", pos, -12 if pel else -7, 0.12, 0.06)
		_:
			return false
	return true

## the depth spread and the lowest normal agreement of a mark's 4 corners (a flat surface: 0, 1)
static func curve_err(space: PhysicsDirectSpaceState3D, p: Vector3, n: Vector3, size: float) -> Vector2:
	var up := Vector3.UP if absf(n.y) < 0.95 else Vector3.FORWARD
	var t1 := n.cross(up).normalized(); var t2 := n.cross(t1).normalized()
	var lo := 9.0; var hi := -9.0; var dmin := 1.0
	for o in [t1 + t2, t1 - t2, -t1 + t2, -t1 - t2]:
		var a: Vector3 = p + o * size * 0.5 * 0.7071 + n * 0.15
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a - n * 0.3))
		if h.is_empty(): return Vector2(9, -1)
		var dd: float = (a - (h.position as Vector3)).dot(n) - 0.15
		lo = minf(lo, dd); hi = maxf(hi, dd)
		dmin = minf(dmin, (h.normal as Vector3).dot(n))
	return Vector2(hi - lo, dmin)

## the scorch-mark size to use (msz from impactfx336's edge fit); 0 = none
static func mark(col: Object, p: Vector3, n: Vector3, s: String, msz: float, space: PhysicsDirectSpaceState3D) -> float:
	if msz <= 0.0: return msz
	if not ON: _watch(col, p); return msz
	if s == "glass":
		var cg := curve_err(space, p, n, msz)
		if cg.x <= 0.04 and cg.y >= 0.9 and not (flags_at(p, n) & SIGN): X496.mark(col, p, n, s, msz)   # fx496: cracks, on a flat pane
		return 0.0
	if I830.on_grate(p): return 0.0      # i830: half of it would lie on air
	var fl := I1084.flags(flags_at(p, n), p, n)      # i1084: the glow of what is drawn at the hit, not of a box as wide as an area
	if fl & GLOW: stats.mark_glow += 1; return 0.0
	if fl & SIGN: stats.mark_sign += 1; return 0.0
	# on a curve (pipes, tanks, globes) a flat mark floats off or cuts in: half size, else none
	var ce := curve_err(space, p, n, msz)
	if ce.x > 0.04 or ce.y < 0.9:
		var ce2 := curve_err(space, p, n, msz * 0.5)
		if ce2.x > 0.04 or ce2.y < 0.9: stats.mark_curve += 1; return 0.0
		stats.mark_curve_half += 1; msz *= 0.5
	if X496.mark(col, p, n, s, msz): return 0.0   # fx496: this surface's own mark
	_watch(col, p)
	return msz

# ---------------------------------------------------------------- marks on things that move
static var tracker: Node = null
static var _marks: Array = []      # [mark node, collider, its transform then, the mark's spot]
static var _mt := 0.0

## the mark weapon_feel is about to place (its next slot) sits on col: hide it if col moves
static func _watch(col: Object, p: Vector3) -> void:
	if tracker == null or not (col is Node3D): return
	var feel: Node = Game.combat.feel if Game.combat else null
	if feel == null: return
	var mn: Node3D = feel.marks[feel.mark_i].node
	for e in _marks:
		if e[0] == mn: _marks.erase(e); break
	_marks.append([mn, col, (col as Node3D).global_transform, p])

static func step_marks(dt: float) -> void:
	_mt += dt
	if _mt < 0.1 or _marks.is_empty(): return
	_mt = 0.0
	for i in range(_marks.size() - 1, -1, -1):
		var e: Array = _marks[i]
		# soak495: the test comes before the typed assign. After a Quit to Title the old scene's marks are freed, and assigning
		# one to a Node3D stopped this loop there every time, so no mark was ever let go or hidden again in that session
		if not is_instance_valid(e[0]): _marks.remove_at(i); continue
		var mn: Node3D = e[0]
		if not mn.visible or not is_instance_valid(e[1]) or mn.global_position.distance_to(e[3]) > 0.2:
			_marks.remove_at(i); continue
		var a: Transform3D = e[2]; var b: Transform3D = (e[1] as Node3D).global_transform
		if a.origin.distance_to(b.origin) > 0.02 or (a.basis.x - b.basis.x).length() > 0.01 or (a.basis.z - b.basis.z).length() > 0.01:
			stats.mark_moved += 1
			if ON: mn.visible = false
			_marks.remove_at(i)

# ---------------------------------------------------------------- logger (probe / --hitsurf381-log)
static var LOG := false
static var log_rows: PackedStringArray = []
static var cur_tag := "-"
static var _in := false

static func wrap(feel: Node, pos: Vector3, normal: Vector3, col: Object, wpn: String, kind: String, lv: int) -> bool:
	if not LOG or _in: return false
	wrap_call(func(): feel.impact(pos, normal, col, wpn, kind, lv), pos, normal, col, wpn, kind)
	return true

static var _snap := {}
static var _snap_f := -1
static var _pend: Array = []

static func wrap_call(f: Callable, pos: Vector3, normal: Vector3, col: Object, wpn: String, kind: String) -> void:
	_in = true
	var fr := Engine.get_process_frames()
	if _snap_f != fr:
		_snap = _fx_state(); _snap_f = fr
		Engine.get_main_loop().process_frame.connect(_flush, CONNECT_ONE_SHOT)
	var snd: Dictionary = Snd.last.duplicate()
	var feel: Node = Game.combat.feel if Game.combat else null
	var mi: int = feel.mark_i if feel else 0
	var m6: int = X496.stats.marks
	last_surf = ""
	f.call()
	var played: Array = []
	for k in Snd.last:
		if float(Snd.last[k]) != float(snd.get(k, -99.0)): played.append(k)
	var msz := 0.0
	if feel and feel.mark_i != mi: msz = float(feel.marks[mi].size)
	if X496.stats.marks != m6: msz = X496.last   # fx496: its own ring of marks
	_pend.append({ pos = pos, n = normal, wpn = wpn, kind = kind, s = last_surf, snd = played, mark = msz, fx = [], tag = cur_tag,
		col = (col as Node).name if col is Node else "-" })
	_in = false

static var last_surf := ""

static func _fx_state() -> Dictionary:
	var d := {}
	for c in FX.get_children():
		if c is CPUParticles3D and (c as CPUParticles3D).visible: d[c.get_instance_id()] = true
	return d

static func _flush() -> void:
	var space: PhysicsDirectSpaceState3D = (Game.level as Node3D).get_world_3d().direct_space_state if Game.level else null
	for c in FX.get_children():
		if not (c is CPUParticles3D) or not (c as CPUParticles3D).visible or _snap.has(c.get_instance_id()): continue
		var cp := c as CPUParticles3D
		var best = null; var bd := 0.6
		for e in _pend:
			var d := cp.global_position.distance_to(e.pos)
			if d < bd: bd = d; best = e
		if best == null: continue
		var kind := "spark" if cp.mesh == FX._spark_mesh else ("smoke" if cp.mesh == FX._smoke_mesh else ("fire" if cp.mesh == FX._fire_mesh else "other"))
		var col := "-"
		if cp.material_override is BaseMaterial3D: col = (cp.material_override as BaseMaterial3D).albedo_color.to_html(false)
		# where it spawns against the hit surface (cm along the normal), and whether 5 cm out from there is inside some body
		var off: float = (cp.global_position - (best.pos as Vector3)).dot(best.n)
		var ins := 0
		if space:
			var q := PhysicsPointQueryParameters3D.new(); q.position = cp.global_position + (best.n as Vector3) * 0.05; q.collision_mask = 1
			ins = space.intersect_point(q, 1).size()
		best.fx.append("%s:%s:%d:%d%s" % [kind, col, cp.amount, roundi(off * 100.0), ":IN" if ins > 0 else ""])
	for e in _pend:
		log_rows.append("%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%.2f\t%s" % [e.tag, e.wpn, e.kind, e.s, str(e.col), str((e.pos as Vector3).snapped(Vector3(0.01, 0.01, 0.01))),
			str((e.n as Vector3).snapped(Vector3(0.01, 0.01, 0.01))), ",".join(e.snd), e.mark, ",".join(e.fx)])
	_pend.clear()
