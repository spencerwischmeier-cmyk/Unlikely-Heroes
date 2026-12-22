extends RefCounted
## Relay Pylon hazard pieces (2026-11-29), for the Crew Chief fight on the pylon deck (placed and run by
## scripts/systems/hazards.gd like the other kinds; see kinds.gd for the shared Hazard protocol):
##   CableJunction  a squat relay box where the dish cables meet, a cyan ring painted round it. Shoot or wrench
##                  it (or let the Chief bulldoze into it): it overloads (a filling cyan ring, coils strobing,
##                  ~0.9 s), then arcs into every bot standing in the ring: shorted out (stunned, chipped; the
##                  Crew Chief is FRIED: dazed, taking double damage). Vesk in the ring gets a jolt too.
##                  Then it cools (red lamp) and comes back by itself a few seconds later.
##   Counterweight  a striped concrete counterweight on a jib (a HangingCargo dressed for the pylon). Shoot the
##                  red latch: it drops and flattens whatever is under it (the Chief: FLATTENED, dazed). Its
##                  ring flares red while the Chief stands in it. In a fight it winches itself back up after a
##                  while, so there's a second go.
##   (breakable cover: kinds.gd Cover in the "pylon" look, a stack of cable drums)
## `--no-chief-hazards` / `--no-chief-kit` leave the pylon bare (hazards.gd skips its layout).

const Kinds := preload("res://scripts/level/hazards/kinds.gd")
const Look := preload("res://scripts/level/hazards/look.gd")
const U501 := preload("res://scripts/level/use501/use501.gd")   # use501
const CYAN := Color(0.35, 0.92, 1.0)

