extends Node
## muzzle385 (`--no-muzzle385` = off; PC only): firing a weapon looks right every shot. Measured with muzzle385_log.gd and
## muzzle385_drive.gd (report: /mnt/project-files/manager/muzzle385/report.md). What was wrong:
##  - the muzzle flash (weapon_feel's pooled flash) was put where the gun was on the LAST physics tick (player._combat runs
##    before the move and the arm pose) and then stood still in the world for its 55-110 ms; with physics interpolation on,
##    the pooled root also slid in from where the previous flash had been. Running or turning, the flash hung off the barrel.
##    Now it rides the drawn body (its spot on the gun, in Vesk's body space, placed every drawn frame; interpolation off).
##  - a bolt's trail cone (1.1 m, the Vent Lance's 5 m) was full length on the frame it spawned, so its tail poked back
##    through Vesk's arm, chest and (lance) the lens; now a trail only shows the length the bolt has really flown.
##  - with the gun pushed into a wall (aim297 moves the bolt's start, the flash stays on the gun), the flash light lit the
##    far side of the wall; now the flash sits at the last clear point between Vesk's chest and the gun and has no light.
##  - the flash core drew at 2-3x its colour and burnt to a white disc (cvd272's glow clip); its brightest channel is held
##    to 1.25 so the weapon's hue reads. Reduced flashing: the flash light at half and the core at 0.7.
## Damage, fire rate, spread, sounds and recoil are not touched (kick, sound and flash already fire in the same call).
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-muzzle385")
static var inst: Node = null
static var stats := { flashes = 0, wall = 0, clamped = 0, trails = 0, us = 0, frames = 0, fire_us = 0 }
const PEAK := 1.25

var _fl := {}          # flash root id -> { root, local (in body space), dir, wall }
var _tr := {}          # bolt node id -> { node, start, trail, sy, py, len }
var _clamp := {}       # weapon_feel's core material -> the held-down copy

static func live() -> bool:
	return ON and inst != null and is_instance_valid(inst)

func _ready() -> void:
	inst = self
	process_priority = 10650

func _exit_tree() -> void:
	if inst == self: inst = null

## weapon_feel.on_fire, right after the flash was placed at `muzzle` (the gun's spot from the last tick)
static func fired(feel: Node, id: String, muzzle: Vector3, dir: Vector3) -> void:
	if not live(): return
	var t0 := Time.get_ticks_usec()
	inst._fired(feel, id, muzzle, dir)
	stats.fire_us += Time.get_ticks_usec() - t0

