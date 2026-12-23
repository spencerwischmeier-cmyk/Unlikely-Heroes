extends Node
const P505 := preload("res://scripts/level/pick505/pick505.gd")      # pickups up close (PC)
## Breakable sprocket crates at every Game.level.crate_spots position. A wrench hit or shots break
## them: a burst of splinters, Snd "crate_break", a shower of sprockets and sometimes an ammo canister.
## Crates are in the "targets" and "crate" groups (combat skips them for aim assist and homing).
## Debug: --crate-test drops a crate in front of Vesk and breaks it after a moment (a screenshot helper: it
## never quits, so pair it with --shot=<png> --frames=<n>, or the run goes on until killed).
## Economy (2026-12-04, zz_econ_audit.gd): the level grew to ~75 crates (~3,850 sprockets, more than a third of
## everything on the level), so a crate pays a little less than before (small 3-5 -> 2-4 pickups, big 6-9 -> 4-7).
## `--old-crate-pay` puts the old amounts back.
const SMALL_NUTS := Vector2i(2, 4)     # sprocket pickups (x10) from a small crate: min, max
const BIG_NUTS := Vector2i(4, 7)
const OLD_SMALL := Vector2i(3, 5)
const OLD_BIG := Vector2i(6, 9)

## pickups range for a crate (the --old-crate-pay switch picks the pre-2026-12-04 amounts)
static func pay_range(big: bool) -> Vector2i:
	if OS.get_cmdline_user_args().has("--old-crate-pay"): return OLD_BIG if big else OLD_SMALL
	return BIG_NUTS if big else SMALL_NUTS

## o835 (`--no-o835` = off, PC only): crates at rest share their materials, so the graphics card draws all crates of a size in one go.
## Each had its own copies only for the hit flash, which made every crate some seven draws of its own. A crate gets its own
## copies when it is hit and gives them back when the flash is over.
class Crate extends StaticBody3D:
	static var O835: bool = not OS.get_cmdline_user_args().has("--no-o835") and preload("res://scripts/device.gd").tier() == "pc"
	static var _rest := {}                 # id of a model's material -> [that material, the resting copy all crates share]
	static var _brass: StandardMaterial3D  # the badges' material
	var dead := false
	var hp := 1.0
	var size := 1.0
	var big := false
	var model: Node3D
	var flash_mats: Array = []
	var chunk_mats: Array = []
	var slots: Array = []              # o835: [mesh instance, surface, shared copy] of what flashes; flash_mats is empty at rest
	var flash := 0.0
	var wob := 0.0

	func _ready() -> void:
		collision_layer = 1 | 4
		collision_mask = 0
		add_to_group("targets"); add_to_group("crate")
		size = 1.6 if big else 1.0
		hp = 2.5 if big else 1.0
		model = Kit.place(self, "crate_large" if big else "crate_small", Vector3.ZERO, 0.0, 1.0, false)
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			for s in (mi as MeshInstance3D).mesh.get_surface_count():
				var m := (mi as MeshInstance3D).get_active_material(s)
				if m is StandardMaterial3D:
					if chunk_mats.size() < 2: chunk_mats.append(m)
					if not (m as StandardMaterial3D).emission_enabled:
						var c: StandardMaterial3D = _rest[m.get_instance_id()][1] if O835 and _rest.has(m.get_instance_id()) else null
						if c == null:
							c = (m as StandardMaterial3D).duplicate() as StandardMaterial3D
							c.emission_enabled = true; c.emission = Color(1, 0.85, 0.5); c.emission_energy_multiplier = 0.0
							if O835: _rest[m.get_instance_id()] = [m, c]
						(mi as MeshInstance3D).set_surface_override_material(s, c)
						if O835: slots.append([mi, s, c])
						else: flash_mats.append(c)
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3.ONE * size
		cs.shape = sh; cs.position.y = size / 2; add_child(cs)
		# a brass sprocket badge on two faces so the crate reads as "break me"
		var tm := TorusMesh.new(); tm.inner_radius = size * 0.12; tm.outer_radius = size * 0.2; tm.ring_segments = 6; tm.rings = 8
		var bm := _brass if O835 else null
		if bm == null:
			bm = StandardMaterial3D.new(); bm.albedo_color = Color(1.0, 0.76, 0.24); bm.metallic = 1.0; bm.roughness = 0.25
			bm.emission_enabled = true; bm.emission = Color(1.0, 0.6, 0.1); bm.emission_energy_multiplier = 0.8
			if O835: _brass = bm
		for sz in [-1.0, 1.0]:
			var mi := MeshInstance3D.new(); mi.mesh = tm; mi.material_override = bm
			mi.position = Vector3(0, size * 0.5, sz * (size * 0.5 + 0.02)); mi.rotation.x = PI / 2; mi.scale = Vector3(1, 0.25, 1)
			if P505.ON: mi.mesh = P505.cog(snappedf(size * 0.21, 0.001), 0.03); mi.rotation.x = 0.0; mi.scale = Vector3.ONE
			preload("res://scripts/level/cele533/cele533.gd").badge(mi, size)   # cele533
			preload("res://scripts/level/g847/g847.gd").badge(mi, size, sz)   # g847: upright
			add_child(mi)

	## o835: its own materials for the flash, or the shared ones again
	func _own(on: bool) -> void:
		if on == not flash_mats.is_empty(): return
		flash_mats.clear()
		for s: Array in slots:
			if not is_instance_valid(s[0]) or (on and (s[0] as MeshInstance3D).get_surface_override_material(s[1]) != s[2]): continue
			var c: StandardMaterial3D = s[2].duplicate() if on else s[2]
			(s[0] as MeshInstance3D).set_surface_override_material(s[1], c)
			if on: flash_mats.append(c)

	func center() -> Vector3:
		return global_position + Vector3(0, size / 2, 0)

	func damage(amount: float, point: Vector3, dir: Vector3) -> bool:
		if dead: return false
		hp -= amount; flash = 1.0; wob = 1.0
		if O835 and hp > 0.0: _own(true)
		set_process(true)
		FX.hit_sparks(point, dir, Color(1, 0.85, 0.55), 5)
		Snd.at("melee_hit", point, -12, 0.2, 0.05)
		if hp <= 0.0:
			smash()
			return true
		return false

	func smash() -> void:
		if dead: return
		dead = true
		remove_from_group("targets"); collision_layer = 0
		var c := center()
		FX.explosion(c, 0.55 if not big else 0.8, chunk_mats)
		preload("res://scripts/level/g847/g847.gd").pieces(self, model, size)   # g847
		preload("res://scripts/level/l917/l917.gd").ping(c, 1)     # l917: people beside it jump or look
		FX.puff(c, Color(0.85, 0.75, 0.6))
		FX.shake(0.3)
		Snd.at("crate_break" if randf() < 0.5 else "crate_break_2", c, 0, 0.1, 0.0); Snd.at("sprocket_burst", c, -8, 0.1, 0.0)
		var combat := Game.combat
		if combat:
			var old := OS.get_cmdline_user_args().has("--old-crate-pay")   # (same rule as pay_range below: inner classes can't call it)
			var pr: Vector2i = (OLD_BIG if big else OLD_SMALL) if old else (BIG_NUTS if big else SMALL_NUTS)
			combat.drop_nuts(c, randi_range(pr.x, pr.y))
			if randf() < (0.6 if big else 0.3): combat.drop_ammo(c + Vector3(0, 0.2, 0))
			elif randf() < 0.1: combat.drop_cell(c + Vector3(0, 0.2, 0))
		queue_free()

	## the hit flash and wobble; a crate at rest sleeps (no per-frame material writes for every crate in
	## the level) until the next hit wakes it
	func _process(dt: float) -> void:
		flash = maxf(0.0, flash - dt * 8.0)
		wob = maxf(0.0, wob - dt * 6.0)
		for m in flash_mats: m.emission_energy_multiplier = flash * 1.5
		if model:
			var s := 1.0 + wob * 0.12
			model.scale = Vector3(s, 2.0 - s, s)
		if flash <= 0.0 and wob <= 0.0:
			set_process(false)
			if O835: _own(false)