## ------------------------------------------------------------------ cable junction
class CableJunction extends Kinds.Hazard:
	const R := 2.9             # the painted ring: everything inside gets arced
	const OVER := 0.9          # overload tell
	const COOL := 8.0
	var state := "ready"       # ready, over, cool
	var t := 0.0
	var side := Vector3(1, 0, 0)    # where the cables run off to (the deck edge)
	var coils: Array = []
	var lamp: MeshInstance3D
	var ring: MeshInstance3D
	var warn: Node3D
	var spark_t := 0.0
	var hum_t := 0.0
	var arcs: Array = []       # pooled arc streaks, shown for a moment on a discharge
	var arc_t := 0.0
	var zaps := 0              # discharges (tests)

	static func _is_chief(b: Node) -> bool:
		return b != null and b.get_script() != null and b.get_script().resource_path.ends_with("enemy_chief.gd")

	func _build() -> void:
		Look.piece(self, U501.box(Vector3(1.15, 0.12, 0.95)), Look.mat("hazard"), Vector3(0, 0.06, 0))
		Look.piece(self, U501.box(Vector3(0.9, 0.95, 0.7)), Look.mat("metal:#3a3f48"), Vector3(0, 0.6, 0))
		U501.junction(self)   # use501
		Look.piece(self, U501.box(Vector3(0.96, 0.08, 0.76)), Look.mat("paint:#c8463c"), Vector3(0, 1.1, 0))
		# a yellow warning plate with a glowing bolt slot, facing out of the box on both long sides
		for s in [-1.0, 1.0]:
			Look.piece(self, U501.box(Vector3(0.5, 0.36, 0.03)), Look.mat("paint:#e2b12c"), Vector3(0, 0.66, 0.36 * s), false)
			Look.piece(self, U501.box(Vector3(0.08, 0.24, 0.035)), Look.mat("glow:#3fe6ff:3"), Vector3(0, 0.66, 0.365 * s), false)
		# three insulator coils on the lid: they strobe white on an overload
		for x in [-0.28, 0.0, 0.28]:
			Look.piece(self, Look.cyl(0.05, 0.05, 0.22, 8), Look.mat("metal:#20242a"), Vector3(x, 1.25, 0), false)
			coils.append(Look.piece(self, Look.cyl(0.1, 0.1, 0.07, 10), Look.mat("glow:#3fe6ff:3"), Vector3(x, 1.3, 0), false))
			coils.append(Look.piece(self, Look.cyl(0.08, 0.08, 0.06, 10), Look.mat("glow:#3fe6ff:3"), Vector3(x, 1.2, 0), false))
		lamp = Look.piece(self, Look.ball(0.08), Look.mat("glow:#4cff6a:5"), Vector3(0.38, 1.22, 0.26), false)
		# two fat cables off the side to the deck edge
		for k in [-0.18, 0.18]:
			var cab := Look.piece(self, U501.box(Vector3(2.0, 0.12, 0.12)), Look.mat("rubber:#1c1e22"), side * 1.4 + Vector3(0, 0.07, k), false)
			cab.rotation.y = atan2(-side.z, side.x)
		# the ring that says how far it reaches
		ring = Look.piece(self, Look.torus(R - 0.14, R, 40, 4), Look.mat("glow:#2aa6c8:1.4"), Vector3(0, 0.03, 0), false)
		ring.scale = Vector3(1, 0.05, 1)
		body(Vector3(0.95, 1.2, 0.75), Vector3(0, 0.6, 0), true)
		for i in 4:
			var a := Look.piece(self, Look.H523.arc(i) if Look.H523.ON else Look.cyl(0.035, 0.035, 1.0, 4), Look.mat("glow:#d8fbff:10"), Vector3.ZERO, false)
			a.top_level = true; a.visible = false
			arcs.append(a)

	func center() -> Vector3:
		return global_position + Vector3(0, 0.7, 0)

	func reach() -> float:
		return R

	func damage(_amount: float, _point: Vector3, _dir: Vector3) -> bool:
		overload(OVER)
		return false

	## a blast or a bulldozing Chief next to it trips it at once
	func shock(secs := 0.25) -> void:
		overload(secs)

	func overload(secs: float) -> void:
		if state != "ready": return
		secs = preload("res://scripts/level/hazard398/hazard398.gd").tell(self, secs, R)     # hazard398
		state = "over"; t = secs
		set_target(false)
		warn = FX.warn_ring(global_position, R, secs, CYAN)
		lamp.material_override = Look.mat("glow:#ffd23a:6")
		Snd.at(Snd.alt("hz_magnet_charge", "magnet_hum"), center(), -2, 0.08, 0.1)
		Snd.at("mast_spark", center(), -4, 0.1, 0.06)
		if mgr and mgr.get("log_on"): print("[hazards] junction overload (%.2f s)" % secs)

	func tick(dt: float, _fight: bool) -> void:
		if arc_t > 0.0:
			arc_t -= dt
			if arc_t <= 0.0:
				for a in arcs: (a as Node3D).visible = false
		match state:
			"ready":
				hum_t -= dt
				if hum_t <= 0.0:
					hum_t = randf_range(1.2, 2.6)
					FX.sparks(global_position + Vector3(randf_range(-0.28, 0.28), 1.36, 0), CYAN, 2, 1.5)
			"over":
				t -= dt; spark_t -= dt
				var on := int(t * 20.0) % 2 == 0 or preload("res://scripts/level/a11y495/a11y495.gd").still678()     # i678
				var hot := Look.mat("glow:#f4fbff:10") if on else Look.mat("glow:#3fe6ff:5")
				for c in coils: (c as MeshInstance3D).material_override = hot
				if spark_t <= 0.0:
					spark_t = 0.07
					FX.sparks(global_position + Vector3(randf_range(-0.3, 0.3), 1.35, 0), Color(0.75, 0.97, 1.0), 4, 3.5)
				if t <= 0.0: _discharge()
			"cool":
				t -= dt
				if t <= 0.0: _ready_again()

	func _discharge() -> void:
		state = "cool"; t = COOL; gone_t = 0.0; zaps += 1
		if is_instance_valid(warn): warn.queue_free()
		for c in coils: (c as MeshInstance3D).material_override = Look.mat("glow:#5a2a24:1")
		lamp.material_override = Look.mat("glow:#ff3a2a:5")
		ring.material_override = Look.mat("glow:#5a2a24:0.6")
		var top := global_position + Vector3(0, 1.35, 0)
		FX.ring(global_position + Vector3(0, 0.1, 0), CYAN, R / 1.6)
		FX.sparks(top, Color(0.75, 0.97, 1.0), 26, 8.0)
		FX.shake(0.7)
		Snd.at(Snd.alt("hz_short_zap", "mast_spark"), top, 2, 0.08, 0.0)
		Snd.at(Snd.alt("hz_volt_blast", "explode_small"), top, -6, 0.1, 0.1)
		var n := 0
		var hits := bots_near(global_position + Vector3(0, 0.8, 0), R, 3.0)
		# the Crew Chief is a mini-boss but not in the "boss" group: bots_near already finds it
		for e in hits:
			var b: Node3D = e[0]
			if "stun" in b: b.stun = maxf(float(b.stun), 1.3)
			b.set_meta("hz_word", "FRIED!")     # the Crew Chief says what got it (enemy_chief.gd)
			mgr.hurt_bot(b, 3.0, Vector3.UP, self)
			FX.sparks(b.center(), Color(0.6, 0.95, 1.0), 12, 5.0)
			if n < arcs.size(): _arc(arcs[n], top, b.center())
			n += 1
			if Game.combat and not b.get("dead") and not _is_chief(b): Game.combat.float_text(b.center() + Vector3(0, 0.9, 0), "ZAPPED!", Color(0.6, 0.95, 1.0), 42)
		if preload("res://scripts/level/hazard398/hazard398.gd").hit(self, global_position + Vector3(0, 0.8, 0), R, R - 0.35) and Game.combat:     # hazard398
			Game.combat.hurt_player(1, global_position)
			if n < arcs.size(): _arc(arcs[n], top, Game.player.global_position + Vector3(0, 0.9, 0)); n += 1
		if n == 0:
			# nobody in reach: a crackle up into the air so the discharge still reads
			_arc(arcs[0], top, top + Vector3(randf_range(-0.6, 0.6), 1.6, randf_range(-0.6, 0.6)))
		arc_t = 0.2
		if mgr and mgr.get("log_on"): print("[hazards] junction discharge: %d bots" % hits.size())

	func _arc(a: MeshInstance3D, from: Vector3, to: Vector3) -> void:
		var d := to - from
		if d.length() < 0.05: return
		# a zig-zag reads better than a straight rod: aim at a jittered midpoint for the one streak we have
		a.global_position = (from + to) * 0.5 + Vector3(randf_range(-0.15, 0.15), randf_range(-0.1, 0.1), randf_range(-0.15, 0.15))
		a.global_basis = preload("res://scripts/level/scaled453/scaled453.gd").line(d, Vector3(1.0, d.length(), 1.0))   # scaled453: the arc reaches its target
		a.visible = true

	func _ready_again() -> void:
		state = "ready"; set_target(true)
		for c in coils: (c as MeshInstance3D).material_override = Look.mat("glow:#3fe6ff:3")
		lamp.material_override = Look.mat("glow:#4cff6a:5")
		ring.material_override = Look.mat("glow:#2aa6c8:1.4")
		FX.sparks(global_position + Vector3(0, 1.36, 0), CYAN, 8, 2.5)
		Snd.at(Snd.alt("hz_magnet_ready", "mast_relay_click"), center(), -4, 0.05, 0.2)

	func used_up() -> bool:
		return state == "cool"

	func reset() -> void:
		if state == "cool": t = minf(t, 0.6)

