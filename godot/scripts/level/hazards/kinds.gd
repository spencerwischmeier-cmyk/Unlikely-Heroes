extends RefCounted
## The hazard pieces the fight spaces are dressed with (placed and run by scripts/systems/hazards.gd).
## Every piece is in the "targets" group (so a wrench swing, a bolt or a lobber blast sets it off) and in
## "crate" (so aim assist, seekers and damage numbers ignore it) and "hazard". The manager calls tick()
## while Vesk is near, with `fight` true while the piece's story fight is running, and reset() when a
## new wave rolls in.
##
##   VoltBarrel    shoot / wrench it: a fizzing fuse and a cyan ring on the floor (0.9 s), then a blast
##                 that flings and fries bots (and stings Vesk if he stays in the ring). Sets off its neighbours.
##   SteamVent     a floor grate that hisses, then blasts a column every few seconds in a fight (or at
##                 once when hit): bots on it are launched and dented; Vesk standing on it gets a big jump.
##   HangingCargo  a crate on a jib cable over a striped circle. Shoot it: it drops and flattens whatever
##                 is under it, then sits there as low cover until the next wave winches it back up.
##   MagnetCrane   hit the control box (or the magnet): it charges, then yanks every metal bot in range
##                 into one clanging heap under the magnet.
##   Cover         a low barrier that stops bot shots; bot shots and Vesk's hits chip it apart.
##   Sprinkler     the Roof Gardens' irrigation heads. Hit the valve (or wait for the timer in a fight):
##                 a spinning spray shorts out the bots around it (stunned, sparking, chipped).

const V499 := preload("res://scripts/level/vfix499/vfix499.gd")
const Look := preload("res://scripts/level/hazards/look.gd")
const U501 := preload("res://scripts/level/use501/use501.gd")   # use501: rounded edges and fittings (PC, `--no-use501`)
const Device := preload("res://scripts/device.gd")
const X129 := preload("res://scripts/level/fix129/fix129.gd")
const X135 := preload("res://scripts/level/fix135/fix135.gd")