func _fired(feel: Node, id: String, muzzle: Vector3, dir: Vector3) -> void:
	var pl = Game.player
	if pl == null or not is_instance_valid(pl) or not ("body" in pl): return
	var f: Dictionary = feel.flashes.get(id, {})
	if f.is_empty(): return
	var r: Node3D = f.root
	r.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	stats.flashes += 1
	# the gun pushed into a wall: the flash goes to the last clear point from the chest, and gets no light
	var chest: Vector3 = (pl as Node3D).global_position + Vector3(0, 1.2, 0)
	var q := PhysicsRayQueryParameters3D.create(chest, muzzle, 1, [(pl as CollisionObject3D).get_rid()])
	var h := (pl as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
	var wall := not h.is_empty()
	var at := muzzle
	if wall:
		stats.wall += 1
		at = (h.position as Vector3) + (chest - (h.position as Vector3)).normalized() * 0.08
		r.global_position = at
	var lt: OmniLight3D = feel.flash_light
	if lt:
		lt.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		if wall: lt.visible = false
		elif Game.reduce_flash: lt.light_energy *= 0.5
	# the core: brightest channel held to PEAK (a white disc shows no weapon colour)
	var core: MeshInstance3D = f.core
	var m := core.material_override as StandardMaterial3D
	if m and not _clamp.values().has(m):
		if not _clamp.has(m):
			var c := m.albedo_color
			var pk := maxf(c.r, maxf(c.g, c.b))
			var m2 := m.duplicate() as StandardMaterial3D
			if pk > PEAK: m2.albedo_color = Color(c.r * PEAK / pk, c.g * PEAK / pk, c.b * PEAK / pk, c.a); stats.clamped += 1
			_clamp[m] = m2
		core.material_override = _clamp[m]
	if Game.reduce_flash: r.scale *= 0.85
	var body: Node3D = pl.body
	_fl[r.get_instance_id()] = { root = r, local = body.global_transform.affine_inverse() * at, light = lt if not wall else null, f = f, wall = wall, id = id }

func _process(_dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_step()
	stats.us += Time.get_ticks_usec() - t0; stats.frames += 1

func _step() -> void:
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return
	var body: Node3D = pl.body
	var bt := body.get_global_transform_interpolated()
	for k in _fl.keys():
		var e: Dictionary = _fl[k]
		var r: Node3D = e.root if is_instance_valid(e.root) else null
		if r == null or not r.visible: _fl.erase(k); continue
		var p: Vector3 = bt * (e.local as Vector3)
		if not e.wall and pl.held_weapon == e.id: p = drawn_muzzle(pl, bt)     # on the barrel as it is drawn this frame
		r.global_position = p
		var lt = e.light
		if lt and is_instance_valid(lt) and (lt as Node3D).visible: (lt as Node3D).global_position = p + (r.global_basis.z * -0.3)
	_trails()

## the gun's muzzle where it is drawn this frame (the weapon model's muzzle is interpolated; the skinned Arc Lancer's
## tick muzzle is carried by the drawn body)
static func drawn_muzzle(pl, bt: Transform3D) -> Vector3:
	var wm = pl.weapon_models.get(pl.held_weapon)
	if wm and (wm as Node3D).visible and wm.has_meta("muzzle") and wm.get_meta("muzzle"):
		return (wm.get_meta("muzzle") as Node3D).get_global_transform_interpolated().origin
	return bt * ((pl.body as Node3D).global_transform.affine_inverse() * pl._muzzle())

## a trail shows only the length its bolt has flown (else its tail pokes back through Vesk and the lens)
func _trails() -> void:
	var c = Game.combat
	if c == null or c.feel == null: return
	var cone = c.feel._cone
	var seen := {}
	for b in c.bolts:
		var nd = b.get("node")
		if nd == null or not is_instance_valid(nd): continue
		var id: int = nd.get_instance_id()
		seen[id] = true
		if not _tr.has(id):
			var tr: MeshInstance3D = null
			for ch in nd.get_children():
				if ch is MeshInstance3D and (ch as MeshInstance3D).mesh == cone: tr = ch; break
			if tr == null: _tr[id] = {}; continue
			stats.trails += 1
			var st0: Vector3 = b.get("lo", b.get("o", (nd as Node3D).global_position))      # where it left the gun
			_tr[id] = { node = nd, start = st0, trail = tr, sy = tr.scale.y, py = tr.position.y,
				len = tr.scale.y * (nd as Node3D).global_basis.y.length(), grow = false }
		var e: Dictionary = _tr[id]
		if e.is_empty() or e.grow: continue
		var tr2: MeshInstance3D = e.trail
		if not is_instance_valid(tr2): continue
		if tr2.scale.y > float(e.sy) * 1.01: e.grow = true; continue      # aim297's own grow-in tween has it
		var d: float = (nd as Node3D).get_global_transform_interpolated().origin.distance_to(e.start)
		var k := clampf(d / maxf(float(e.len), 0.01), 0.03, 1.0)
		tr2.scale.y = float(e.sy) * k; tr2.position.y = float(e.py) * k
		if k >= 1.0: e.grow = true      # full length: done with it
	for id in _tr.keys():
		if not seen.has(id): _tr.erase(id)