var crates: Array = []

func _ready() -> void:
	_place.call_deferred()
	if OS.get_cmdline_user_args().has("--crate-test"):
		get_tree().create_timer(1.0).timeout.connect(_crate_test)

func _place() -> void:
	if Game.level == null: return
	var spots = Game.level.get("crate_spots")
	if not (spots is Array): return
	const G907 := preload("res://scripts/level/g907/g907.gd")
	G907.tidy(spots)   # g907: not inside a robot, a bale or a wall
	var rng := RandomNumberGenerator.new(); rng.seed = 4242
	for p in spots:
		crates.append(spawn(p, rng.randf() < 0.35, rng.randf() * TAU))
	G907.check(crates)
		preload("res://scripts/level/f969/f969.gd").place(crates[-1])   # f969

func spawn(pos: Vector3, big := false, yaw := 0.0) -> Node3D:
	var c := Crate.new(); c.big = big; c.name = "Crate%d" % crates.size()
	Game.level.add_child(c)
	c.global_position = pos; c.rotation.y = yaw
	return c

func _crate_test() -> void:
	var p: Node3D = Game.player
	if p == null: return
	var f := Vector3(sin(p.face_yaw), 0, cos(p.face_yaw))
	var c := spawn(p.global_position + f * 3.0, true, 0.3)
	var c2 := spawn(p.global_position + f * 3.2 + Vector3(-f.z, 0, f.x) * 1.8, false, 0.8)
	get_tree().create_timer(1.6, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func():
		if is_instance_valid(c): c.damage(5.0, c.center(), f)
		if is_instance_valid(c2): c2.damage(0.5, c2.center(), f))