## ------------------------------------------------------------------ counterweight
class Counterweight extends Kinds.HangingCargo:
	const REWINCH := 12.0      # in a fight, it hauls itself back up this long after a drop
	var glow_ring: MeshInstance3D
	var look_t := 0.0
	var over_chief := false

	static func _is_chief(b: Node) -> bool:
		return b != null and b.get_script() != null and b.get_script().resource_path.ends_with("enemy_chief.gd")

	func _build() -> void:
		super._build()
		# a red glow ring over the striped one: lit while the Crew Chief stands in the drop zone
		glow_ring = Look.piece(self, Look.torus(CRUSH - 0.2, CRUSH + 0.04, 32, 4), Look.mat("glow:#ff4a2a:4"), Vector3(0, 0.05, 0), false)
		glow_ring.scale = Vector3(1, 0.07, 1); glow_ring.visible = false
		# a weight's lifting eye and a "10 T" style stencil block on top of the concrete
		Look.piece(crate, Look.torus(0.12, 0.2, 12, 4), Look.mat("metal:#3a3f48"), Vector3(0.0, 1.32, 0.42), false).rotation.x = PI / 2

	func tick(dt: float, fight: bool) -> void:
		super.tick(dt, fight)
		look_t -= dt
		if look_t <= 0.0:
			look_t = 0.15
			over_chief = false
			if state == "hang":
				for b in get_tree().get_nodes_in_group("bots"):
					if b.get("dead") or not _is_chief(b): continue
					var bp: Vector3 = (b as Node3D).global_position
					if Vector2(bp.x - global_position.x, bp.z - global_position.z).length() < CRUSH and absf(bp.y - global_position.y) < 2.0: over_chief = true
			glow_ring.visible = over_chief
		if state == "down" and gone_t > REWINCH and not crowded(1.6): reset()

	func _land() -> void:
		for e in bots_near(global_position + Vector3(0, 0.3, 0), CRUSH, 2.6): (e[0] as Node).set_meta("hz_word", "FLATTENED!")
		super._land()