## ------------------------------------------------------------------ base
class Hazard extends Node3D:
	var mgr: Node                 # systems/hazards.gd
	var zone_id := ""
	var theme := "junk"
	var dead := false             # true while it can't be set off (targets protocol)
	var floor_y := 0.0
	var gone_t := 0.0             # seconds spent used up (the manager restores pieces outside fights)
	var bodies: Array = []

	func setup(m: Node, zid: String, th: String) -> void:
		mgr = m; zone_id = zid; theme = th

	func _ready() -> void:
		floor_y = global_position.y
		_build()
		set_target(true)

	func _build() -> void:
		pass

	func center() -> Vector3:
		return global_position + Vector3(0, 0.5, 0)

	func damage(_amount: float, _point: Vector3, _dir: Vector3) -> bool:
		return false

	func tick(_dt: float, _fight: bool) -> void:
		pass

	func reset() -> void:
		pass

	func used_up() -> bool:
		return false

	func set_target(on: bool) -> void:
		dead = not on
		if on:
			add_to_group("targets"); add_to_group("crate"); add_to_group("hazard")
		else:
			remove_from_group("targets"); remove_from_group("crate")

	## a hit box: solid ones (layer 1) block Vesk, bots and bot shots; all are on the enemy layer (4) so
	## bolts register them (combat reads the "owner" meta)
	func body(size: Vector3, at: Vector3, solid: bool, host: Node3D = null) -> StaticBody3D:
		var sb := StaticBody3D.new()
		sb.collision_layer = (1 | 4) if solid else 4
		sb.collision_mask = 0
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size
		cs.shape = sh; sb.add_child(cs); sb.position = at
		sb.set_meta("owner", self); sb.set_meta("solid", solid)
		(host if host else self).add_child(sb)
		bodies.append(sb)
		return sb

	func bodies_on(on: bool) -> void:
		for b in bodies:
			if is_instance_valid(b): (b as StaticBody3D).collision_layer = (((1 | 4) if b.get_meta("solid") else 4) if on else 0)

	## somebody standing where a solid piece would reappear?
	func crowded(r: float) -> bool:
		var p := global_position
		if Game.player and Vector2(Game.player.global_position.x - p.x, Game.player.global_position.z - p.z).length() < r \
				and absf(Game.player.global_position.y - p.y) < 2.0: return true
		for b in get_tree().get_nodes_in_group("bots"):
			var bp: Vector3 = (b as Node3D).global_position
			if Vector2(bp.x - p.x, bp.z - p.z).length() < r and absf(bp.y - p.y) < 2.0: return true
		return false

	## bots near a point: [bot, horizontal distance] for every live, non-boss bot within r (and dy)
	func bots_near(at: Vector3, r: float, dy_max := 2.2) -> Array:
		var out := []
		for b in get_tree().get_nodes_in_group("bots"):
			if b.get("dead") or b.is_in_group("boss") or not b.has_method("center"): continue
			var c: Vector3 = b.center()
			var d := Vector2(c.x - at.x, c.z - at.z).length()
			if d < r and absf(c.y - at.y) < dy_max: out.append([b, d])
		return out

	func player_near(at: Vector3, r: float, dy_max := 2.0) -> bool:
		var p: Node3D = Game.player
		if p == null: return false
		var c := p.global_position + Vector3(0, 0.8, 0)
		return Vector2(c.x - at.x, c.z - at.z).length() < r and absf(c.y - at.y) < dy_max

	func pop_in() -> void:
		scale = Vector3(0.3, 0.3, 0.3)
		var tw := create_tween(); tw.tween_property(self, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		FX.puff(global_position + Vector3(0, 0.4, 0), Color(0.85, 0.82, 0.75))

## ------------------------------------------------------------------ volt barrel
class VoltBarrel extends Hazard:
	const R := 3.4             # blast radius
	const FUSE := 0.9
	var state := "idle"        # idle, fuse, gone
	var fuse := 0.0
	var spark_t := 0.0
	var model: Node3D
	var band: Array = []
	var band_mat: Material
	var hot_mat: Material
	var warn: Node3D

	const BODY := {"junk": "rust:#b4552f", "plaza": "paint:#3fa39a", "docks": "paint:#2f6fb8", "terrace": "paint:#c8463c", "yard": "paint:#e2b12c"}

	func _build() -> void:
		model = Node3D.new(); add_child(model)
		var bm: Material = Look.mat(BODY.get(theme, BODY.junk))
		band_mat = Look.mat("glow:#3fe6ff:3.5")
		hot_mat = Look.mat("glow:#e8fbff:9")
		Look.piece(model, Look.H523.drum() if Look.H523.ON else Look.cyl(0.38, 0.38, 0.92), bm, Vector3(0, 0.46, 0))
		Look.piece(model, Look.cyl(0.4, 0.4, 0.06), Look.mat("metal:#3a3f48"), Vector3(0, 0.04, 0))
		Look.piece(model, Look.cyl(0.4, 0.4, 0.06), Look.mat("metal:#3a3f48"), Vector3(0, 0.9, 0))
		for y in [0.3, 0.62]:
			band.append(Look.piece(model, Look.cyl(0.395, 0.395, 0.07), band_mat, Vector3(0, y, 0), false))
		# a lightning-bolt cap valve reads as "volts inside"
		Look.piece(model, Look.cyl(0.08, 0.1, 0.16), Look.mat("brass"), Vector3(0.14, 1.0, 0))
		band.append(Look.piece(model, Look.ball(0.07), band_mat, Vector3(0.14, 1.1, 0), false))
		body(Vector3(0.78, 0.95, 0.78), Vector3(0, 0.475, 0), true)

	func center() -> Vector3:
		return global_position + Vector3(0, 0.5, 0)

	func damage(_amount: float, _point: Vector3, _dir: Vector3) -> bool:
		if state == "idle": ignite(FUSE)
		return false

	func ignite(t: float) -> void:
		if state != "idle": return
		t = preload("res://scripts/level/hazard398/hazard398.gd").tell(self, t, R)     # hazard398: never a blink-short fuse with Vesk at the ring
		state = "fuse"; fuse = t
		set_target(false)
		warn = FX.warn_ring(global_position, R, t, Color(0.3, 0.9, 1.0))
		Snd.at(Snd.alt("hz_volt_fuse", "roller_fuse"), center(), -2, 0.1, 0.06)
		Snd.at("mast_spark", center(), -8, 0.1, 0.06)

	func tick(dt: float, _fight: bool) -> void:
		if state == "gone": gone_t += dt
		if state != "fuse": return
		fuse -= dt; spark_t -= dt
		var on := int(fuse * 18.0) % 2 == 0
		for b in band: (b as MeshInstance3D).material_override = hot_mat if on else band_mat
		var k := 1.0 - fuse / FUSE
		model.scale = Vector3(1.0 + 0.06 * k * sin(fuse * 60.0), 1.0 + 0.1 * k, 1.0 + 0.06 * k * cos(fuse * 60.0))
		if spark_t <= 0.0:
			spark_t = 0.09
			FX.sparks(global_position + Vector3(0.14, 1.12, 0), Color(0.5, 0.95, 1.0), 4, 3.0)
		if fuse <= 0.0: blast()

	func blast() -> void:
		state = "gone"; gone_t = 0.0
		if is_instance_valid(warn): warn.queue_free()
		model.visible = false; model.scale = Vector3.ONE
		for b in band: (b as MeshInstance3D).material_override = band_mat
		bodies_on(false)
		var c := center()
		FX.explosion(c, 1.1, [Look.mat(BODY.get(theme, BODY.junk))])
		FX.ring(global_position + Vector3(0, 0.1, 0), Color(0.35, 0.9, 1.0), 1.3)
		FX.sparks(c, Color(0.55, 0.95, 1.0), 24, 9.0)
		FX.shake(0.9)
		Snd.at(Snd.alt("hz_volt_blast", "explode_big"), c, 0, 0.1, 0.12)   # a chain of barrels doesn't stack blasts
		for e in bots_near(c, R):
			var b: Node3D = e[0]
			var f := clampf(1.0 - float(e[1]) / R, 0.0, 1.0)
			var out: Vector3 = b.global_position - global_position; out.y = 0
			out = out.normalized() if out.length() > 0.05 else Vector3.FORWARD
			mgr.hurt_bot(b, lerpf(2.5, 4.5, f), out, self)
			if not b.get("dead") and "velocity" in b: b.velocity += out * (5.0 + 4.0 * f) + Vector3(0, 4.0 + 3.0 * f, 0)
			FX.sparks(b.center(), Color(0.55, 0.95, 1.0), 8, 5.0)
		if preload("res://scripts/level/hazard398/hazard398.gd").hit(self, c, R, R - 0.6) and Game.combat: Game.combat.hurt_player(1, global_position)     # hazard398: the drawn ring, not through walls
		mgr.blast_wave(self, c, R + 0.4)

	func used_up() -> bool:
		return state == "gone"

	func reset() -> void:
		if state != "gone" or crowded(0.9): return
		state = "idle"; model.visible = true; bodies_on(true); set_target(true)
		pop_in()

## ------------------------------------------------------------------ steam vent
class SteamVent extends Hazard:
	const RAD := 1.3
	const POWER := 18.0
	var state := "idle"          # idle, hiss, blast
	var t := 0.0
	var next := 4.0
	var slots: Array = []
	var idle_mat: Material
	var warm_mat: Material
	var white_mat: Material
	var column: CPUParticles3D
	var pad := {}
	var launched := {}
	var puff_t := 0.0
	var water := false

	func _build() -> void:
		water = theme == "gardens"
		var frame_mat: Material = Look.mat("metal:#2f4a3c" if water else "metal:#33373e")
		Look.piece(self, U501.box(Vector3(1.9, 0.08, 1.9)), frame_mat, Vector3(0, 0.04, 0))
		idle_mat = Look.mat("glow:#3a7fb0:1.2" if water else "glow:#ff7a2a:1.0")
		warm_mat = Look.mat("glow:#7fd8ff:4" if water else "glow:#ffae3a:4")
		white_mat = Look.mat("glow:#f4fbff:8")
		for i in 4:
			slots.append(Look.piece(self, U501.box(Vector3(1.45, 0.03, 0.14)), idle_mat, Vector3(0, 0.085, -0.54 + i * 0.36), false))
		# hazard-striped rim so it reads as "something comes out of here"
		for s in [[Vector3(0, 0.05, 1.02), Vector3(2.1, 0.06, 0.16)], [Vector3(0, 0.05, -1.02), Vector3(2.1, 0.06, 0.16)],
				[Vector3(1.02, 0.05, 0), Vector3(0.16, 0.06, 1.9)], [Vector3(-1.02, 0.05, 0), Vector3(0.16, 0.06, 1.9)]]:
			Look.piece(self, U501.box(s[1]), Look.mat("hazard"), s[0] + Vector3(0, 0.004 if V499.ON else 0.0, 0), false)   # vfix499: its top was level with the frame's
		body(Vector3(1.6, 0.3, 1.6), Vector3(0, 0.15, 0), false)
		column = CPUParticles3D.new()
		column.mesh = Look.quad(); column.material_override = Look.mat("puff:#bfe6ff" if water else "puff:#f2f2f2")
		column.amount = Device.scale(26, 8); column.lifetime = 0.75; column.emitting = false
		column.local_coords = false
		column.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; column.emission_sphere_radius = 0.45
		column.direction = Vector3.UP; column.spread = 9.0
		column.initial_velocity_min = 9.0; column.initial_velocity_max = 13.0
		column.gravity = Vector3(0, -4.0 if water else 1.0, 0); column.damping_min = 2.0; column.damping_max = 4.0
		column.scale_amount_min = 0.9; column.scale_amount_max = 1.6; column.scale_amount_curve = Look.grow()
		column.color_ramp = Look.fade()
		if not water and not X129.off:
			column.material_override = X129.vent_mat(Look.mat("puff:#ece2d2"))    # fix129: a soft translucent plume, not an opaque white pillar
		if not water and not X135.off:     # fix135: denser and lighter: more, bigger soft off-white puffs
			column.material_override = X135.vent_mat(Look.mat("puff:#ece2d2"))
			column.amount = Device.scale(56, 10); column.lifetime = 0.95
			column.scale_amount_min = 1.3; column.scale_amount_max = 2.1
			column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF     # (the puff cards cast opaque round shadows on the grate: the "dark ball")
		column.position = Vector3(0, 0.2, 0)
		add_child(column)
		next = randf_range(2.5, 5.0)
		pad = { pos = global_position, power = POWER, node = Node3D.new(), squash = 0.0 }
		add_child(pad.node)

	func center() -> Vector3:
		return global_position + Vector3(0, 0.2, 0)

	func damage(_amount: float, _point: Vector3, _dir: Vector3) -> bool:
		if state == "idle" and t > 0.6: hiss(0.45)
		return false

	func hiss(dur: float) -> void:
		state = "hiss"; t = dur
		for s in slots: (s as MeshInstance3D).material_override = warm_mat
		Snd.at(Snd.alt("hz_vent_hiss" if not water else "hz_sprinkler_prime", "os_hiss" if not water else "fountain"), center(), -3, 0.12, 0.25)

	func tick(dt: float, fight: bool) -> void:
		match state:
			"idle":
				t += dt
				if fight:
					next -= dt
					if next <= 0.0: hiss(1.0)
			"hiss":
				t -= dt; puff_t -= dt
				if puff_t <= 0.0:
					puff_t = 0.14
					var wp := global_position + Vector3(randf_range(-0.5, 0.5), 0.2, randf_range(-0.5, 0.5))
					if water or X135.off: FX.puff(wp, Color(0.85, 0.92, 1.0))
					else: X135.wisp(wp)      # fix135: a light wisp (the grey puff read as a dark ball over the grate)
				if t <= 0.0: _blast_on()
			"blast":
				t -= dt
				_launch_step()
				if t <= 0.0: _blast_off()

	func _blast_on() -> void:
		state = "blast"; t = 0.8; launched.clear()
		for s in slots: (s as MeshInstance3D).material_override = white_mat
		column.emitting = true
		pad.pos = global_position + Vector3(0, 0.08, 0)
		if Game.level and not (pad in Game.level.bouncers): Game.level.bouncers.append(pad)
		Snd.at(Snd.alt("hz_vent_blast" if not water else "hz_geyser_blast", "welder_vent_steam" if not water else "gardens_waterfall"), center(), 0, 0.1, 0.25)
		Snd.at("terrace_updraft", center(), -8, 0.1, 0.25)
		FX.ring(global_position + Vector3(0, 0.1, 0), Color(0.8, 0.92, 1.0), 0.6)
		_launch_step()

	func _launch_step() -> void:
		for e in bots_near(global_position + Vector3(0, 0.6, 0), RAD, 1.6):
			var b: Node3D = e[0]
			var id := b.get_instance_id()
			if launched.has(id): continue
			launched[id] = true
			if "velocity" in b:
				var side: Vector3 = b.global_position - global_position; side.y = 0
				b.velocity = Vector3(side.x, 0, side.z) * 1.5 + Vector3(0, 12.0, 0)
			mgr.hurt_bot(b, 1.5, Vector3.UP, self)
			if "stun" in b: b.stun = maxf(float(b.stun), 0.9)
			if Game.combat: Game.combat.float_text(b.center() + Vector3(0, 0.8, 0), "WHOOSH!", Color(0.85, 0.95, 1.0), 40)

	func _blast_off() -> void:
		state = "idle"; t = 0.0; next = randf_range(4.5, 6.5)
		column.emitting = false
		for s in slots: (s as MeshInstance3D).material_override = idle_mat
		if Game.level: Game.level.bouncers.erase(pad)

	func reset() -> void:
		if state == "idle": next = randf_range(2.5, 4.5)

	func _exit_tree() -> void:
		if Game.level: Game.level.bouncers.erase(pad)

## ------------------------------------------------------------------ hanging cargo
class HangingCargo extends Hazard:
	const HANG := 4.3            # crate bottom above the floor
	const CRUSH := 1.9
	var state := "hang"          # hang, creak, fall, down, winch
	var t := 0.0
	var vy := 0.0
	var crate: Node3D
	var cable: MeshInstance3D
	var side := Vector3(-1, 0, 0) # where the jib post stands
	var crate_body: StaticBody3D
	var solid_body: StaticBody3D
	var arm_y := 6.4

	const CRATE := {"docks": ["paint:#e06a2a", "paint:#2f6fb8"], "plaza": ["wood:#c89a62", "cloth:#3fa39a"], "terrace": ["wood:#c89a62", "cloth:#c8463c"], "pylon": ["stone:#8f8b84", "hazard"]}

	func _build() -> void:
		var post_mat: Material = Look.mat("paint:#e2b12c" if theme == "docks" else "metal:#4a4f58")
		var post := side * 2.6
		Look.piece(self, U501.box(Vector3(0.32, arm_y, 0.32)), post_mat, post + Vector3(0, arm_y / 2, 0))
		Look.piece(self, U501.box(Vector3(0.9, 0.14, 0.9)), Look.mat("metal:#3a3f48"), post + Vector3(0, 0.07, 0))
		var arm := Look.piece(self, U501.box(Vector3(3.0, 0.24, 0.26)), post_mat, side * 1.25 + Vector3(0, arm_y, 0))
		arm.rotation.y = atan2(-side.z, side.x)
		Look.piece(self, U501.box(Vector3(0.3, 0.3, 0.3)), Look.mat("metal:#3a3f48"), Vector3(0, arm_y - 0.15, 0))
		body(Vector3(0.36, arm_y, 0.36), post + Vector3(0, arm_y / 2, 0), true)
		cable = Look.piece(self, Look.cyl(0.03, 0.03, 1.0, 6), Look.mat("metal:#20242a"), Vector3.ZERO, false)
		var cols: Array = CRATE.get(theme, CRATE.docks)
		crate = Node3D.new(); add_child(crate)
		Look.piece(crate, U501.box(Vector3(1.4, 1.2, 1.4)), Look.mat(cols[0]), Vector3(0, 0.6, 0))
		for x in [-0.72, 0.72]:
			Look.piece(crate, U501.box(Vector3(0.06, 1.24, 1.44)), Look.mat(cols[1]), Vector3(x, 0.6, 0))
		# the latch glows red: "shoot me"
		Look.piece(crate, U501.box(Vector3(0.36, 0.22, 0.36)), Look.mat("glow:#ff3a2a:4"), Vector3(0, 1.31, 0), false)
		U501.cargo(self, crate, cols[0], side, arm_y, "paint:#e2b12c" if theme == "docks" else "metal:#4a4f58")   # use501
		crate.position.y = HANG
		crate_body = body(Vector3(1.4, 1.4, 1.4), Vector3(0, 0.7, 0), false, crate)
		solid_body = StaticBody3D.new(); solid_body.collision_layer = 0; solid_body.collision_mask = 0
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3(1.4, 1.2, 1.4); cs.shape = sh
		solid_body.add_child(cs); solid_body.position = Vector3(0, 0.6, 0); add_child(solid_body)
		# the drop zone: a striped ring on the floor
		var ring := Look.piece(self, Look.torus(CRUSH - 0.22, CRUSH), Look.mat("hazard"), Vector3(0, 0.03, 0), false)
		ring.scale = Vector3(1, 0.06, 1)
		_cable()

	func _cable() -> void:
		var top := arm_y - 0.3; var bot := crate.position.y + 1.42
		var len := maxf(0.05, top - bot)
		cable.scale = Vector3(1, len, 1); cable.position = Vector3(0, bot + len / 2, 0)
		cable.visible = state != "fall" and state != "down"

	func center() -> Vector3:
		return global_position + Vector3(0, crate.position.y + 0.7, 0)

	func damage(_amount: float, _point: Vector3, _dir: Vector3) -> bool:
		if state != "hang": return false
		state = "creak"; t = 0.22
		set_target(false)
		Snd.at("docks_rope_creak", center(), 0, 0.1, 0.0)
		Snd.at(Snd.alt("hz_cargo_latch", "hook_latch"), center(), -1, 0.1, 0.05)
		FX.sparks(center() + Vector3(0, 0.7, 0), Color(1, 0.8, 0.4), 10, 4.0)
		return false

	func tick(dt: float, _fight: bool) -> void:
		match state:
			"creak":
				t -= dt
				crate.rotation.z = sin(t * 60.0) * 0.05
				if t <= 0.0:
					state = "fall"; vy = 0.0; crate.rotation.z = 0.0; _cable()
			"fall":
				vy -= 34.0 * dt
				crate.position.y = maxf(0.0, crate.position.y + vy * dt)
				if crate.position.y <= 0.0: _land()
			"down":
				gone_t += dt
				if solid_body.collision_layer == 0 and not crowded(1.1): solid_body.collision_layer = 1
			"winch":
				t += dt
				crate.position.y = lerpf(0.0, HANG, smoothstep(0.0, 1.0, t / 1.3))
				_cable()
				if t >= 1.3:
					state = "hang"; crate.position.y = HANG; set_target(true); _cable()

	func _land() -> void:
		state = "down"; gone_t = 0.0
		var c := global_position + Vector3(0, 0.3, 0)
		FX.dust(global_position, 14, 1.6); FX.ring(c, Color(1, 0.8, 0.45), 1.0)
		FX.shake(1.0)
		Snd.at(Snd.alt("hz_cargo_crash", "yard_crate_land"), c, 1, 0.08, 0.1); Snd.at("land_heavy", c, -2, 0.1, 0.1)
		for e in bots_near(c, CRUSH, 2.6):
			var b: Node3D = e[0]
			var out: Vector3 = b.global_position - global_position; out.y = 0
			mgr.hurt_bot(b, 6.0, out.normalized() if out.length() > 0.05 else Vector3.FORWARD, self)
			if Game.combat and b.get("dead"): Game.combat.float_text(b.center() + Vector3(0, 0.8, 0), "FLATTENED!", Color(1, 0.85, 0.4), 44)
		if preload("res://scripts/level/hazard398/hazard398.gd").hit(self, c, CRUSH, 1.2, 2.2, false) and Game.combat: Game.combat.hurt_player(1, global_position + Vector3(0.01, 0, 0))     # hazard398: the drop ring
		# whatever survived next to it gets shoved clear before it turns solid
		for e in bots_near(c, 1.3, 2.6):
			var b: Node3D = e[0]
			if "velocity" in b:
				var out: Vector3 = b.global_position - global_position; out.y = 0
				b.velocity += (out.normalized() if out.length() > 0.05 else Vector3.FORWARD) * 7.0
		mgr.blast_wave(self, c, CRUSH)

	func used_up() -> bool:
		return state == "down"

	func reset() -> void:
		if state != "down": return
		state = "winch"; t = 0.0
		solid_body.collision_layer = 0
		Snd.at(Snd.alt("hz_cargo_winch", "os_winch"), center(), -3, 0.1, 0.3)

## ------------------------------------------------------------------ magnet crane
class MagnetCrane extends Hazard:
	const PULL := 5.4
	const COOL := 7.0
	var state := "ready"         # ready, charge, pull, cool
	var t := 0.0
	var side := Vector3(0, 0, -1)
	var magnet: Node3D
	var face: MeshInstance3D
	var lamp: MeshInstance3D
	var pulled: Array = []
	var warn: Node3D
	var hum_t := 0.0

	func _build() -> void:
		var paint: Material = Look.mat("paint:#e2b12c")
		var post := side * 3.2
		Look.piece(self, U501.box(Vector3(0.45, 7.0, 0.45)), paint, post + Vector3(0, 3.5, 0))
		var arm := Look.piece(self, U501.box(Vector3(3.8, 0.34, 0.34)), paint, side * 1.5 + Vector3(0, 7.0, 0))
		arm.rotation.y = atan2(-side.z, side.x)
		for k in 3:
			var stripe := Look.piece(self, U501.box(Vector3(0.47, 0.3, 0.47)), Look.mat("hazard"), post + Vector3(0, 1.0 + k * 2.0, 0), false)
			stripe.rotation.y = 0.0
		body(Vector3(0.5, 7.0, 0.5), post + Vector3(0, 3.5, 0), true)
		# control box at the post's foot, facing the fight
		var cb := post - side * 0.6
		Look.piece(self, U501.box(Vector3(0.8, 1.1, 0.6)), Look.mat("metal:#3a3f48"), cb + Vector3(0, 0.55, 0))
		lamp = Look.piece(self, Look.ball(0.12), Look.mat("glow:#4cff6a:5"), cb + Vector3(0, 1.22, 0), false)
		var plate := Look.piece(self, U501.box(Vector3(0.5, 0.3, 0.05)), Look.mat("glow:#3fe6ff:2.5"), cb + Vector3(0, 0.72, 0) - side * 0.31, false)
		plate.rotation.y = atan2(side.x, side.z)
		body(Vector3(0.85, 1.15, 0.65), cb + Vector3(0, 0.575, 0), true)
		# the magnet on its cable
		Look.piece(self, Look.cyl(0.035, 0.035, 2.4, 6), Look.mat("metal:#20242a"), Vector3(0, 5.7, 0), false)
		magnet = Node3D.new(); magnet.position = Vector3(0, 4.3, 0); add_child(magnet)
		Look.piece(magnet, Look.cyl(1.0, 1.0, 0.34, 18), Look.mat("paint:#c8463c"), Vector3.ZERO)
		face = Look.piece(magnet, Look.cyl(0.85, 0.85, 0.05, 18), Look.mat("glow:#3a6fb0:1"), Vector3(0, -0.19, 0), false)
		Look.piece(magnet, U501.box(Vector3(0.3, 0.3, 0.3)), Look.mat("metal:#3a3f48"), Vector3(0, 0.3, 0))
		body(Vector3(1.9, 0.5, 1.9), Vector3.ZERO, false, magnet)

	func center() -> Vector3:
		return global_position + side * 2.6 + Vector3(0, 0.6, 0)

	## a wrench swing reaches the control box; bolts can hit the box or the magnet itself
	func damage(_amount: float, _point: Vector3, _dir: Vector3) -> bool:
		if state != "ready": return false
		state = "charge"; t = 0.75
		set_target(false)
		face.material_override = Look.mat("glow:#7fd8ff:7")
		lamp.material_override = Look.mat("glow:#ffd23a:6")
		warn = FX.warn_ring(global_position, PULL, t, Color(0.4, 0.7, 1.0))
		Snd.at(Snd.alt("hz_magnet_charge", "magnet_hum"), global_position + Vector3(0, 4, 0), 1, 0.05, 0.2)
		Snd.at("docks_crane_motor", global_position + Vector3(0, 4, 0), -6, 0.05, 0.2)
		return false

	func tick(dt: float, _fight: bool) -> void:
		match state:
			"charge":
				t -= dt; hum_t -= dt
				magnet.position.y = 4.3 + sin(t * 50.0) * 0.03
				if hum_t <= 0.0:
					hum_t = 0.08
					FX.sparks(global_position + Vector3(randf_range(-0.8, 0.8), 4.05, randf_range(-0.8, 0.8)), Color(0.55, 0.8, 1.0), 3, 2.0)
				if t <= 0.0: _yank()
			"pull":
				t -= dt
				if t <= 0.0: _clang()
			"cool":
				t -= dt
				if t <= 0.0: _ready_again()

	func _yank() -> void:
		state = "pull"; t = 0.36; pulled.clear()
		var under := global_position
		for e in bots_near(under + Vector3(0, 0.8, 0), PULL, 4.5):
			var b: Node3D = e[0]
			pulled.append(b)
			var d: Vector3 = b.global_position - under; d.y = 0
			var dir := d.normalized() if d.length() > 0.05 else Vector3(randf() - 0.5, 0, randf() - 0.5).normalized()
			var flier: bool = b.get("collision_mask") == 0
			var to := under + dir * (0.55 + 0.15 * pulled.size()) + Vector3(0, 2.4 if flier else 0.25, 0)
			if "stun" in b: b.stun = maxf(float(b.stun), 1.6)
			if "velocity" in b: b.velocity = Vector3.ZERO
			var tw := b.create_tween(); tw.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
			tw.tween_property(b, "global_position", to, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			FX.sparks(b.center(), Color(0.55, 0.8, 1.0), 6, 4.0)
		Snd.at(Snd.alt("hz_magnet_yank", "hook_fire"), under + Vector3(0, 3, 0), 0, 0.08, 0.2)

	func _clang() -> void:
		var under := global_position + Vector3(0, 0.8, 0)
		var live := pulled.filter(func(b): return is_instance_valid(b) and not b.get("dead"))
		var extra := 1.0 if live.size() >= 2 else 0.0
		for b in live:
			var out: Vector3 = (b as Node3D).global_position - global_position; out.y = 0
			mgr.hurt_bot(b, 2.0 + extra, out.normalized() if out.length() > 0.05 else Vector3.FORWARD, self)
			if "velocity" in b and not b.get("dead"): b.velocity = Vector3.ZERO
		if live.size() > 0:
			FX.sparks(under, Color(1, 0.9, 0.5), 26, 8.0); FX.ring(global_position + Vector3(0, 0.1, 0), Color(0.5, 0.8, 1.0), 1.2)
			FX.shake(0.8); FX.stop(0.06)
			Snd.at(Snd.alt("hz_magnet_clang", "boss_armor_clang"), under, 1, 0.08, 0.2); Snd.at("melee_hit", under, -4, 0.1, 0.05)
			if Game.combat: Game.combat.float_text(under + Vector3(0, 1.4, 0), "CLANG!" if live.size() < 2 else "CLANG x%d!" % live.size(), Color(0.6, 0.85, 1.0), 50)
		state = "cool"; t = COOL
		face.material_override = Look.mat("glow:#3a6fb0:1")
		lamp.material_override = Look.mat("glow:#ff3a2a:5")
		if is_instance_valid(warn): warn.queue_free()

	func _ready_again() -> void:
		state = "ready"; set_target(true)
		lamp.material_override = Look.mat("glow:#4cff6a:5")
		Snd.at(Snd.alt("hz_magnet_ready", "mast_relay_click"), center(), -4, 0.05, 0.2)

	func reset() -> void:
		if state == "cool": t = minf(t, 0.6)

## ------------------------------------------------------------------ breakable cover
class Cover extends Hazard:
	const HP := 6.0
	var hp := HP
	var parts: Array = []
	var wob := 0.0
	var seen_shots := {}
	var half := Vector3(1.15, 0.55, 0.35)

	const LOOK := {"junk": ["rust:#8a5a3a", "rust:#6e6458"], "plaza": ["wood:#c89a62", "cloth:#3fa39a"], "docks": ["paint:#2f6fb8", "paint:#e06a2a"],
		"terrace": ["wood:#b07a48", "cloth:#c8463c"], "yard": ["stone:#9a968e", "hazard"], "pylon": ["paint:#c8463c", "metal:#5a6068"]}

	func _build() -> void:
		var l: Array = LOOK.get(theme, LOOK.junk)
		parts.append(Look.piece(self, U501.box(Vector3(2.3, 0.62, 0.66)), Look.mat(l[0]), Vector3(0, 0.31, 0)))
		var a := Look.piece(self, U501.box(Vector3(1.0, 0.46, 0.6)), Look.mat(l[1]), Vector3(-0.55, 0.85, 0))
		a.rotation.y = 0.08
		var b := Look.piece(self, U501.box(Vector3(0.9, 0.4, 0.56)), Look.mat(l[0]), Vector3(0.6, 0.82, 0.02))
		b.rotation.y = -0.12
		parts.append(a); parts.append(b)
		U501.dress(parts[0], l[0], Vector3(2.3, 0.62, 0.66)); U501.dress(a, l[1], Vector3(1.0, 0.46, 0.6)); U501.dress(b, l[0], Vector3(0.9, 0.4, 0.56))   # use501
		body(Vector3(2.3, 1.1, 0.66), Vector3(0, 0.55, 0), true)

	func center() -> Vector3:
		return global_position + Vector3(0, 0.6, 0)

	func damage(amount: float, point: Vector3, dir: Vector3) -> bool:
		if dead: return false
		hp -= amount; wob = 1.0
		FX.hit_sparks(point, dir, Color(1, 0.85, 0.55), 5)
		var chip := Snd.alt("hz_cover_chip", "melee_hit")
		Snd.at(chip, point, -12 if chip == "melee_hit" else -6, 0.2, 0.07)   # bot fire chips it a lot: 70 ms apart at most
		if hp <= HP * 0.5 and (parts[2] as Node3D).visible:
			(parts[2] as Node3D).visible = false
			FX.explosion(global_transform * Vector3(0.6, 0.85, 0), 0.35, [(parts[2] as MeshInstance3D).material_override])
			Snd.at(Snd.alt("hz_cover_break", "crate_break_2"), point, -4 if not Snd.has_sound("hz_cover_break") else -7, 0.12, 0.1)
		if hp <= 0.0:
			_break()
			return true
		return false

	func _break() -> void:
		set_target(false); bodies_on(false); gone_t = 0.0
		for p in parts: (p as Node3D).visible = false
		FX.explosion(center(), 0.6, [(parts[0] as MeshInstance3D).material_override])
		FX.puff(center(), Color(0.85, 0.8, 0.7)); FX.shake(0.35)
		Snd.at(Snd.alt("hz_cover_break", "crate_break"), center(), 0, 0.08, 0.1)

	func tick(dt: float, _fight: bool) -> void:
		if dead: gone_t += dt; return
		if wob > 0.0:
			wob = maxf(0.0, wob - dt * 6.0)
			var s := 1.0 + wob * 0.06
			scale = Vector3(s, 2.0 - s, s)
		# bot shots chip it (combat stops them on the solid box; this notices the ones about to hit it)
		var c: Node = Game.combat
		if c == null: return
		var inv := global_transform.affine_inverse()
		for s in c.get("shots"):
			if s.get("reflected", false) or not is_instance_valid(s.node): continue
			var id: int = (s.node as Node3D).get_instance_id()
			if seen_shots.has(id): continue
			var p: Vector3 = (s.node as Node3D).global_position
			if p.distance_squared_to(global_position) > 16.0: continue
			var a := inv * p; var b := inv * (p + (s.vel as Vector3) * dt * 2.0)
			if _seg_hits(a, b):
				seen_shots[id] = true
				damage(1.0, p, (s.vel as Vector3).normalized())
		if seen_shots.size() > 24: seen_shots.clear()

	func _seg_hits(a: Vector3, b: Vector3) -> bool:
		var lo := Vector3(-half.x - 0.1, -0.05, -half.z - 0.1); var hi := Vector3(half.x + 0.1, 1.15, half.z + 0.1)
		for k in 5:
			var p := a.lerp(b, k / 4.0)
			if p.x > lo.x and p.x < hi.x and p.y > lo.y and p.y < hi.y and p.z > lo.z and p.z < hi.z: return true
		return false

	func used_up() -> bool:
		return dead

	func reset() -> void:
		if not dead and hp >= HP: return
		if dead and crowded(1.5): return
		hp = HP
		for p in parts: (p as Node3D).visible = true
		if dead:
			bodies_on(true); set_target(true); pop_in()

## ------------------------------------------------------------------ garden sprinkler
class Sprinkler extends Hazard:
	const R := 4.2
	var state := "idle"          # idle, prime, spray, cool
	var t := 0.0
	var next := 6.0
	var head: Node3D
	var wheel: Node3D
	var jets: Array = []
	var zap_t := 0.0
	var warn: Node3D
	var spray_snd: AudioStreamPlayer3D   # the looped spray while it runs (hz_sprinkler_spray)

	func _spray_off() -> void:
		if spray_snd and is_instance_valid(spray_snd):
			var p := spray_snd; spray_snd = null
			var tw := p.create_tween(); tw.tween_property(p, "volume_db", -40.0, 0.35); tw.tween_callback(p.queue_free)

	func _exit_tree() -> void:
		if spray_snd and is_instance_valid(spray_snd): spray_snd.queue_free()
		spray_snd = null

	func _build() -> void:
		Look.piece(self, Look.cyl(0.32, 0.4, 0.14, 12), Look.mat("stone:#7d8a7a"), Vector3(0, 0.07, 0))
		Look.piece(self, Look.cyl(0.07, 0.08, 0.75, 8), Look.mat("brass"), Vector3(0, 0.45, 0))
		head = Node3D.new(); head.position = Vector3(0, 0.88, 0); add_child(head)
		Look.piece(head, Look.cyl(0.16, 0.12, 0.16, 10), Look.mat("brass"), Vector3.ZERO)
		for k in 2:
			var arm := Look.piece(head, U501.box(Vector3(0.6, 0.05, 0.06)), Look.mat("brass"), Vector3(0, 0.02, 0))
			arm.rotation.y = k * PI / 2.0
		wheel = Node3D.new(); wheel.position = Vector3(0, 0.32, 0.12); add_child(wheel)
		var w := Look.piece(wheel, Look.torus(0.13, 0.18, 12, 4), Look.mat("paint:#d23a2a"), Vector3.ZERO)
		w.rotation.x = PI / 2
		Look.piece(self, Look.ball(0.06), Look.mat("glow:#3fe6ff:3"), Vector3(0, 1.0, 0), false)
		body(Vector3(0.5, 1.0, 0.5), Vector3(0, 0.5, 0), true)
		for k in 2:
			var j := CPUParticles3D.new()
			j.mesh = Look.quad(); j.material_override = Look.mat("puff:#9fdcff")
			j.amount = Device.scale(22, 8); j.lifetime = 0.7; j.emitting = false; j.local_coords = false
			j.direction = Vector3(1, 0.35, 0) if k == 0 else Vector3(-1, 0.35, 0); j.spread = 6.0
			j.initial_velocity_min = 6.0; j.initial_velocity_max = 7.5
			j.gravity = Vector3(0, -9.0, 0)
			j.scale_amount_min = 0.25; j.scale_amount_max = 0.5; j.scale_amount_curve = Look.grow()
			j.color_ramp = Look.fade()
			head.add_child(j); jets.append(j)
		next = randf_range(4.0, 7.0)

	func center() -> Vector3:
		return global_position + Vector3(0, 0.5, 0)

	func damage(_amount: float, _point: Vector3, _dir: Vector3) -> bool:
		if state == "idle": prime(0.5)
		return false

	func prime(dur: float) -> void:
		state = "prime"; t = dur
		set_target(false)
		warn = FX.warn_ring(global_position, R, dur, Color(0.35, 0.8, 1.0))
		Snd.at(Snd.alt("hz_sprinkler_prime", "fountain"), center(), -2, 0.1, 0.15)

	func tick(dt: float, fight: bool) -> void:
		match state:
			"idle":
				if fight:
					next -= dt
					if next <= 0.0: prime(1.0)
			"prime":
				t -= dt
				wheel.rotation.z += dt * 20.0
				if t <= 0.0:
					state = "spray"; t = 3.0; zap_t = 0.15
					for j in jets: (j as CPUParticles3D).emitting = true
					spray_snd = Snd.loop3("hz_sprinkler_spray", self, -1.0, 5.0, 40.0, randf_range(0.94, 1.06))
					if spray_snd: spray_snd.position = Vector3(0, 0.9, 0)
					else: Snd.at("gardens_waterfall", center(), -2, 0.1, 0.0)
			"spray":
				t -= dt; zap_t -= dt
				head.rotation.y += dt * 7.0
				if zap_t <= 0.0:
					zap_t = 0.5
					_zap()
				if t <= 0.0:
					state = "cool"; t = 3.0
					for j in jets: (j as CPUParticles3D).emitting = false
					_spray_off()
			"cool":
				t -= dt
				if t <= 0.0:
					state = "idle"; next = randf_range(8.0, 11.0); set_target(true)

	func _zap() -> void:
		var now := preload("res://scripts/level/f939/f939.gd").ms()
		for e in bots_near(global_position + Vector3(0, 0.8, 0), R, 3.0):
			var b: Node3D = e[0]
			if now - int(b.get_meta("shorted_ms", -100000)) < 900: continue
			var first: bool = now - int(b.get_meta("shorted_ms", -100000)) > 4000
			b.set_meta("shorted_ms", now)
			if "stun" in b: b.stun = maxf(float(b.stun), 1.2)
			mgr.hurt_bot(b, 1.0, Vector3.UP, self)
			FX.sparks(b.center(), Color(0.5, 0.85, 1.0), 12, 5.0)
			Snd.at(Snd.alt("hz_short_zap", "mast_spark"), b.center(), -3, 0.15, 0.08)
			if first and Game.combat and not b.get("dead"): Game.combat.float_text(b.center() + Vector3(0, 0.9, 0), "FZZT!", Color(0.55, 0.9, 1.0), 44)

	func reset() -> void:
		if state == "idle": next = randf_range(3.0, 6.0)
		elif state == "cool": t = minf(t, 0.5)
